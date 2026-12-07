#!/usr/bin/env python3
"""Read iCal feeds (URL or file path) and print upcoming events as JSON.

usage: ics.py <days_back> <days_ahead> <source> [<source> ...]
Handles line folding, TZID / UTC / all-day dates, RRULE (via dateutil), EXDATE and
RECURRENCE-ID overrides, which is what Google Calendar's private iCal link uses.
Output: [{"id","title","start","end","allDay","loc","src"}] with start/end in ms.
"""
import hashlib
import json
import re
import sys
import urllib.request
from datetime import date, datetime, timedelta, timezone

from dateutil import rrule, tz

LOCAL = tz.tzlocal()


def unfold(text):
    out = []
    for line in text.replace("\r\n", "\n").replace("\r", "\n").split("\n"):
        if line[:1] in (" ", "\t") and out:
            out[-1] += line[1:]
        else:
            out.append(line)
    return out


def unescape(v):
    return re.sub(r"\\([nN,;\\])", lambda m: "\n" if m.group(1) in "nN" else m.group(1), v)


def parse_prop(line):
    if ":" not in line:
        return None
    head, val = line.split(":", 1)
    parts = head.split(";")
    params = {}
    for p in parts[1:]:
        if "=" in p:
            k, v = p.split("=", 1)
            params[k.upper()] = v.strip('"')
    return parts[0].upper(), params, val


def to_dt(val, params):
    """-> (aware datetime, all_day)"""
    val = val.strip()
    if params.get("VALUE") == "DATE" or re.fullmatch(r"\d{8}", val):
        d = datetime.strptime(val[:8], "%Y%m%d")
        return d.replace(tzinfo=LOCAL), True
    utc = val.endswith("Z")
    d = datetime.strptime(val.rstrip("Z"), "%Y%m%dT%H%M%S")
    if utc:
        return d.replace(tzinfo=timezone.utc), False
    zone = tz.gettz(params.get("TZID", "")) if params.get("TZID") else None
    return d.replace(tzinfo=zone or LOCAL), False


def parse_duration(v):
    m = re.fullmatch(r"([+-])?P(?:(\d+)W)?(?:(\d+)D)?(?:T(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?)?", v.strip())
    if not m:
        return None
    sign = -1 if m.group(1) == "-" else 1
    w, d, h, mi, s = (int(x or 0) for x in m.groups()[1:])
    return sign * timedelta(weeks=w, days=d, hours=h, minutes=mi, seconds=s)


def events_of(lines):
    ev, cur = [], None
    for ln in lines:
        if ln == "BEGIN:VEVENT":
            cur = {"EXDATE": []}
        elif ln == "END:VEVENT" and cur is not None:
            ev.append(cur)
            cur = None
        elif cur is not None:
            p = parse_prop(ln)
            if not p:
                continue
            name, params, val = p
            if name == "EXDATE":
                for v in val.split(","):
                    try:
                        cur["EXDATE"].append(to_dt(v, params)[0])
                    except ValueError:
                        pass
            else:
                cur[name] = (params, val)
    return ev


def ms(d):
    return int(d.timestamp() * 1000)


def expand(e, lo, hi, src):
    if e.get("STATUS", ({}, ""))[1].upper() == "CANCELLED" or "DTSTART" not in e:
        return []
    start, allday = to_dt(e["DTSTART"][1], e["DTSTART"][0])
    if "DTEND" in e:
        end = to_dt(e["DTEND"][1], e["DTEND"][0])[0]
        dur = end - start
    elif "DURATION" in e and parse_duration(e["DURATION"][1]) is not None:
        dur = parse_duration(e["DURATION"][1])
    else:
        dur = timedelta(days=1) if allday else timedelta(hours=1)
    if dur < timedelta(0):
        dur = timedelta(0)
    base = {
        "id": e.get("UID", ({}, ""))[1],
        "title": unescape(e.get("SUMMARY", ({}, "(no title)"))[1]) or "(no title)",
        "loc": unescape(e.get("LOCATION", ({}, ""))[1]),
        "allDay": allday,
        "src": src,
    }
    starts = []
    if "RRULE" in e:
        rule = e["RRULE"][1]
        # an aware DTSTART needs a UTC UNTIL
        def fix(m):
            u = m.group(1)
            return "UNTIL=" + (u + "T235959Z" if len(u) == 8 else (u if u.endswith("Z") else u + "Z"))
        rule = re.sub(r"UNTIL=(\d{8}(?:T\d{6}Z?)?)", fix, rule)
        try:
            rs = rrule.rrulestr(rule, dtstart=start)
            starts = list(rs.between(lo - dur, hi, inc=True))
        except (ValueError, TypeError):
            starts = [start] if lo - dur <= start <= hi else []
    elif lo - dur <= start <= hi:
        starts = [start]
    ex = {ms(x) for x in e["EXDATE"]}
    out = []
    for s in starts:
        if ms(s) in ex:
            continue
        out.append(dict(base, start=ms(s), end=ms(s + dur), _orig=ms(s)))
    return out


def read(src):
    src = re.sub(r"^webcals?://", "https://", src, flags=re.I)         # subscription links often come as webcal://
    if re.match(r"^https?://", src):
        req = urllib.request.Request(src, headers={"User-Agent": "glory-cal"})
        with urllib.request.urlopen(req, timeout=20) as r:
            return r.read().decode("utf-8", "replace")
    if src.startswith("file://"):
        src = src[7:]
    with open(src, encoding="utf-8", errors="replace") as f:
        return f.read()


def main():
    back, ahead = int(sys.argv[1]), int(sys.argv[2])
    now = datetime.now(LOCAL)
    lo, hi = now - timedelta(days=back), now + timedelta(days=ahead)
    res, err, feeds = [], [], []
    for src in sys.argv[3:]:
        key = hashlib.sha1(src.encode()).hexdigest()[:8]       # a stable id that does not carry the secret link
        feed = {"key": key, "name": "", "total": 0, "upcoming": 0, "error": ""}
        feeds.append(feed)
        try:
            raw = read(src)
            m = re.search(r"^X-WR-CALNAME:(.*)$", raw, re.M)
            feed["name"] = (m.group(1).strip() if m else "")
            feed["total"] = raw.count("BEGIN:VEVENT")
            evs = events_of(unfold(raw))
        except Exception as ex:          # one bad feed must not blank the rest
            feed["error"] = re.sub(r"https?://\S+", "<link>", str(ex))[:120]
            err.append("%s: %s" % (src.split("?")[0][:60], ex))
            continue
        before = len(res)
        over = {}
        for e in evs:
            if "RECURRENCE-ID" in e:
                rid = to_dt(e["RECURRENCE-ID"][1], e["RECURRENCE-ID"][0])[0]
                over[(e.get("UID", ({}, ""))[1], ms(rid))] = e
        for e in evs:
            if "RECURRENCE-ID" in e:
                continue
            for o in expand(e, lo, hi, src):
                k = (o["id"], o["_orig"])
                if k in over:
                    o2 = expand(over[k], lo - timedelta(days=400), hi + timedelta(days=400), src)
                    if o2:
                        res.append(o2[0])
                    continue
                res.append(o)
        for o in res[before:]:
            o["key"] = key
            o["cal"] = feed["name"]
            o.pop("src", None)
        feed["upcoming"] = sum(1 for o in res[before:] if o["end"] >= now.timestamp() * 1000)
    # moved-in overrides of occurrences outside the base window are covered by `over` above
    for r in res:
        r.pop("_orig", None)
    seen, uniq = set(), []
    for r in sorted(res, key=lambda r: (r["start"], r["title"])):
        key = (r["id"], r["start"])
        if key in seen:
            continue
        seen.add(key)
        uniq.append(r)
    json.dump({"events": uniq, "errors": err, "feeds": feeds, "at": int(now.timestamp() * 1000)}, sys.stdout)


if __name__ == "__main__":
    main()
