"""Read-only end-of-task check. Quota is supplied by the agent, never inferred."""
import argparse
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]


def git(*args):
    return subprocess.check_output(
        ["git", *args], cwd=ROOT, text=True, timeout=30
    ).strip()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--quota", choices=("unknown", "insufficient", "sufficient"),
                        default="unknown")
    args = parser.parse_args()
    try:
        branch = git("symbolic-ref", "--short", "HEAD")
        head = git("rev-parse", "HEAD")
        dirty = bool(git("status", "--porcelain"))
        ref = "refs/heads/" + branch
        remote = git("ls-remote", "--exit-code", "origin", ref).split()[0]
    except (OSError, subprocess.SubprocessError, IndexError) as error:
        print("HOLD: unable to verify remote:", error, file=sys.stderr)
        return 2
    print(f"origin/{branch}={remote} HEAD={head} dirty={dirty} quota={args.quota}")
    if head != remote or dirty:
        print("HOLD: check local changes and remote history")
        return 2
    if args.quota != "sufficient":
        print("HOLD: synchronized, stop after handoff")
        return 1
    print("READY: synchronized, check authorization and task dependencies")
    return 0


if __name__ == "__main__":
    sys.exit(main())
