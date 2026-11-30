#!/usr/bin/env python3
"""Unit tests for GLORY's Python helpers (stdlib unittest; optional-dep tests skip cleanly)."""
import importlib.util
import io
import json
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parent.parent
SCRIPTS = ROOT / "scripts"


def load_module(name: str, filename: str):
    spec = importlib.util.spec_from_file_location(name, SCRIPTS / filename)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


try:
    import PIL  # noqa: F401
    HAS_PIL = True
except ImportError:
    HAS_PIL = False


class KeybindsTests(unittest.TestCase):
    def test_parses_lua_binds_variables_submaps_and_loops(self):
        lua = """
local mainMod = "SUPER"
local terminal = "kitty"
local ipc = "noctalia msg "

hl.bind(mainMod .. " + RETURN", hl.dsp.exec_cmd(terminal)) -- open terminal
hl.bind(mainMod .. " + SPACE", hl.dsp.global("glory:launcher"))
hl.bind(mainMod .. " + L", hl.dsp.exec_cmd(ipc .. "lockScreen lock"))
hl.bind("SUPER + mouse:272", hl.dsp.movewindow(), { mouse = true })

hl.submap("resize", function()
    hl.bind("RIGHT", hl.dsp.resizeactive(20, 0))
end)

for i = 1, 10 do
    hl.bind(mainMod .. " + " .. i, hl.dsp.workspace(i))
end
"""
        with tempfile.NamedTemporaryFile("w", suffix=".lua", delete=False) as tf:
            tf.write(lua)
            lua_path = tf.name
        try:
            proc = subprocess.run(
                [sys.executable, str(SCRIPTS / "keybinds.py"), lua_path],
                capture_output=True, text=True, check=True,
            )
        finally:
            os.unlink(lua_path)

        binds = json.loads(proc.stdout)
        by_keys = {b["keys"]: b for b in binds}

        self.assertEqual(by_keys["SUPER + RETURN"]["action"], "run kitty")
        self.assertEqual(by_keys["SUPER + RETURN"]["note"], "open terminal")
        self.assertEqual(by_keys["SUPER + SPACE"]["action"], "shell: glory:launcher")
        self.assertEqual(by_keys["SUPER + L"]["action"], "noctalia: lockScreen lock")
        self.assertEqual(by_keys["SUPER + LMB"]["submap"], "")
        self.assertEqual(by_keys["RIGHT"]["submap"], "resize")
        self.assertIn("SUPER + 1..0", by_keys)
        self.assertIn("SUPER + SHIFT + 1..0", by_keys)


class GloryApproveTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.mod = load_module("glory_approve", "glory-approve.py")

    def test_describe_limits_and_formats(self):
        self.assertEqual(self.mod.describe("Bash", {"command": "ls -la"}), "ls -la")
        self.assertIsNone(self.mod.describe("Bash", {"command": ""}))
        self.assertIsNone(self.mod.describe("Bash", {"command": "x" * 221}))
        self.assertIsNone(self.mod.describe("Bash", {"command": "a\nb\nc\nd\ne"}))
        self.assertEqual(self.mod.describe("Edit", {"file_path": "/tmp/a.py"}), "edit  /tmp/a.py")
        self.assertEqual(self.mod.describe("WebFetch", {"url": "https://example.com"}), "fetch  https://example.com")
        self.assertIsNone(self.mod.describe("Read", {"file_path": "/tmp/a.py"}))

    def test_main_emits_allow_decision_when_answered(self):
        with tempfile.TemporaryDirectory() as tmp:
            run_dir = Path(tmp) / "run"

            def fake_qs(*args):
                if args[0] == "ask":
                    rid = args[1]
                    run_dir.mkdir(parents=True, exist_ok=True)
                    (run_dir / rid).write_text("allow")
                    return True
                return True

            stdin = io.StringIO(json.dumps({
                "tool_name": "Bash",
                "tool_input": {"command": "git status"},
                "cwd": "/home/deck/Projects/glory",
            }))
            stdout = io.StringIO()
            with mock.patch.object(self.mod, "RUN", run_dir), \
                 mock.patch.object(self.mod, "settings", return_value={"approvals": True, "approvalSeconds": 5}), \
                 mock.patch.object(self.mod, "terminal_focused", return_value=False), \
                 mock.patch.object(self.mod, "qs", side_effect=fake_qs), \
                 mock.patch.object(sys, "argv", ["glory-approve.py", "claude"]), \
                 mock.patch.object(sys, "stdin", stdin), \
                 mock.patch.object(sys, "stdout", stdout), \
                 mock.patch.dict(os.environ, {}, clear=False):
                os.environ.pop("GLORY_ASK", None)
                self.mod.main()

            out = json.loads(stdout.getvalue())
            self.assertEqual(out["hookSpecificOutput"]["hookEventName"], "PermissionRequest")
            self.assertEqual(out["hookSpecificOutput"]["decision"], {"behavior": "allow"})

    def test_main_skips_when_glory_ask_env_set(self):
        stdout = io.StringIO()
        with mock.patch.object(self.mod, "settings", return_value={"approvals": True}), \
             mock.patch.object(self.mod, "qs") as m_qs, \
             mock.patch.dict(os.environ, {"GLORY_ASK": "1"}), \
             mock.patch.object(sys, "stdout", stdout):
            self.mod.main()
        m_qs.assert_not_called()
        self.assertEqual(stdout.getvalue(), "")


class PokeTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.mod = load_module("poke", "poke.py")

    def test_level_and_score_bounds(self):
        self.assertEqual(self.mod.level_for(0), 1)
        self.assertEqual(self.mod.level_for(-10), 1)
        self.assertEqual(self.mod.level_for(100000), 100)
        lv = self.mod.level_for(400)
        self.assertGreater(lv, 1)
        self.assertAlmostEqual(self.mod.score_for(1), 0.0)

    def test_sync_evolves_and_caps_streak_multiplier(self):
        species = {
            "https://pokeapi.co/api/v2/pokemon-species/charmander": {
                "evolution_chain": {"url": "https://pokeapi.co/api/v2/evolution-chain/2/"}
            },
            "https://pokeapi.co/api/v2/evolution-chain/2/": {
                "chain": {
                    "species": {"name": "charmander"},
                    "evolution_details": [],
                    "evolves_to": [{
                        "species": {"name": "charmeleon"},
                        "evolution_details": [{"min_level": 16, "trigger": {"name": "level-up"}}],
                        "evolves_to": [{
                            "species": {"name": "charizard"},
                            "evolution_details": [{"min_level": 36, "trigger": {"name": "level-up"}}],
                            "evolves_to": [],
                        }],
                    }],
                }
            },
            "https://pokeapi.co/api/v2/pokemon/charmeleon": {
                "id": 5, "types": [{"slot": 1, "type": {"name": "fire"}}],
                "stats": [{"stat": {"name": "hp"}, "base_stat": 58}],
                "sprites": {},
            },
            "https://pokeapi.co/api/v2/pokemon/charizard": {
                "id": 6, "types": [{"slot": 1, "type": {"name": "fire"}}, {"slot": 2, "type": {"name": "flying"}}],
                "stats": [{"stat": {"name": "hp"}, "base_stat": 78}],
                "sprites": {},
            },
        }

        with tempfile.TemporaryDirectory() as tmp:
            cache = Path(tmp) / "cache"
            conf = Path(tmp) / "team.json"
            state = cache / "poke-state.json"
            cache.mkdir(parents=True)
            conf.write_text(json.dumps({"team": ["charmander"]}))
            state.write_text(json.dumps({"team": [{"base": "charmander", "name": "charmander"}]}))

            with mock.patch.object(self.mod, "CACHE", str(cache)), \
                 mock.patch.object(self.mod, "SPR", str(cache / "pokemon")), \
                 mock.patch.object(self.mod, "STATE", str(state)), \
                 mock.patch.object(self.mod, "CONF", str(conf)), \
                 mock.patch.object(self.mod, "github_stats", return_value={"login": "donnie", "total": 400, "streak": 45, "today": 3}), \
                 mock.patch.object(self.mod, "fetch", side_effect=lambda url, **kw: species[url]):
                st = self.mod.sync()

        self.assertEqual(st["trainer"]["multiplier"], 1.6)  # streak capped at 30 -> 1 + 0.02*30
        self.assertEqual(st["team"][0]["name"], "charizard")  # level >= 36
        self.assertEqual(st["evolved"], ["charizard"])


@unittest.skipUnless(HAS_PIL, "Pillow not installed in this Python interpreter")
class WallcolorsTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.mod = load_module("wallcolors", "wallcolors.py")

    def test_color_buckets(self):
        self.assertEqual(self.mod.bucket(10, 10, 10), "dark")
        self.assertEqual(self.mod.bucket(245, 245, 245), "light")
        self.assertEqual(self.mod.bucket(220, 30, 30), "red")
        self.assertEqual(self.mod.bucket(30, 200, 70), "green")
        self.assertEqual(self.mod.bucket(40, 90, 230), "blue")


class PokeOutlineTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.mod = load_module("poke_outline", "poke-outline.py")

    def test_warm_missing_folder_returns_zero(self):
        with tempfile.TemporaryDirectory() as tmp:
            cache = Path(tmp) / "cache"
            missing = Path(tmp) / "nope"
            with mock.patch.object(self.mod, "CACHE", str(cache)):
                self.assertEqual(self.mod.warm(str(missing)), 0)

    def test_cached_handles_scenery_valid_and_stale_versions(self):
        with tempfile.TemporaryDirectory() as tmp:
            cache = Path(tmp) / "cache"
            cache.mkdir()
            img = Path(tmp) / "wall.png"
            img.write_bytes(b"fake")
            with mock.patch.object(self.mod, "CACHE", str(cache)):
                k = self.mod.key(str(img))
                base = cache / k
                self.assertIsNone(self.mod.cached(str(img)))

                (cache / f"{k}.json").write_text(json.dumps({"map_version": self.mod.MAP_VERSION, "ok": False}))
                self.assertEqual(self.mod.cached(str(img)), (3, "no-outline"))

                (cache / f"{k}.json").write_text(json.dumps({"map_version": self.mod.MAP_VERSION, "ok": True}))
                (cache / f"{k}-field.png").write_bytes(b"f")
                (cache / f"{k}-line.png").write_bytes(b"l")
                self.assertEqual(self.mod.cached(str(img)), (0, f"{base}-field.png {base}-line.png"))

                (cache / f"{k}.json").write_text(json.dumps({"map_version": self.mod.MAP_VERSION - 1, "ok": True}))
                self.assertIsNone(self.mod.cached(str(img)))


if __name__ == "__main__":
    unittest.main()
