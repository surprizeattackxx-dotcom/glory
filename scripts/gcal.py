#!/usr/bin/env python3
"""Google Calendar for GLORY: sign in once with your own Google Cloud OAuth client, then read every calendar you have ticked in Google Calendar
(your own, shared with you, subscribed, holidays), read-only.

    gcal.py setclient        JSON {"client_id": ..., "client_secret": ...} on stdin  (kept out of argv and the process list)
    gcal.py status           {"client": bool, "connected": bool, "email": str}
    gcal.py auth             opens the Google sign-in in the browser, waits for the approval, stores the refresh token
    gcal.py logout           forgets the token (the client id/secret stay)
    gcal.py events <back> <ahead>
                             {"events": [...], "errors": [...], "feeds": [...], "at": ms}  (same shape as ics.py)

Files (mode 600, in ~/.config/glory): google-client.json, google-token.json.
Scope: calendar.readonly only. Nothing is ever written to Google.
Env overrides for testing against a local mock: GLORY_GOOGLE_AUTH_URL, GLORY_GOOGLE_TOKEN_URL, GLORY_GOOGLE_API, GLORY_GOOGLE_NOBROWSER.
"""
import base64, hashlib, http.server, json, os, re, secrets, socketserver, subprocess, sys, threading, time
import urllib.error, urllib.parse, urllib.request
from datetime import datetime, timedelta, timezone

CFG = os.path.expanduser("~/.config/glory")
CLIENT_F = os.path.join(CFG, "google-client.json")
TOKEN_F = os.path.join(CFG, "google-token.json")
AUTH_URL = os.environ.get("GLORY_GOOGLE_AUTH_URL", "https://accounts.google.com/o/oauth2/v2/auth")
TOKEN_URL = os.environ.get("GLORY_GOOGLE_TOKEN_URL", "https://oauth2.googleapis.com/token")
API = os.environ.get("GLORY_GOOGLE_API", "https://www.googleapis.com/calendar/v3")
SCOPE = "https://www.googleapis.com/auth/calendar.readonly"


def load(path):
    try:
        with open(path) as f:
            return json.load(f)
    except (OSError, ValueError):
        return {}


def save(path, obj):
    os.makedirs(CFG, mode=0o700, exist_ok=True)
    tmp = path + ".tmp"
    fd = os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    with os.fdopen(fd, "w") as f:
        json.dump(obj, f)
    os.replace(tmp, path)


def post(url, data):
    req = urllib.request.Request(url, data=urllib.parse.urlencode(data).encode(), headers={"Content-Type": "application/x-www-form-urlencoded"})
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            return json.load(r)
    except urllib.error.HTTPError as e:
        try:
            body = json.load(e)
        except ValueError:
            body = {}
        raise RuntimeError(body.get("error_description") or body.get("error") or "HTTP %d" % e.code)


def api_get(path, access, params=None):
    url = API + path + ("?" + urllib.parse.urlencode(params) if params else "")
    req = urllib.request.Request(url, headers={"Authorization": "Bearer " + access})
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            return json.load(r)
    except urllib.error.HTTPError as e:
        raise RuntimeError("Google said HTTP %d" % e.code)


def access_token():
    client, tok = load(CLIENT_F), load(TOKEN_F)
    if not client.get("client_id") or not tok.get("refresh_token"):
        raise RuntimeError("not connected")
    if tok.get("access_token") and tok.get("expiry", 0) > time.time() + 60:
        return tok["access_token"]
    try:
        r = post(TOKEN_URL, {"client_id": client["client_id"], "client_secret": client.get("client_secret", ""),
                              "refresh_token": tok["refresh_token"], "grant_type": "refresh_token"})
    except RuntimeError as e:
        if "invalid_grant" in str(e) or "revoked" in str(e).lower():
            raise RuntimeError("Google sign-in expired: connect again")
        raise
    tok["access_token"] = r["access_token"]
    tok["expiry"] = time.time() + int(r.get("expires_in", 3600))
    save(TOKEN_F, tok)
    return tok["access_token"]


# ---------------------------------------------------------------- commands
def cmd_setclient():
    d = json.load(sys.stdin)
    cid, sec = (d.get("client_id") or "").strip(), (d.get("client_secret") or "").strip()
    old = load(CLIENT_F)
    cid = cid or old.get("client_id", "")             # either field can be saved on its own, the other one is kept
    if not cid:
        sys.exit("no client id")
    save(CLIENT_F, {"client_id": cid, "client_secret": sec or old.get("client_secret", "")})
    if old.get("client_id") != cid:                  # a different app: the old token would not work with it
        try:
            os.remove(TOKEN_F)
        except OSError:
            pass
    print("ok")


def cmd_status():
    c, t = load(CLIENT_F), load(TOKEN_F)
    print(json.dumps({"client": bool(c.get("client_id")), "secret": bool(c.get("client_secret")), "connected": bool(t.get("refresh_token")), "email": t.get("email", "")}))


def cmd_logout():
    try:
        os.remove(TOKEN_F)
    except OSError:
        pass
    print("ok")


def cmd_auth():
    client = load(CLIENT_F)
    if not client.get("client_id"):
        sys.exit("ERR set the client id and secret first")
    verifier = base64.urlsafe_b64encode(secrets.token_bytes(48)).rstrip(b"=").decode()
    challenge = base64.urlsafe_b64encode(hashlib.sha256(verifier.encode()).digest()).rstrip(b"=").decode()
    state = secrets.token_urlsafe(16)
    result = {}

    class H(http.server.BaseHTTPRequestHandler):
        def log_message(self, fmt, *a):
            pass

        def do_GET(self):
            q = urllib.parse.parse_qs(urllib.parse.urlparse(self.path).query)
            if "code" not in q and "error" not in q:
                self.send_response(404); self.end_headers(); return
            result["q"] = {k: v[0] for k, v in q.items()}
            ok = "code" in q and q.get("state", [""])[0] == state
            self.send_response(200); self.send_header("Content-Type", "text/html; charset=utf-8"); self.end_headers()
            self.wfile.write(("<html><body style='font:16px sans-serif;background:#111;color:#eee;display:grid;place-items:center;height:90vh'>"
                              "<div><h2>%s</h2><p>You can close this tab and go back to GLORY.</p></div></body></html>"
                              % ("GLORY is connected to your Google Calendar" if ok else "Sign-in did not complete")).encode())

    with socketserver.TCPServer(("127.0.0.1", 0), H) as srv:
        port = srv.server_address[1]
        redirect = "http://127.0.0.1:%d/" % port
        url = AUTH_URL + "?" + urllib.parse.urlencode({
            "client_id": client["client_id"], "redirect_uri": redirect, "response_type": "code", "scope": SCOPE,
            "access_type": "offline", "prompt": "consent", "state": state, "code_challenge": challenge, "code_challenge_method": "S256"})
        print("URL " + url, flush=True)
        if not os.environ.get("GLORY_GOOGLE_NOBROWSER"):
            subprocess.Popen(["xdg-open", url], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        srv.timeout = 1
        t0 = time.time()
        while "q" not in result and time.time() - t0 < 240:
            srv.handle_request()
    q = result.get("q")
    if not q:
        sys.exit("ERR timed out waiting for the Google approval")
    if "code" not in q or q.get("state") != state:
        sys.exit("ERR " + (q.get("error") or "bad answer from Google"))
    try:
        r = post(TOKEN_URL, {"client_id": client["client_id"], "client_secret": client.get("client_secret", ""), "code": q["code"],
                              "code_verifier": verifier, "redirect_uri": redirect, "grant_type": "authorization_code"})
    except RuntimeError as e:
        sys.exit("ERR " + str(e))
    if not r.get("refresh_token"):
        sys.exit("ERR Google sent no refresh token (revoke GLORY at myaccount.google.com/permissions and try again)")
    tok = {"refresh_token": r["refresh_token"], "access_token": r.get("access_token", ""), "expiry": time.time() + int(r.get("expires_in", 3600)), "email": ""}
    try:
        cal = api_get("/users/me/calendarList", tok["access_token"], {"maxResults": 250, "minAccessRole": "freeBusyReader"})
        prim = [c for c in cal.get("items", []) if c.get("primary")]
        tok["email"] = (prim[0] if prim else {}).get("id", "")
    except RuntimeError:
        pass
    save(TOKEN_F, tok)
    print("OK " + tok["email"])


def to_ms(s, all_day):
    if all_day:
        d = datetime.strptime(s, "%Y-%m-%d")
        return int(d.timestamp() * 1000)                                  # local midnight
    return int(datetime.fromisoformat(s.replace("Z", "+00:00")).timestamp() * 1000)


def cmd_events(back, ahead):
    now = datetime.now(timezone.utc)
    lo, hi = (now - timedelta(days=back)).isoformat(), (now + timedelta(days=ahead)).isoformat()
    errors, feeds, events = [], [], []
    try:
        access = access_token()
        cals, page = [], None
        while True:
            r = api_get("/users/me/calendarList", access, {"maxResults": 250, **({"pageToken": page} if page else {})})
            cals += r.get("items", [])
            page = r.get("nextPageToken")
            if not page:
                break
    except RuntimeError as e:
        print(json.dumps({"events": [], "errors": [str(e)], "feeds": [], "at": int(time.time() * 1000)}))
        return
    seen = set()
    for c in cals:
        if c.get("deleted") or c.get("hidden") or not c.get("selected", False):
            continue                                                       # only what is ticked in Google Calendar's sidebar
        key = hashlib.sha1(c["id"].encode()).hexdigest()[:8]
        name = c.get("summaryOverride") or c.get("summary") or c["id"]
        feed = {"key": key, "name": name, "total": 0, "upcoming": 0, "error": "", "color": c.get("backgroundColor", ""), "google": True}
        feeds.append(feed)
        page = None
        try:
            while True:
                r = api_get("/calendars/%s/events" % urllib.parse.quote(c["id"], safe=""), access,
                            {"timeMin": lo, "timeMax": hi, "singleEvents": "true", "orderBy": "startTime", "maxResults": 250,
                             **({"pageToken": page} if page else {})})
                for e in r.get("items", []):
                    if e.get("status") == "cancelled":
                        continue
                    st, en = e.get("start", {}), e.get("end", {})
                    all_day = "date" in st
                    s = to_ms(st.get("date") or st.get("dateTime"), all_day)
                    t = to_ms(en.get("date") or en.get("dateTime") or (st.get("date") or st.get("dateTime")), all_day)
                    uid = (e.get("iCalUID") or e.get("id") or "", s)
                    feed["total"] += 1
                    if t >= time.time() * 1000:
                        feed["upcoming"] += 1
                    if uid in seen:
                        continue                                           # the same invitation on two calendars shows once
                    seen.add(uid)
                    events.append({"id": e.get("id", ""), "title": e.get("summary") or "(no title)", "start": s, "end": t, "allDay": all_day,
                                   "loc": e.get("location", ""), "url": e.get("htmlLink", ""), "key": key, "cal": name, "color": c.get("backgroundColor", "")})
                page = r.get("nextPageToken")
                if not page:
                    break
        except RuntimeError as ex:
            feed["error"] = str(ex)
            errors.append("%s: %s" % (name, ex))
    events.sort(key=lambda x: (x["start"], x["title"]))
    print(json.dumps({"events": events, "errors": errors, "feeds": feeds, "at": int(time.time() * 1000)}))


if __name__ == "__main__":
    a = sys.argv[1:] or ["status"]
    try:
        if a[0] == "setclient": cmd_setclient()
        elif a[0] == "status": cmd_status()
        elif a[0] == "auth": cmd_auth()
        elif a[0] == "logout": cmd_logout()
        elif a[0] == "events": cmd_events(int(a[1]), int(a[2]))
        else: sys.exit("usage: gcal.py setclient|status|auth|logout|events <back> <ahead>")
    except RuntimeError as e:
        sys.exit("ERR " + str(e))
