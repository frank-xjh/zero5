"""Time the factory's scene load, first zone entries and retries.

Runs prototype/tests/profile_factory_zones.gd in one fresh process per sample,
one after another. Run nothing else meanwhile. Needs a restored and imported
project; without a display it uses xvfb-run. Percentiles use nearest rank.
"""
import argparse
import json
import math
import os
from pathlib import Path
import shutil
import subprocess
import sys
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parents[1]
GODOT = ROOT / "tools/godot-4.7/Godot_v4.7-stable_linux.x86_64"
PARTS = ("enter_ms", "frame_ms", "usual_ms", "after_ms", "read_ms", "decode_ms", "build_ms", "rest_ms")


def rank(values, p):
    return sorted(values)[math.ceil(p / 100 * len(values)) - 1]


def stats(values):
    return {"n": len(values), "median": round(rank(values, 50), 3),
            "p95": round(rank(values, 95), 3), "max": round(max(values), 3)}


def summarize(samples):
    """One row for a zone and kind: stats per part, plus the tiles it had to convert."""
    for s in samples:
        s["rest_ms"] = s["enter_ms"] - s["read_ms"] - s["decode_ms"] - s["build_ms"]
    row = {part: stats([s[part] for s in samples]) for part in PARTS}
    row["new_blocks"] = sorted({int(s["new_blocks"]) for s in samples})
    return row


def collect(runs):
    zones = {}
    for zone in range(1, 16):
        first = [e for run in runs for e in run["first"] + [run["load"]["enter"]] if e["zone"] == zone]
        retry = [e for run in runs for e in run["retry"] if e["zone"] == zone]
        zones[f"zone{zone:02d}"] = {"first": summarize(first), "retry": summarize(retry)}
    load = {k: stats([run["load"][k] for run in runs]) for k in ("resources_ms", "scene_ms", "first_frame_ms")}
    load["total_ms"] = stats([sum(run["load"][k] for k in ("resources_ms", "scene_ms", "first_frame_ms")) for run in runs])
    doors = {}
    for zone in sorted({int(e["zone"]) for e in runs[0]["door_end"]}):
        rows = [e for run in runs for e in run["door_end"] if e["zone"] == zone]
        doors[f"zone{zone:02d}"] = {k: stats([e[k] for e in rows]) for k in ("frame_ms", "usual_ms")}
    # Zone 01 is entered while the scene loads, so its first entry is not a switch.
    switches = [z for z in zones if z != "zone01"]
    slowest = {"first": sorted(switches, key=lambda z: -zones[z]["first"]["enter_ms"]["median"])[:3],
               "retry": sorted(zones, key=lambda z: -zones[z]["retry"]["enter_ms"]["median"])[:3]}
    return {"load": load, "zones": zones, "door_end": doors,
            "boss_art_ms": stats([run["boss_art_ms"] for run in runs]), "slowest": slowest}


def sample(command, directory, number, retries):
    env = dict(os.environ)
    # One home for all runs, so they share the driver's shader cache.
    for key in ("XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME"):
        env[key] = str(directory / key)
    out = directory / f"{number}.json"
    proc = subprocess.run([*command, "--", str(out), f"retries={retries}"], env=env, text=True,
                          stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=300)
    if proc.returncode or "SCRIPT ERROR:" in proc.stdout or not out.is_file():
        raise RuntimeError(f"run {number} failed ({proc.returncode})\n{proc.stdout[-3000:]}")
    return json.loads(out.read_text())


def positive(text):
    value = int(text)
    if value < 1:
        raise argparse.ArgumentTypeError("must be positive")
    return value


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("output", type=Path, help="JSON report to write")
    parser.add_argument("--processes", type=positive, default=12, help="first-entry samples per zone")
    parser.add_argument("--retries", type=positive, default=4, help="retries per zone and process")
    parser.add_argument("--resolution", default="240x160")
    parser.add_argument("--headless", action="store_true", help="script cost only, nothing is drawn")
    args = parser.parse_args()
    if not args.output.resolve().parent.is_dir():
        parser.error(f"no such directory: {args.output.parent}")
    command = [os.environ.get("GODOT_BIN", str(GODOT)), "--fixed-fps", "60", "--disable-vsync", "--audio-driver", "Dummy",
               "--resolution", args.resolution, "--path", str(ROOT / "prototype"), "--script", "res://tests/profile_factory_zones.gd"]
    if args.headless:
        command.insert(1, "--headless")
    elif not os.environ.get("DISPLAY"):
        if not shutil.which("xvfb-run"):
            parser.error("no display; install xvfb or use --headless")
        command = ["xvfb-run", "-a", "-s", "-screen 0 1280x800x24", *command]
    with TemporaryDirectory() as tmp:
        try:
            # Not counted. Mesa needs two runs to fill its shader cache; the
            # first shows what a new machine pays on top.
            early = [sample(command, Path(tmp), -i, 1) for i in range(1 if args.headless else 2)]
            runs = [sample(command, Path(tmp), i + 1, args.retries) for i in range(args.processes)]
        except (RuntimeError, OSError, subprocess.TimeoutExpired) as error:
            print(f"ZONE PROFILE {error}", file=sys.stderr)
            return 1
    report = {"meta": {**runs[0]["meta"], "processes": args.processes}, **collect(runs)}
    if not args.headless:
        report["empty_shader_cache"] = {
            "first_frame_ms": round(early[0]["load"]["first_frame_ms"], 3),
            "switch_frame_ms": {f"zone{int(e['zone']):02d}": round(e["frame_ms"], 3) for e in early[0]["first"]}}
    args.output.write_text(json.dumps(report, indent="\t") + "\n")
    load = report["load"]
    print("ZONE PROFILE load total=%.1f resources=%.1f scene=%.1f first_frame=%.1f ms" % tuple(
        load[k]["median"] for k in ("total_ms", "resources_ms", "scene_ms", "first_frame_ms")))
    for zone, kinds in report["zones"].items():
        for kind, row in kinds.items():
            print("ZONE PROFILE %s %-5s n=%d enter med=%.2f p95=%.2f max=%.2f | frame med=%.2f p95=%.2f usual=%.2f | decode=%.2f build=%.2f rest=%.2f blocks=%s" % (
                zone, kind, row["enter_ms"]["n"], *(row["enter_ms"][k] for k in ("median", "p95", "max")),
                row["frame_ms"]["median"], row["frame_ms"]["p95"], row["usual_ms"]["median"],
                *(row[k]["median"] for k in ("decode_ms", "build_ms", "rest_ms")), row["new_blocks"]))
    print("ZONE PROFILE boss art %.1f ms; slowest first %s; slowest retry %s" % (
        report["boss_art_ms"]["median"], " ".join(report["slowest"]["first"]), " ".join(report["slowest"]["retry"])))
    return 0


if __name__ == "__main__":
    sys.exit(main())
