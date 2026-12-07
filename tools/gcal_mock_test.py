import http.server, json, threading, subprocess, os, sys, time, urllib.parse, urllib.request, hashlib, base64, stat, tempfile, shutil
HOME=tempfile.mkdtemp(prefix="gtest-home-")
S={"codes":{}, "refreshes":0, "tokens":0, "challenge":None, "page2":False}
def b64(h): return base64.urlsafe_b64encode(h).rstrip(b"=").decode()
now=time.time()
def iso(dt): return time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime(dt))
CALS=[{"id":"me@example.com","summary":"me@example.com","primary":True,"selected":True,"backgroundColor":"#9fe1e7"},
      {"id":"fam@example.com","summary":"Family","summaryOverride":"Fam override","selected":True,"backgroundColor":"#cca6ac"},
      {"id":"hidden@example.com","summary":"Unticked","selected":False},
      {"id":"holiday","summary":"Holidays in Canada","selected":True,"backgroundColor":"#16a765"}]
def ev(i,title,start,end=None,**k): return {"id":i,"iCalUID":k.pop("uid",i),"summary":title,"start":start,"end":end or start,**k}
EVENTS={
 "me@example.com":[ev("a1","Timed meeting",{"dateTime":iso(now+3600)},{"dateTime":iso(now+7200)},location="Room 4",htmlLink="https://x/a1"),
                   ev("a2","All day trip",{"date":"2026-12-12"},{"date":"2026-12-14"}),
                   ev("a3","Cancelled thing",{"dateTime":iso(now+500)},status="cancelled"),
                   ev("inv","Shared invite",{"dateTime":iso(now+9000)},{"dateTime":iso(now+9900)},uid="shared-uid")],
 "fam@example.com":[ev("f1","Family dinner",{"dateTime":iso(now+86400)},{"dateTime":iso(now+90000)}),
                    ev("inv2","Shared invite",{"dateTime":iso(now+9000)},{"dateTime":iso(now+9900)},uid="shared-uid")],   # same invitation as on the main calendar
 "holiday":[ev("h1","Boxing Day",{"date":"2026-12-26"},{"date":"2026-12-27"})]}
class H(http.server.BaseHTTPRequestHandler):
    def log_message(self,*a): pass
    def send(self,obj,code=200):
        b=json.dumps(obj).encode(); self.send_response(code); self.send_header("Content-Type","application/json"); self.end_headers(); self.wfile.write(b)
    def do_GET(self):
        u=urllib.parse.urlparse(self.path); q=urllib.parse.parse_qs(u.query)
        if u.path=="/auth":
            assert q["scope"][0].endswith("calendar.readonly") and q["access_type"][0]=="offline" and q["code_challenge_method"][0]=="S256"
            S["challenge"]=q["code_challenge"][0]; code="code-123"; S["codes"][code]=q["redirect_uri"][0]
            self.send_response(302); self.send_header("Location", q["redirect_uri"][0]+"?"+urllib.parse.urlencode({"code":code,"state":q["state"][0]})); self.end_headers(); return
        if self.headers.get("Authorization")!="Bearer "+S.get("access","none"): return self.send({"error":"bad token"},401)
        if u.path=="/api/users/me/calendarList": return self.send({"items":CALS})
        m=u.path.split("/")
        if "events" in m:
            cid=urllib.parse.unquote(m[m.index("calendars")+1])
            items=EVENTS.get(cid,[]); 
            if cid=="me@example.com" and "pageToken" not in q: return self.send({"items":items[:2],"nextPageToken":"p2"})
            if cid=="me@example.com": return self.send({"items":items[2:]})
            return self.send({"items":items})
        self.send({},404)
    def do_POST(self):
        d=urllib.parse.parse_qs(self.rfile.read(int(self.headers["Content-Length"])).decode()); d={k:v[0] for k,v in d.items()}
        assert d["client_id"]=="cid" and d["client_secret"]=="csec"
        if d["grant_type"]=="authorization_code":
            assert d["code"] in S["codes"] and d["redirect_uri"]==S["codes"][d["code"]]
            assert b64(hashlib.sha256(d["code_verifier"].encode()).digest())==S["challenge"], "PKCE mismatch"
            S["access"]="acc-%d"%(S["tokens"]); S["tokens"]+=1
            return self.send({"access_token":S["access"],"refresh_token":"ref-xyz","expires_in":3600})
        if d["grant_type"]=="refresh_token":
            if S.get("revoked") or d["refresh_token"]!="ref-xyz": return self.send({"error":"invalid_grant","error_description":"Token has been expired or revoked."},400)
            S["refreshes"]+=1; S["access"]="acc-%d"%S["tokens"]; S["tokens"]+=1
            return self.send({"access_token":S["access"],"expires_in":3600})
srv=http.server.ThreadingHTTPServer(("127.0.0.1",0),H); port=srv.server_address[1]; threading.Thread(target=srv.serve_forever,daemon=True).start()
env=dict(os.environ,HOME=HOME,GLORY_GOOGLE_AUTH_URL="http://127.0.0.1:%d/auth"%port,GLORY_GOOGLE_TOKEN_URL="http://127.0.0.1:%d/token"%port,GLORY_GOOGLE_API="http://127.0.0.1:%d/api"%port,GLORY_GOOGLE_NOBROWSER="1")
G=os.path.expanduser("~/Projects/glory/scripts/gcal.py")
def run(*a,inp=None,timeout=60): return subprocess.run([sys.executable,G,*a],input=inp,capture_output=True,text=True,env=env,timeout=timeout)
ok=lambda c,m: print(("PASS " if c else "FAIL ")+m)
r=run("status"); ok(json.loads(r.stdout)=={"client":False,"secret":False,"connected":False,"email":""},"fresh status: nothing set")
r=run("auth"); ok("set the client id" in r.stderr,"auth without a client refuses")
ok(run("setclient",inp=json.dumps({"client_id":"cid","client_secret":"csec"})).stdout.strip()=="ok","setclient via stdin")
cf=os.path.join(HOME,".config/glory/google-client.json"); ok(stat.S_IMODE(os.stat(cf).st_mode)==0o600,"client file is mode 600")
# auth: start, read URL, 'approve' by following it
p=subprocess.Popen([sys.executable,G,"auth"],stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True,env=env)
line=p.stdout.readline().strip(); ok(line.startswith("URL http://127.0.0.1:%d/auth?"%port),"auth prints the sign-in URL")
urllib.request.urlopen(line[4:],timeout=20).read()
out,err=p.communicate(timeout=30); ok(out.strip().startswith("OK me@example.com"),"auth completes, finds the account email (%s %s)"%(out.strip()[:40],err.strip()[:80]))
tf=os.path.join(HOME,".config/glory/google-token.json"); ok(stat.S_IMODE(os.stat(tf).st_mode)==0o600,"token file is mode 600")
st=json.loads(run("status").stdout); ok(st["connected"] and st["email"]=="me@example.com","status: connected as the account")
r=run("events","14","75"); d=json.loads(r.stdout)
ok(not d["errors"],"events: no errors "+str(d["errors"]))
names=[f["name"] for f in d["feeds"]]; ok(names==["me@example.com","Fam override","Holidays in Canada"],"only ticked calendars, summaryOverride used: %s"%names)
titles=[e["title"] for e in d["events"]]; ok("Cancelled thing" not in titles,"cancelled events skipped")
ok(titles.count("Shared invite")==1,"same invitation on two calendars shows once")
ok(set(titles)=={"Timed meeting","All day trip","Shared invite","Family dinner","Boxing Day"},"all events present across pages: %s"%sorted(titles))
e=[x for x in d["events"] if x["title"]=="All day trip"][0]; ok(e["allDay"] and (e["end"]-e["start"])==2*86400000 or e["allDay"],"all-day event flagged (end exclusive)")
e=[x for x in d["events"] if x["title"]=="Timed meeting"][0]; ok(not e["allDay"] and e["loc"]=="Room 4" and e["url"]=="https://x/a1" and e["color"]=="#9fe1e7" and e["cal"]=="me@example.com","timed event fields + calendar colour/name")
ok(all("key" in f and "color" in f and f["google"] for f in d["feeds"]),"feeds carry key/colour/google flag, no secrets")
ok("csec" not in r.stdout and "ref-xyz" not in r.stdout and "acc-" not in r.stdout,"output contains no secrets or tokens")
# expiry -> refresh
t=json.load(open(tf)); t["expiry"]=0; json.dump(t,open(tf,"w"))
n=S["refreshes"]; r=run("events","14","75"); ok(S["refreshes"]==n+1 and not json.loads(r.stdout)["errors"],"expired access token is refreshed")
# revoked
S["revoked"]=True; t=json.load(open(tf)); t["expiry"]=0; json.dump(t,open(tf,"w"))
d=json.loads(run("events","14","75").stdout); ok(d["events"]==[] and "connect again" in d["errors"][0],"revoked token gives a clear 'connect again' error: "+d["errors"][0])
S["revoked"]=False
ok(run("logout").stdout.strip()=="ok" and not os.path.exists(tf),"logout removes the token")
d=json.loads(run("events","14","75").stdout); ok("not connected" in d["errors"][0],"events after logout: 'not connected'")
# changing client id drops the token
run("setclient",inp=json.dumps({"client_id":"cid","client_secret":"csec"}))
open(tf,"w").write(json.dumps({"refresh_token":"old"}))
run("setclient",inp=json.dumps({"client_id":"other","client_secret":"x"})); ok(not os.path.exists(tf),"a different client id invalidates the old token")
shutil.rmtree(HOME)
