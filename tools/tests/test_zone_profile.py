"""Check the zone profiler's statistics, and its CLI on a restored Linux project."""
import importlib.util
import json
import os
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory
import unittest

ROOT = Path(__file__).resolve().parents[2]
TOOL = ROOT / "tools/profile_factory_zones.py"
READY = (os.access(ROOT / "tools/godot-4.7/Godot_v4.7-stable_linux.x86_64", os.X_OK)
         and (ROOT / "prototype/.godot/global_script_class_cache.cfg").is_file()
         and (ROOT / "prototype/assets_local/rmz3_world/backgrounds/stages/repair_factory/screen.bin").is_file())
spec = importlib.util.spec_from_file_location("profile_factory_zones", TOOL)
profiler = importlib.util.module_from_spec(spec)
spec.loader.exec_module(profiler)


def entry(zone, enter):
    return {"zone": zone, "enter_ms": enter, "frame_ms": enter + 3, "usual_ms": 3, "after_ms": 3,
            "read_ms": 0, "decode_ms": enter / 2, "build_ms": 1, "new_blocks": 0}


def run(first, retry):
    """first and retry map zones to milliseconds; every other zone takes 2 ms."""
    return {"load": {"resources_ms": 80, "scene_ms": 150, "first_frame_ms": 7, "enter": entry(1, 130)},
            "first": [entry(z, first.get(z, 2)) for z in range(2, 16)],
            "retry": [entry(z, retry.get(z, 2)) for z in range(1, 16)],
            "door_end": [{"zone": 5, "frame_ms": 4, "usual_ms": 3}], "boss_art_ms": 25}


class StatisticsTest(unittest.TestCase):
    def test_nearest_rank(self):
        self.assertEqual(profiler.stats([4, 1, 3, 2]), {"n": 4, "median": 2, "p95": 4, "max": 4})
        self.assertEqual(profiler.rank(range(1, 21), 95), 19)

    def test_ranking_keeps_first_entry_and_retry_apart(self):
        report = profiler.collect([run({15: 30, 4: 20, 2: 12}, {1: 9, 8: 8, 4: 7})] * 3)
        self.assertEqual(report["slowest"], {"first": ["zone15", "zone04", "zone02"], "retry": ["zone01", "zone08", "zone04"]})
        self.assertEqual(report["load"]["total_ms"]["median"], 237)
        self.assertEqual(report["zones"]["zone15"]["first"]["rest_ms"]["median"], 14)
        # Entered during the load: listed, but not ranked as a switch.
        self.assertEqual(report["zones"]["zone01"]["first"]["enter_ms"], {"n": 3, "median": 130, "p95": 130, "max": 130})


class CommandTest(unittest.TestCase):
    def setUp(self):
        tmp = TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.directory = Path(tmp.name)
        self.report = self.directory / "report.json"

    def profile(self, *args, code):
        proc = subprocess.run([sys.executable, "-B", TOOL, *args], cwd=self.directory, text=True,
                              stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=90)
        self.assertEqual(proc.returncode, code, proc.stdout)
        return proc.stdout

    def test_bad_arguments_keep_the_old_report(self):
        self.report.write_text("previous")
        for args in (["--processes", "0"], ["--retries", "-1"], ["--retries", "x"], ["--unknown"]):
            with self.subTest(args=args):
                self.profile(self.report, *args, code=2)
                self.assertEqual(self.report.read_text(), "previous")
        self.assertIn("no such directory", self.profile(self.directory / "missing/report.json", code=2))

    @unittest.skipUnless(READY, "requires restored Godot 4.7 and an imported factory project")
    def test_small_report(self):
        self.profile(self.report, "--headless", "--processes", "1", "--retries", "2", code=0)
        report = json.loads(self.report.read_text())
        self.assertEqual(sorted(report["zones"]), [f"zone{z:02d}" for z in range(1, 16)])
        for zone in report["zones"].values():
            self.assertEqual((zone["first"]["enter_ms"]["n"], zone["retry"]["enter_ms"]["n"]), (1, 2))
            self.assertEqual(zone["retry"]["new_blocks"], [0])
        self.assertEqual(sorted(report["door_end"]), ["zone05", "zone06", "zone07", "zone08", "zone14", "zone15"])


if __name__ == "__main__":
    unittest.main()
