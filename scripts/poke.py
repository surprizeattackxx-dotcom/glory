#!/usr/bin/env python3
"""GLORY team helper: levels a Pokemon team from your GitHub contributions.

    poke.py sync              refresh ~/.cache/glory/poke-state.json (the shell reads it)
    poke.py team a b c ...    set the team (species names, up to 6) in ~/.config/glory/team.json
    poke.py show              print the current state

Data: PokeAPI (species, evolution chains, sprites) and `gh` for contribution counts. Sprites are
cached in ~/.cache/glory/pokemon. Stdlib only. Network failures fall back to whatever is cached.

Levelling: score = contributions in the last year * (1 + 0.02 * min(streak, 30)); the leader's level is
1 + floor(sqrt(score) * 1.6); each slot behind the leader earns 6% less score. A Pokemon evolves when its
level reaches the evolution's min_level; stone/trade/happiness evolutions use fixed levels (see TRIGGER_LEVEL).
"""
import datetime
import hashlib
import json
import math
import os
import subprocess
import sys
import urllib.request

HOME = os.path.expanduser("~")
CACHE = os.path.join(HOME, ".cache", "glory")
API = os.path.join(CACHE, "pokeapi")
SPR = os.path.join(CACHE, "pokemon")
STATE = os.path.join(CACHE, "poke-state.json")
CONF = os.path.join(HOME, ".config", "glory", "team.json")
DEFAULT_TEAM = ["charmander", "squirtle", "bulbasaur", "gible", "larvitar", "ralts"]
TRIGGER_LEVEL = {"use-item": 30, "trade": 36, "other": 25}   # evolutions with no min_level
UA = {"User-Agent": "glory-shell/1.0 (+local)"}


def fetch(url, binary=False, ttl=30 * 86400):
    """GET with an on-disk cache keyed by URL; stale cache is used if the network fails."""
    os.makedirs(API, exist_ok=True)
    path = os.path.join(API, hashlib.sha1(url.encode()).hexdigest())
    if os.path.exists(path) and (ttl is None or os.path.getmtime(path) > __import__("time").time() - ttl):
        with open(path, "rb") as f:
            data = f.read()
        return data if binary else json.loads(data)
    try:
        with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=20) as r:
            data = r.read()
        with open(path, "wb") as f:
            f.write(data)
        return data if binary else json.loads(data)
    except Exception:
        if os.path.exists(path):
            with open(path, "rb") as f:
                data = f.read()
            return data if binary else json.loads(data)
        raise


def github_stats():
    q = ("query{viewer{login contributionsCollection{contributionCalendar{totalContributions "
         "weeks{contributionDays{date contributionCount}}}}}}")
    try:
        out = subprocess.run(["gh", "api", "graphql", "-f", "query=" + q], capture_output=True, text=True, timeout=30)
        j = json.loads(out.stdout)["data"]["viewer"]
    except Exception:
        return None
    cal = j["contributionsCollection"]["contributionCalendar"]
    days = sorted((d for w in cal["weeks"] for d in w["contributionDays"]), key=lambda d: d["date"])
    today = datetime.date.today().isoformat()
    days = [d for d in days if d["date"] <= today]
    streak, i = 0, len(days) - 1
    if i >= 0 and days[i]["contributionCount"] == 0:
        i -= 1                      # today isn't over yet: the streak holds until it is
    while i >= 0 and days[i]["contributionCount"] > 0:
        streak += 1
        i -= 1
    return {"login": j["login"], "total": cal["totalContributions"], "streak": streak,
            "today": days[-1]["contributionCount"] if days else 0}


def level_for(score):
    return max(1, min(100, 1 + int(math.sqrt(max(score, 0)) * 1.6)))


def score_for(level):
    return ((level - 1) / 1.6) ** 2


def evolution_stages(species_name):
    """[(species, min_level)] along the first branch of the chain, starting at the base form."""
    sp = fetch(f"https://pokeapi.co/api/v2/pokemon-species/{species_name}")
    chain = fetch(sp["evolution_chain"]["url"])["chain"]
    stages, node = [], chain
    # find the node for this species (it may be mid-chain); start from the base form regardless
    while True:
        req = 0
        if stages and node.get("evolution_details"):
            d = node["evolution_details"][0]
            req = d.get("min_level") or TRIGGER_LEVEL.get(d["trigger"]["name"], TRIGGER_LEVEL["other"])
            if d["trigger"]["name"] == "use-item":
                req = TRIGGER_LEVEL["use-item"]
        stages.append((node["species"]["name"], req))
        if not node["evolves_to"]:
            return stages
        node = node["evolves_to"][0]


def download(url, dest):
    if os.path.exists(dest) and os.path.getsize(dest) > 0:
        return True
    try:
        data = fetch(url, binary=True, ttl=None)
        os.makedirs(os.path.dirname(dest), exist_ok=True)
        with open(dest, "wb") as f:
            f.write(data)
        return True
    except Exception:
        return False


def build_member(base, level, score):
    stages = evolution_stages(base)
    idx = 0
    for i, (_, req) in enumerate(stages):
        if level >= req:
            idx = i
    form = stages[idx][0]
    mon = fetch(f"https://pokeapi.co/api/v2/pokemon/{form}")
    sprites = mon["sprites"]
    anim = (((sprites.get("versions") or {}).get("generation-v") or {}).get("black-white") or {}).get("animated") or {}
    gif = anim.get("front_default")
    still = sprites.get("front_default") or (sprites.get("other", {}).get("official-artwork") or {}).get("front_default")
    gif_path = png_path = ""
    if gif and download(gif, os.path.join(SPR, f"{mon['id']}.gif")):
        gif_path = os.path.join(SPR, f"{mon['id']}.gif")
    if still and download(still, os.path.join(SPR, f"{mon['id']}.png")):
        png_path = os.path.join(SPR, f"{mon['id']}.png")
    lo, hi = score_for(level), score_for(level + 1)
    nxt = stages[idx + 1] if idx + 1 < len(stages) else None
    return {
        "base": base, "name": form, "id": mon["id"], "level": level,
        "types": [t["type"]["name"] for t in sorted(mon["types"], key=lambda t: t["slot"])],
        "hp": next((s["base_stat"] for s in mon["stats"] if s["stat"]["name"] == "hp"), 50),
        "gif": gif_path, "png": png_path,
        "progress": 0 if level >= 100 else max(0.0, min(1.0, (score - lo) / max(hi - lo, 1e-6))),
        "next": {"name": nxt[0], "level": nxt[1]} if nxt else None,
        "stage": idx + 1, "stages": len(stages),
    }


def load_team():
    try:
        with open(CONF) as f:
            t = json.load(f).get("team") or DEFAULT_TEAM
    except Exception:
        t = DEFAULT_TEAM
    return [x.strip().lower() for x in t][:6]


def sync():
    os.makedirs(CACHE, exist_ok=True)
    old = {}
    try:
        with open(STATE) as f:
            old = json.load(f)
    except Exception:
        pass
    trainer = github_stats() or old.get("trainer") or {"login": "", "total": 0, "streak": 0, "today": 0}
    mult = 1 + 0.02 * min(trainer["streak"], 30)
    score = trainer["total"] * mult
    trainer["score"] = round(score, 1)
    trainer["multiplier"] = round(mult, 2)
    team, errors = [], []
    for i, base in enumerate(load_team()):
        s = score * (1 - 0.06 * i)
        try:
            team.append(build_member(base, level_for(s), s))
        except Exception as e:
            errors.append(f"{base}: {e}")
            prev = next((m for m in old.get("team", []) if m.get("base") == base), None)
            if prev:
                team.append(prev)
    evolved = [m["name"] for m in team
               if any(o.get("base") == m["base"] and o.get("name") != m["name"] for o in old.get("team", []))]
    state = {"trainer": trainer, "team": team, "evolved": evolved, "errors": errors,
             "updated": datetime.datetime.now().isoformat(timespec="seconds")}
    tmp = STATE + ".tmp"
    with open(tmp, "w") as f:
        json.dump(state, f, indent=1)
    os.replace(tmp, STATE)
    return state


def main():
    cmd = sys.argv[1] if len(sys.argv) > 1 else "sync"
    if cmd == "sync":
        st = sync()
        print(f"{st['trainer'].get('login')}: {st['trainer']['total']} contributions, streak {st['trainer']['streak']}, "
              f"score {st['trainer']['score']}")
        for m in st["team"]:
            print(f"  {m['name']:<12} Lv {m['level']:<3} {'/'.join(m['types'])}  stage {m['stage']}/{m['stages']}  "
                  f"{'gif' if m['gif'] else 'png' if m['png'] else 'NO SPRITE'}")
        for e in st["errors"]:
            print("  error:", e)
    elif cmd == "team":
        os.makedirs(os.path.dirname(CONF), exist_ok=True)
        with open(CONF, "w") as f:
            json.dump({"team": [x.lower() for x in sys.argv[2:8]]}, f)
        print("team set:", ", ".join(sys.argv[2:8]))
    elif cmd == "show":
        print(open(STATE).read())
    else:
        print(__doc__)
        sys.exit(2)


if __name__ == "__main__":
    main()
