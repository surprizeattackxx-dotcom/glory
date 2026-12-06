#!/usr/bin/env python3
"""Claude Code token usage from the local transcripts (~/.claude/projects/**/*.jsonl). Prints JSON; reads nothing else, sends nothing anywhere.
Counts each API message once (transcripts repeat a message across streamed lines). Days are local time.
This is what you SPENT, not what you have LEFT: Claude doesn't expose the remaining quota to local tools."""
import glob, json, os, sys, time
from collections import defaultdict
from datetime import datetime, timedelta

DAYS = 8
cut = time.time() - DAYS * 86400
seen = set()
day = defaultdict(lambda: defaultdict(lambda: defaultdict(int)))      # day -> model -> counter
for f in glob.glob(os.path.expanduser("~/.claude/projects/**/*.jsonl"), recursive=True):
    try:
        if os.path.getmtime(f) < cut:
            continue
        for line in open(f, errors="ignore"):
            if '"usage"' not in line:
                continue
            try:
                d = json.loads(line)
            except ValueError:
                continue
            m = d.get("message")
            if not isinstance(m, dict) or not isinstance(m.get("usage"), dict):
                continue
            key = (m.get("id"), d.get("requestId"))
            if key != (None, None):
                if key in seen:
                    continue
                seen.add(key)
            try:
                t = datetime.fromisoformat(d["timestamp"].replace("Z", "+00:00")).astimezone()
            except Exception:
                continue
            if t.timestamp() < cut:
                continue
            u, c = m["usage"], day[t.strftime("%Y-%m-%d")][m.get("model") or "?"]
            c["requests"] += 1
            c["input"] += u.get("input_tokens", 0) or 0
            c["output"] += u.get("output_tokens", 0) or 0
            c["cache_read"] += u.get("cache_read_input_tokens", 0) or 0
            c["cache_write"] += u.get("cache_creation_input_tokens", 0) or 0
    except OSError:
        pass

def total(days):
    t = defaultdict(int); models = defaultdict(int)
    for k in days:
        for model, c in day.get(k, {}).items():
            for a, b in c.items():
                t[a] += b
            models[model] += c["output"] + c["input"]
    t["models"] = dict(models)
    return dict(t)

today = datetime.now().strftime("%Y-%m-%d")
week = [(datetime.now() - timedelta(days=i)).strftime("%Y-%m-%d") for i in range(7)]
print(json.dumps({"today": total([today]), "week": total(week),
                  "perDay": {k: sum(c["output"] + c["input"] for c in day[k].values()) for k in sorted(day)}}))
