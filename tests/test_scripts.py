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

    def test_submap_reset_glory_ipc_and_missing_file(self):
        mod = load_module("keybinds", "keybinds.py")
        lua = """
local mainMod = "SUPER"
local ipc = "qs -c glory ipc call "
hl.submap("resize", function()
    hl.bind("RIGHT", hl.dsp.resizeactive(20, 0))
end)
if true then
    hl.bind(mainMod .. " + L", hl.dsp.exec_cmd(ipc .. "lock lock"))
end
"""
        binds = mod.parse_lua(lua)
        by_keys = {b["keys"]: b for b in binds}
        self.assertEqual(by_keys["RIGHT"]["submap"], "resize")
        self.assertEqual(by_keys["SUPER + L"]["submap"], "")
        self.assertEqual(by_keys["SUPER + L"]["action"], "glory: lock lock")

        stdout = io.StringIO()
        with mock.patch.object(sys, "stdout", stdout):
            rc = mod.main(["/nonexistent/hyprland.lua"])
        self.assertEqual(rc, 0)
        self.assertEqual(json.loads(stdout.getvalue()), [])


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


class ApplyPaletteTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.mod = load_module("apply_palette", "apply-palette.py")

    def test_apply_all_writes_gtk_kitty_hypr_and_templates(self):
        with tempfile.TemporaryDirectory() as tmp:
            cfg = Path(tmp)
            tmpl_dir = cfg / "noctalia" / "templates"
            tmpl_dir.mkdir(parents=True)
            (tmpl_dir / "rofi.rasi").write_text(
                "bg: rgba({{ colors.surface.default.red }}, {{ colors.surface.default.green }}, {{ colors.surface.default.blue }}, 80%);\n"
                "accent: {{ colors.primary.default.hex }};\n"
                "bare: {{ colors.primary.default.hex_stripped }};\n",
                encoding="utf-8",
            )
            (cfg / "noctalia" / "templates.toml").write_text(
                '[theme.templates.user.rofi]\n'
                'input_path = "$XDG_CONFIG_HOME/noctalia/templates/rofi.rasi"\n'
                'output_path = "$XDG_CONFIG_HOME/rofi/noctalia.rasi"\n',
                encoding="utf-8",
            )
            written = self.mod.apply_all({"primary": "#f7e9a8", "surface": "#15162e"}, xdg_config=cfg, reload_apps=False, state_dir=cfg / "no-state")
            self.assertEqual(len(written), 13)
            self.assertIn("@define-color accent_color #f7e9a8;", (cfg / "gtk-3.0" / "noctalia.css").read_text())
            self.assertIn("thumbnail_bg_color", (cfg / "gtk-4.0" / "noctalia.css").read_text())
            self.assertIn("cursor                #f7e9a8", (cfg / "kitty" / "themes" / "noctalia.conf").read_text())
            self.assertIn('local primary = "rgb(f7e9a8)"', (cfg / "hypr" / "noctalia.lua").read_text())
            self.assertIn('theme[hi_fg]="#f7e9a8"', (cfg / "btop" / "themes" / "glory.theme").read_text())
            self.assertIn('cursor = "#f7e9a8"', (cfg / "alacritty" / "themes" / "glory.toml").read_text())
            self.assertIn("prompt=f7e9a8ff", (cfg / "fuzzel" / "glory.ini").read_text())
            self.assertIn("gradient_color_4 = '#f7e9a8'", (cfg / "cava" / "themes" / "glory").read_text())
            self.assertIn("set -g fish_color_command f7e9a8", (cfg / "fish" / "conf.d" / "glory-colors.fish").read_text())
            self.assertIn('"keys": "#f7e9a8"', (cfg / "fastfetch" / "glory-colors.jsonc").read_text())
            self.assertTrue((cfg / "qt6ct" / "colors" / "glory.conf").is_file())
            rofi = (cfg / "rofi" / "noctalia.rasi").read_text()
            self.assertIn("rgba(21, 22, 46, 80%)", rofi)
            self.assertIn("accent: #f7e9a8;", rofi)
            self.assertIn("bare: f7e9a8;", rofi)

    def test_list_targets_and_disabled_filter(self):
        with tempfile.TemporaryDirectory() as tmp:
            cfg = Path(tmp)
            tmpl_dir = cfg / "noctalia" / "templates"
            tmpl_dir.mkdir(parents=True)
            (tmpl_dir / "rofi.rasi").write_text("accent: {{ colors.primary.default.hex }};", encoding="utf-8")
            (cfg / "noctalia" / "templates.toml").write_text(
                '[theme.templates.user.rofi]\n'
                'input_path = "$XDG_CONFIG_HOME/noctalia/templates/rofi.rasi"\n'
                'output_path = "$XDG_CONFIG_HOME/rofi/noctalia.rasi"\n',
                encoding="utf-8",
            )
            ids = [t["id"] for t in self.mod.list_targets(xdg_config=cfg, state_dir=cfg / "no-state")]
            self.assertEqual(ids, ["gtk", "kitty", "hypr", "cursor", "btop", "alacritty", "fuzzel", "cava", "fish", "fastfetch", "qt", "rofi"])
            written = self.mod.apply_all(
                {"primary": "#f7e9a8", "disabled": ["gtk", "rofi", "btop", "alacritty", "fuzzel", "cava", "fish", "fastfetch", "qt"]},
                xdg_config=cfg,
                reload_apps=False,
                state_dir=cfg / "no-state",
            )
            self.assertEqual(len(written), 2)
            self.assertFalse((cfg / "gtk-3.0" / "noctalia.css").exists())
            self.assertFalse((cfg / "rofi" / "noctalia.rasi").exists())

    def test_community_templates_discovery_and_requires_path(self):
        with tempfile.TemporaryDirectory() as tmp:
            cfg = Path(tmp) / "cfg"
            state = Path(tmp) / "state"
            app1 = state / "glow"
            app1.mkdir(parents=True)
            (app1 / "glow.json").write_text('{"accent": "{{ colors.primary.default.hex }}"}', encoding="utf-8")
            (app1 / "template.toml").write_text(
                '[catalog.glow]\nname = "Glow"\n[templates.glow]\n'
                'input_path = "glow.json"\noutput_path = "$XDG_CONFIG_HOME/glow/noctalia.json"\n',
                encoding="utf-8",
            )
            app2 = state / "missingapp"
            app2.mkdir(parents=True)
            (app2 / "a.css").write_text("x", encoding="utf-8")
            (app2 / "template.toml").write_text(
                '[catalog.missingapp]\nname = "Missing"\n[templates.missing]\n'
                'input_path = "a.css"\noutput_path = "$XDG_CONFIG_HOME/missing/a.css"\n'
                'requires_path = "$XDG_CONFIG_HOME/does-not-exist"\n',
                encoding="utf-8",
            )
            found = self.mod._community_templates(cfg, state_dir=state)
            self.assertEqual(len(found), 1)
            self.assertEqual(found[0][0], "comm:glow")

    def test_formats_filters_terminal_tokens_for_loop_and_mode(self):
        p = self.mod.normalize_palette({
            "primary": "#ff8000",
            "secondary": "#0080ff",
            "tertiary": "#00cc66",
            "error": "#ff0000",
            "surface": "#101020",
            "onSurface": "#f0f0f8",
        })
        # 8-digit Qt hex (#AARRGGBB -> #rrggbb)
        self.assertEqual(self.mod._hex("#80aabbcc"), "#aabbcc")

        tmpl = "\n".join([
            "csv={{ colors.primary.default.rgb_csv }}",
            "rgb={{ colors.primary.default.rgb }}",
            "rgba={{ colors.primary.default.rgba | set_alpha 0.5 }}",
            "clamp_hi={{ colors.primary.default.rgba | set_alpha 2.5 }}",
            "clamp_lo={{ colors.primary.default.rgba | set_alpha -0.4 }}",
            "h={{ colors.error.default.hue }} s={{ colors.error.default.saturation }} l={{ colors.error.default.lightness }}",
            "lit={{ colors.error.default.lightness | set_lightness 25 }}",
            "dark={{ colors.error.default.lightness | darken 20 }}",
            "light={{ colors.error.default.lightness | lighten 20 }}",
            "tbg={{ colors.terminal_background.default.hex }}",
            "tbw={{ colors.terminal_bright_white.default.hex }}",
            "tunk={{ colors.terminal_unknown.default.hex }}",
            "font={{ config.shell.font_family }}",
            "mode={{ mode }}",
            "<* for name, value in colors *>",
            "--{{ name | replace: \"_\", \"-\" }}: {{ value.default.hex }}; /* {{ name }} */",
            "<* endfor *>",
        ])
        rendered = self.mod.render_template_text(tmpl, p, mode="light")
        self.assertIn("csv=255, 128, 0", rendered)
        self.assertIn("rgb=rgb(255, 128, 0)", rendered)
        self.assertIn("rgba=rgba(255, 128, 0, 0.5)", rendered)
        self.assertIn("clamp_hi=rgba(255, 128, 0, 1)", rendered)
        self.assertIn("clamp_lo=rgba(255, 128, 0, 0)", rendered)
        self.assertIn("h=0 s=100 l=50", rendered)
        self.assertIn("lit=25", rendered)
        self.assertIn("dark=30", rendered)
        self.assertIn("light=70", rendered)
        self.assertIn("tbg=#101020", rendered)
        self.assertIn("tbw=#ffffff", rendered)
        self.assertIn("tunk=#f0f0f8", rendered)
        self.assertIn("font=sans-serif", rendered)
        self.assertIn("mode=light", rendered)
        self.assertIn("--on-surface: #f0f0f8; /* on_surface */", rendered)

    def test_mode_propagates_to_user_templates(self):
        with tempfile.TemporaryDirectory() as tmp:
            cfg = Path(tmp)
            tmpl_dir = cfg / "noctalia" / "templates"
            tmpl_dir.mkdir(parents=True)
            (tmpl_dir / "custom.txt").write_text("mode={{ mode }}", encoding="utf-8")
            (cfg / "noctalia" / "templates.toml").write_text(
                '[theme.templates.user.custom]\n'
                'input_path = "$XDG_CONFIG_HOME/noctalia/templates/custom.txt"\n'
                'output_path = "$XDG_CONFIG_HOME/custom/out.txt"\n',
                encoding="utf-8",
            )
            self.mod.apply_all({"primary": "#f7e9a8", "mode": "light"}, xdg_config=cfg, state_dir=cfg / "no-state", only={"custom"})
            self.assertEqual((cfg / "custom" / "out.txt").read_text(encoding="utf-8"), "mode=light")

    def test_discord_inplace_preserves_inode_and_skips_missing_parent(self):
        with tempfile.TemporaryDirectory() as tmp:
            cfg = Path(tmp) / "cfg"
            state = Path(tmp) / "state"
            app = state / "discord"
            app.mkdir(parents=True)
            (app / "theme.css").write_text("color: {{ colors.primary.default.hex }};", encoding="utf-8")
            (app / "template.toml").write_text(
                '[catalog.discord]\nname = "Discord"\n'
                '[templates.discord_vesktop]\n'
                'input_path = "theme.css"\n'
                'output_path = "$XDG_CONFIG_HOME/vesktop/themes/noctalia.css"\n'
                '[templates.discord_missing]\n'
                'input_path = "theme.css"\n'
                'output_path = "$XDG_CONFIG_HOME/nope/themes/noctalia.css"\n',
                encoding="utf-8",
            )
            theme_out = cfg / "vesktop" / "themes" / "noctalia.css"
            theme_out.parent.mkdir(parents=True)
            theme_out.write_text("old", encoding="utf-8")
            orig_ino = os.stat(theme_out).st_ino

            written = self.mod.apply_all(
                {"primary": "#123456"},
                xdg_config=cfg,
                state_dir=state,
                only={"comm:discord_vesktop", "comm:discord_missing"},
            )
            self.assertEqual(written, [str(theme_out)])
            self.assertEqual(os.stat(theme_out).st_ino, orig_ino)
            self.assertIn("#123456", theme_out.read_text(encoding="utf-8"))
            self.assertFalse((cfg / "nope" / "themes" / "noctalia.css").exists())

    def test_nested_community_post_hook_quoting_and_reload_flag(self):
        with tempfile.TemporaryDirectory() as tmp:
            cfg = Path(tmp) / "cfg"
            state = Path(tmp) / "state"
            app = state / "my app"
            nested = app / "templates"
            nested.mkdir(parents=True)
            (nested / "style.css").write_text("mode={{ mode }}", encoding="utf-8")
            (app / "template.toml").write_text(
                '[catalog.myapp]\nname = "My App"\n'
                '[templates.myapp]\n'
                'input_path = "templates/style.css"\n'
                'output_path = "$XDG_CONFIG_HOME/myapp/style.css"\n'
                "post_hook = \"bash '{{ config_dir }}/apply.sh' {{ mode }} {{ config_dir }}\"\n",
                encoding="utf-8",
            )
            with mock.patch("subprocess.Popen") as m_popen:
                self.mod.apply_all({"primary": "#aabbcc", "mode": "light"}, xdg_config=cfg, state_dir=state, reload_apps=False, only={"comm:myapp"})
                m_popen.assert_not_called()

                self.mod.apply_all({"primary": "#aabbcc", "mode": "light"}, xdg_config=cfg, state_dir=state, reload_apps=True, only={"comm:myapp"})
                m_popen.assert_called_once()
                cmd = m_popen.call_args[0][0][2]
                self.assertIn(f"'{app}/apply.sh'", cmd)
                self.assertIn(" light ", cmd)
                self.assertIn(f"'{app}'", cmd)

    def test_dry_run_only_and_cli_error_handling(self):
        with tempfile.TemporaryDirectory() as tmp:
            cfg = Path(tmp)
            written = self.mod.apply_all(
                {"primary": "#f7e9a8"},
                xdg_config=cfg,
                state_dir=cfg / "no-state",
                dry_run=True,
                only={"gtk", "alacritty"},
            )
            self.assertEqual(len(written), 3)
            self.assertFalse((cfg / "gtk-3.0" / "noctalia.css").exists())
            self.assertFalse((cfg / "alacritty" / "themes" / "glory.toml").exists())

            stdout, stderr = io.StringIO(), io.StringIO()
            with mock.patch.object(sys, "stdout", stdout), mock.patch.object(sys, "stderr", stderr):
                rc = self.mod.main(["--json", ""])
            self.assertEqual(rc, 1)
            self.assertIn("error", json.loads(stderr.getvalue()))

            stderr = io.StringIO()
            with mock.patch.object(sys, "stderr", stderr):
                rc = self.mod.main(["--file", str(cfg / "missing.json")])
            self.assertEqual(rc, 1)
            self.assertIn("error", json.loads(stderr.getvalue()))

            stdout = io.StringIO()
            with mock.patch.object(sys, "stdout", stdout), \
                 mock.patch.dict(os.environ, {"XDG_CONFIG_HOME": str(cfg), "XDG_STATE_HOME": str(cfg / "no-state")}):
                rc = self.mod.main(["--json", '{"primary":"#f7e9a8"}', "--dry-run", "--only", "gtk"])
            self.assertEqual(rc, 0)
            res = json.loads(stdout.getvalue())
            self.assertTrue(res["dry_run"])
            self.assertEqual(res["written"], 2)
            self.assertFalse((cfg / "gtk-3.0" / "noctalia.css").exists())


class PalettesTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.mod = load_module("palettes", "palettes.py")

    def test_list_and_apply_builtin_palette(self):
        with tempfile.TemporaryDirectory() as tmp:
            cfg = Path(tmp) / "cfg"
            state = Path(tmp) / "missing-state"
            items = self.mod.list_palettes(state_dir=state)
            self.assertGreaterEqual(len(items), 15)
            self.assertEqual(len(items[0]["swatches"]), 6)
            res = self.mod.apply_palette_by_name("Tokyo Night", cfg_dir=cfg, state_dir=state)
            self.assertIsNotNone(res)
            written = json.loads((cfg / "glory" / "palette.json").read_text(encoding="utf-8"))
            self.assertEqual(written["primary"], "#7aa2f7")
            self.assertEqual(written["surface"], "#1a1b26")

    def test_all_builtin_palettes_valid_and_unique(self):
        import re
        with tempfile.TemporaryDirectory() as tmp:
            cfg = Path(tmp) / "cfg"
            state = Path(tmp) / "missing-state"
            items = self.mod.list_palettes(state_dir=state, cfg_dir=cfg)
            self.assertGreaterEqual(len(items), 28)
            names = [i["name"].lower() for i in items]
            self.assertEqual(len(names), len(set(names)))
            hex_re = re.compile(r"^#[0-9a-f]{6}$")
            expected_keys = {
                "primary", "onPrimary", "primaryContainer", "secondary", "onSecondary",
                "tertiary", "error", "onError", "surface", "surfaceContainerLow",
                "surfaceContainer", "surfaceContainerHigh", "surfaceContainerHighest",
                "onSurface", "onSurfaceVariant", "outline", "outlineVariant", "shadow",
            }
            for item in items:
                self.assertEqual(len(item["swatches"]), 6)
                for sw in item["swatches"]:
                    self.assertRegex(sw, hex_re)
                pal = item["palette"]
                self.assertIn(pal["mode"], ("dark", "light"))
                for k in expected_keys:
                    self.assertRegex(pal[k], hex_re, f"{item['name']}.{k}")

    def test_light_mode_surface_container_low_cfg_dir_and_cli_errors(self):
        ap = self.mod._apply_mod()
        light = self.mod._norm_entry(
            "Daylight",
            {"surface": "#f5f5f7", "surface_container_low": "#eaeaf0", "primary": "#2255aa"},
            "glory",
            ap,
        )
        self.assertEqual(light["palette"]["mode"], "light")
        self.assertEqual(light["palette"]["onSurface"], "#181820")
        self.assertEqual(light["palette"]["surfaceContainerLow"], "#eaeaf0")

        with tempfile.TemporaryDirectory() as tmp:
            cfg = Path(tmp) / "cfg"
            state = Path(tmp) / "missing-state"
            (cfg / "glory").mkdir(parents=True)
            (cfg / "glory" / "custom-palettes.json").write_text(
                json.dumps([{"name": "Isolated Custom", "primary": "#11aa22", "surface": "#101218"}]),
                encoding="utf-8",
            )
            res = self.mod.apply_palette_by_name("Isolated Custom", cfg_dir=cfg, state_dir=state)
            self.assertIsNotNone(res)
            self.assertEqual(res["source"], "wallpaper")
            self.assertIsNone(self.mod.apply_palette_by_name("Does Not Exist", cfg_dir=cfg, state_dir=state))

            stderr = io.StringIO()
            with mock.patch.object(sys, "stderr", stderr):
                self.assertEqual(self.mod.main(["--apply", "Does Not Exist"]), 1)
            self.assertIn("unknown palette", stderr.getvalue())

            stderr = io.StringIO()
            with mock.patch.object(sys, "stderr", stderr):
                self.assertEqual(self.mod.main([]), 2)


class WallPaletteTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.mod = load_module("wallpalette", "wallpalette.py")

    def test_seed_hex_generates_and_registers_custom_swatch(self):
        with tempfile.TemporaryDirectory() as tmp:
            cfg = Path(tmp) / "cfg"
            res = self.mod.generate_and_save(seed_hex="#3388ff", name="Wall: TestBlue", cfg_dir=cfg)
            self.assertEqual(res["name"], "Wall: TestBlue")
            self.assertTrue((cfg / "glory" / "palette.json").is_file())
            custom = json.loads((cfg / "glory" / "custom-palettes.json").read_text(encoding="utf-8"))
            self.assertEqual(custom[0]["name"], "Wall: TestBlue")


class SysProbeTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.mod = load_module("sysprobe", "sysprobe.py")

    def test_probe_health_counts_updates_and_failed_units(self):
        def fake_run(cmd, timeout=8.0):
            if cmd[0] in ("checkupdates", "pacman"):
                return 0, "pkg1 1.0 -> 1.1\npkg2 2.0 -> 2.1"
            if cmd[0] == "flatpak":
                return 0, "com.example.App"
            if cmd[0] == "systemctl":
                return 0, "foo.service loaded failed failed Foo\n"
            return 1, ""

        with mock.patch.object(self.mod, "_run", side_effect=fake_run), \
             mock.patch("shutil.which", side_effect=lambda x: f"/usr/bin/{x}"):
            res = self.mod.probe_health()
        self.assertEqual(res, {"pacman": 2, "flatpak": 1, "failed": 1, "failedNames": "foo.service"})

    def test_probe_phone_parses_reachable_and_battery(self):
        def fake_run(cmd, timeout=8.0):
            s = " ".join(cmd)
            if "daemon.devices" in s:
                return 0, "dev123"
            if "isReachable" in s:
                return 0, "true"
            if "device.name" in s:
                return 0, "Pixel"
            if "battery.charge" in s:
                return 0, "87"
            if "battery.isCharging" in s:
                return 0, "false"
            return 1, ""

        with mock.patch.object(self.mod, "_run", side_effect=fake_run):
            res = self.mod.probe_phone()
        self.assertEqual(res, {"id": "dev123", "name": "Pixel", "reachable": True, "battery": 87, "charging": False})

    def test_probe_phone_failure_unreachable_and_invalid_battery(self):
        with mock.patch.object(self.mod, "_run", return_value=(1, "")):
            self.assertEqual(
                self.mod.probe_phone(),
                {"id": "", "name": "", "reachable": False, "battery": -1, "charging": False},
            )

        calls = []
        def fake_unreach(cmd, timeout=8.0):
            calls.append(" ".join(cmd))
            s = calls[-1]
            if "daemon.devices" in s:
                return 0, "dev999"
            if "isReachable" in s:
                return 0, "false"
            if "device.name" in s:
                return 0, "OfflinePhone"
            return 1, ""

        with mock.patch.object(self.mod, "_run", side_effect=fake_unreach):
            res = self.mod.probe_phone()
        self.assertEqual(res, {"id": "dev999", "name": "OfflinePhone", "reachable": False, "battery": -1, "charging": False})
        self.assertFalse(any("battery" in c for c in calls))

        def fake_bad_bat(cmd, timeout=8.0):
            s = " ".join(cmd)
            if "daemon.devices" in s:
                return 0, "dev1"
            if "isReachable" in s:
                return 0, "true"
            if "device.name" in s:
                return 0, "Phone"
            if "battery.charge" in s:
                return 0, "not-a-number"
            if "battery.isCharging" in s:
                return 0, "true"
            return 1, ""

        with mock.patch.object(self.mod, "_run", side_effect=fake_bad_bat):
            res = self.mod.probe_phone()
        self.assertEqual(res, {"id": "dev1", "name": "Phone", "reachable": True, "battery": -1, "charging": True})

    def test_probe_health_fallbacks_and_cli_dispatch(self):
        seen_cmds = []
        def fake_run(cmd, timeout=8.0):
            seen_cmds.append(cmd)
            return 0, ""

        with mock.patch.object(self.mod, "_run", side_effect=fake_run), \
             mock.patch("shutil.which", return_value=None):
            res = self.mod.probe_health()
        self.assertEqual(res, {"pacman": 0, "flatpak": 0, "failed": 0, "failedNames": ""})
        self.assertIn(["pacman", "-Qu"], seen_cmds)
        self.assertFalse(any(c[0] == "flatpak" for c in seen_cmds))

        stdout = io.StringIO()
        with mock.patch.object(self.mod, "probe_phone", return_value={"id": "x"}), \
             mock.patch.object(sys, "stdout", stdout):
            self.assertEqual(self.mod.main(["phone"]), 0)
        self.assertEqual(json.loads(stdout.getvalue()), {"id": "x"})

        stdout = io.StringIO()
        with mock.patch.object(self.mod, "probe_health", return_value={"pacman": 0}), \
             mock.patch.object(sys, "stdout", stdout):
            self.assertEqual(self.mod.main(["health"]), 0)
        self.assertEqual(json.loads(stdout.getvalue()), {"pacman": 0})

        stderr = io.StringIO()
        with mock.patch.object(sys, "stderr", stderr):
            self.assertEqual(self.mod.main([]), 2)
            self.assertEqual(self.mod.main(["bad"]), 2)


class MimeAppsTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.mod = load_module("mimeapps", "mimeapps.py")

    def test_set_set_group_and_remove_preserve_other_sections(self):
        with tempfile.TemporaryDirectory() as td:
            p = Path(td) / "mimeapps.list"
            p.write_text(
                "[Added Associations]\n"
                "text/x-lua=org.kde.kate.desktop;\n\n"
                "[Default Applications]\n"
                "application/pdf=okular.desktop;\n"
                "text/plain=kate.desktop;gedit.desktop;\n",
                encoding="utf-8",
            )
            self.mod.set_mimes(p, {"text/plain": "nvim.desktop", "text/markdown": "kate.desktop"})
            text = p.read_text(encoding="utf-8")
            self.assertIn("[Added Associations]", text)
            self.assertIn("text/x-lua=org.kde.kate.desktop;", text)
            self.assertIn("text/plain=nvim.desktop;kate.desktop;gedit.desktop;", text)
            self.assertIn("text/markdown=kate.desktop;", text)

            self.mod.set_mimes(p, {"application/pdf": None})
            text2 = p.read_text(encoding="utf-8")
            self.assertNotIn("application/pdf=", text2)
            self.assertIn("text/markdown=kate.desktop;", text2)

            out = io.StringIO()
            with mock.patch.object(self.mod, "scan_desktop_apps", return_value=({"firefox.desktop": {"id": "firefox.desktop", "name": "Firefox", "noDisplay": False}}, {"x-scheme-handler/http": ["firefox.desktop"]})), \
                 mock.patch.object(sys, "stdout", out):
                rc = self.mod.main(["--file", str(p), "set-group", "browser", "firefox"])
            self.assertEqual(rc, 0)
            data = json.loads(out.getvalue())
            browser = next(q for q in data["quick"] if q["id"] == "browser")
            self.assertEqual(browser["desktop"], "firefox.desktop")
            self.assertEqual(browser["appName"], "Firefox")


if __name__ == "__main__":
    unittest.main()
