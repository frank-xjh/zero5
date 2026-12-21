"""Exercise the profiler CLI on a restored and imported Linux project."""
import json
import os
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory
import unittest

ROOT = Path(__file__).resolve().parents[2]
PROJECT = ROOT / "prototype"
GODOT = ROOT / "tools/godot-4.7/Godot_v4.7-stable_linux.x86_64"
READY = (os.access(GODOT, os.X_OK)
         and (PROJECT / ".godot/global_script_class_cache.cfg").is_file()
         and (PROJECT / "assets_local/rmz3_world/backgrounds/stages/repair_factory/screen.bin").is_file())


@unittest.skipUnless(READY, "requires restored Godot 4.7 and an imported factory project")
class AnimationProfileTest(unittest.TestCase):
    def setUp(self):
        tmp = TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.directory = Path(tmp.name)
        self.report = self.directory / "report.json"

    def profile(self, *args, code):
        env = dict(os.environ)
        for key in ("XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME"):
            env[key] = str(self.directory / key)
        proc = subprocess.run(
            [GODOT, "--headless", "--fixed-fps", "60", "--path", PROJECT, "--script",
             "res://tests/profile_factory_animation.gd", "--", *args],
            env=env, cwd=self.directory, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
            text=True, timeout=45)
        self.assertEqual(proc.returncode, code, proc.stdout)
        self.assertNotIn("SCRIPT ERROR:", proc.stdout)
        return proc.stdout

    def test_small_report(self):
        self.profile(self.report, "rounds=1", "frames=8", code=0)
        report = json.loads(self.report.read_text())
        self.assertEqual(set(report["zones"]), {"zone08", "zone09", "zone10", "zone11", "zone13"})
        for row in report["zones"].values():
            for mode in ("on", "frozen", "off"):
                self.assertEqual(row[mode]["n"], 8)
                self.assertEqual(row[mode]["ticks_not_one_frame"], 0)

    def test_invalid_options_preserve_report(self):
        self.report.write_text("previous")
        for arg in ("rounds=0", "frames=0", "frames=-2", "rounds=1.5", "unknown=1"):
            with self.subTest(arg=arg):
                self.assertIn("positive integers", self.profile(self.report, arg, code=2))
                self.assertEqual(self.report.read_text(), "previous")

    def test_missing_output_directory(self):
        out = self.directory / "missing/report.json"
        self.assertIn("cannot open", self.profile(out, "rounds=1", "frames=4", code=1))
        self.assertFalse(out.exists())
