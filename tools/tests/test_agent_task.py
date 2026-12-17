"""Race separate clones against an isolated bare repository. No GitHub access."""
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

from tools import agent_task as queue


def row(code, deps="无", priority="P0", state="待领取", owner="—", entry=None):
    return f"| {code} | {priority} | {state} | {owner} | 工作 | {entry or code} | {deps} | 测试 | 中 | — |\n"


def git(folder, *args):
    return subprocess.check_output(["git", "-C", folder, *args], text=True,
                                   stderr=subprocess.PIPE).strip()


class SelectorTest(unittest.TestCase):
    def test_order_dependencies_and_busy_files(self):
        rows = queue.parse(row("GO01", priority="P2") +
                           row("GO02", "GO03、GO04") +
                           row("GO03", state="已完成", owner="Agent") +
                           row("GO04", state="进行中", owner="Claude", entry="a、b 中 B") +
                           row("GO05", "GO03、Windows") +
                           row("GO06", entry="b") + row("GO07", "GO03") +
                           row("GO08", "MISSING") + row("GO09", state="阻塞") +
                           row("GO10", state="待续", owner="Other"))
        self.assertEqual([r.code for r in queue.ready(rows, False)], ["GO07", "GO01"])
        self.assertEqual([r.code for r in queue.ready(rows, True)], ["GO05", "GO07", "GO01"])

    def test_ambiguous_data(self):
        for text in [row("QA01") * 2, row("A1", owner="Claude"), row("A1", state="进行中"), ""]:
            with self.assertRaises(queue.Hold):
                queue.parse(text)


class RemoteTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.remote = self.root / "remote.git"
        git(self.root, "init", "-q", "--bare", "-b", "main", str(self.remote))
        git(self.root, "clone", "-q", str(self.remote), "a")
        src = self.root / "a"
        (src / "TASKS.md").write_text(row("QA01") + row("QA02"))
        git(src, "add", "TASKS.md")
        git(src, "-c", "user.name=Test", "-c", "user.email=test@example.invalid",
            "commit", "-qm", "fixture")
        git(src, "push", "-q", "origin", "main")
        git(self.root, "clone", "-q", str(self.remote), "b")

    def invoke(self, folder, *args, race=False):
        # Both processes must read the same initial tip before either pushes.
        harness = """
from tools import agent_task as q
from pathlib import Path
import sys, time
q.ROOT = Path(sys.argv.pop(1))
q.ORIGINS = {str(q.ROOT.parent / 'remote')}
if sys.argv.pop(1) == 'True':
    original = q.proposal
    def barrier(*args):
        value = original(*args)
        (q.ROOT / 'ready').touch()
        for _ in range(500):
            if len(list(q.ROOT.parent.glob('*/ready'))) == 2: return value
            time.sleep(.01)
        raise RuntimeError('race barrier timeout')
    q.proposal = barrier
sys.exit(q.main())
"""
        return subprocess.run([sys.executable, "-B", "-c", harness, self.root / folder,
                               str(race), *args], cwd=queue.ROOT, text=True,
                              capture_output=True, timeout=30)

    def race(self, agent1, agent2):
        with ThreadPoolExecutor(2) as pool:
            futures = [pool.submit(self.invoke, folder, "claim", agent, race=True)
                       for folder, agent in [("a", agent1), ("b", agent2)]]
            return [f.result() for f in futures]

    def test_two_clones_and_dirty_index(self):
        src = self.root / "a"
        (src / "draft").write_text("local")
        git(src, "add", "draft")
        index = git(src, "write-tree")
        results = self.race("Alpha", "Bravo")
        for r in results:
            self.assertEqual(r.returncode, 0, r.stderr)
            _, code, owner, receipt = r.stdout.splitlines()[0].split()
            self.assertEqual(self.invoke("b", "verify", owner, code, receipt).returncode, 0)
        self.assertEqual({r.stdout.split()[1] for r in results}, {"QA01", "QA02"})
        self.assertEqual(git(src, "write-tree"), index)
        self.assertEqual(git(self.remote, "ls-tree", "--name-only", "main"), "TASKS.md")
        self.assertEqual(self.invoke("a", "claim", "Third").returncode, 1)

    def test_same_agent_cannot_double_claim(self):
        results = self.race("Claude", "Claude")
        self.assertEqual(sorted(r.returncode for r in results), [0, 1])
        self.assertEqual(git(self.remote, "rev-list", "--count", "main"), "2")

    def test_release_and_reclaim(self):
        first = self.invoke("a", "delegate", "Claude")
        self.assertEqual(first.returncode, 0, first.stderr)
        receipt = first.stdout.split()[3]
        self.assertEqual(self.invoke("b", "release", "Other", "QA01", receipt).returncode, 1)
        self.assertEqual(self.invoke("a", "release", "Claude", "QA01", receipt).returncode, 0)
        self.assertEqual(self.invoke("b", "claim", "Claude").returncode, 0)
        for action in ("verify", "release"):
            self.assertEqual(self.invoke("a", action, "Claude", "QA01", receipt).returncode, 1)

    def test_readonly_and_fork_fail_closed(self):
        # Simulate branch protection with a rejecting pre-receive hook.
        hook = self.remote / "hooks" / "pre-receive"
        hook.write_text("#!/bin/sh\nexit 1\n")
        hook.chmod(0o755)
        self.assertEqual(self.invoke("a", "claim", "Agent").returncode, 1)
        self.assertEqual(git(self.remote, "rev-list", "--count", "main"), "1")
        git(self.root / "a", "remote", "set-url", "--push", "origin", "fork.git")
        self.assertEqual(self.invoke("a", "claim", "Agent").returncode, 1)
