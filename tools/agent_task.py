"""Reserve one eligible task by fast-forwarding origin/main, without checkout."""
import argparse
from dataclasses import dataclass
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import uuid

ROOT = Path(__file__).resolve().parents[1]
REF = "refs/heads/main"
ORIGINS = {"https://github.com/zchans/zero5", "git@github.com:zchans/zero5",
           "ssh://git@github.com/zchans/zero5"}
TABLE = "TASKS.md"
TASK = re.compile(r"[A-Z]+[0-9]+")
ALIAS = re.compile(r"[A-Za-z][A-Za-z0-9_-]{0,31}")
IDENTITY = {"GIT_" + role + "_" + field: value
            for role in ("AUTHOR", "COMMITTER")
            for field, value in (("NAME", "Zero5 Project"), ("EMAIL", "zero5@users.noreply.invalid"))}


class Hold(Exception):
    """No authorization to start work."""


def git(*args, data=None, env=None, check=True):
    return subprocess.run(["git", *args], cwd=ROOT, input=data, capture_output=True,
                          env={**os.environ, "GIT_TERMINAL_PROMPT": "0", **(env or {})},
                          timeout=90, check=check)


def read(*args):
    return git(*args).stdout.decode().strip()


@dataclass(frozen=True)
class Task:
    code: str
    priority: str
    state: str
    owner: str
    title: str
    entry: str
    dependencies: str
    acceptance: str
    size: str
    timestamp: str


def parse(text):
    rows = {}
    for line in text.splitlines():
        if not line.startswith("|") or line.startswith(("| 编号 ", "| ---")):
            continue
        cells = [c.strip() for c in line.split("|")[1:-1]]
        if len(cells) != 10 or not TASK.fullmatch(cells[0]) or cells[0] in rows:
            raise Hold("任务表格式错误或编号重复")
        row = Task(*cells)
        if row.priority not in ("P0", "P1", "P2") or row.state not in (
                "待领取", "进行中", "阻塞", "待续", "已完成"):
            raise Hold(f"{row.code} 的优先级或状态无效")
        if (row.state == "待领取") != (row.owner == "—") and row.state != "阻塞":
            raise Hold(f"{row.code} 的状态和负责人不匹配")
        rows[row.code] = row
        if not row.entry.strip() or any(not path.strip() for path in row.entry.split("、")):
            raise Hold(f"{row.code} 缺少入口文件")
    if not rows:
        raise Hold("未找到任务表")
    return rows


def ready(rows, windows):
    # The first token of each entry names a file. Avoid sharing an active entry.
    def paths(row):
        return {part.strip().split()[0] for part in row.entry.split("、")}

    busy = set()
    for row in rows.values():
        if row.state == "进行中":
            busy.update(paths(row))
    for row in sorted(rows.values(), key=lambda r: r.priority):
        if row.state != "待领取" or paths(row) & busy:
            continue
        deps = row.dependencies.split("、")
        if all(d == "无" or (d == "Windows" and windows) or
               (d in rows and rows[d].state == "已完成") for d in deps):
            yield row


def snapshot():
    # Dedicated ref avoids racing other fetches in the same working copy.
    temp = "refs/agent-task/" + uuid.uuid4().hex
    try:
        git("fetch", "--no-tags", "--no-write-fetch-head", "origin", REF + ":" + temp)
        head = read("rev-parse", temp)
        text = git("show", head + ":" + TABLE).stdout.decode()
        return head, text, parse(text)
    finally:
        git("update-ref", "-d", temp, check=False)


def proposal(head, text, row, owner):
    before = f"| {row.code} | {row.priority} | {row.state} | {row.owner} |"
    state = "待领取" if owner == "—" else "进行中"
    after = f"| {row.code} | {row.priority} | {state} | {owner} |"
    if text.count(before) != 1:
        raise Hold("任务行格式异常")
    updated = text.replace(before, after, 1)
    if parse(updated)[row.code].owner != owner:
        raise Hold("写入校验失败")
    blob = git("hash-object", "-w", "--stdin", data=updated.encode()).stdout.decode().strip()
    with tempfile.TemporaryDirectory() as tmp:
        env = {"GIT_INDEX_FILE": str(Path(tmp) / "index")}
        git("read-tree", head, env=env)
        git("update-index", "--cacheinfo", "100644", blob, TABLE, env=env)
        tree = git("write-tree", env=env).stdout.decode().strip()
    # Different requests must never produce the same commit, even within one second.
    verb = "release" if owner == "—" else "claim"
    message = f"{row.code} {verb} {row.owner if verb == 'release' else owner}\n\nRequest: {uuid.uuid4().hex}\n"
    return git("commit-tree", tree, "-p", head, data=message.encode(),
               env={**IDENTITY, "TZ": "UTC"}).stdout.decode().strip()


def verify(head, rows, owner, code, receipt):
    row = rows.get(code)
    if not row or row.state != "进行中" or row.owner != owner:
        raise Hold("远端没有这个进行中的分配")
    if not re.fullmatch("[0-9a-f]{40}", receipt):
        raise Hold("请使用完整的领取提交哈希")
    # A later release/reclaim by the same owner invalidates the old receipt.
    latest = read("log", "-1", "--format=%H", "-G", rf"^\| {code} \|", head, "--", TABLE)
    if latest != receipt or read("show", "-s", "--format=%s", latest) != f"{code} claim {owner}":
        raise Hold("领取凭据不匹配或已失效，先核对任务行历史")
    return row


def run(args):
    for opts in ([], ["--push"]):
        urls = read("remote", "get-url", *opts, "--all", "origin").splitlines()
        if len(urls) != 1 or re.sub(r"\.git$", "", urls[0].rstrip("/")) not in ORIGINS:
            raise Hold("origin 必须指向唯一的 zchans/zero5 主仓库，不能从 fork 领取")
    if args.action != "list" and not ALIAS.fullmatch(args.agent):
        raise Hold("使用公开的 Agent 代号，仅限英文字母、数字、短横线和下划线")
    head, text, rows = snapshot()
    for _ in range(8):
        if args.action == "list":
            for row in rows.values():
                if row.state == "进行中":
                    print("BUSY", row.code, row.owner, row.title)
            for row in ready(rows, args.windows):
                print("READY", row.code, row.priority, row.title)
            return
        releasing = args.action == "release"
        if args.action == "verify" or releasing:
            row = verify(head, rows, args.agent, args.task, args.receipt)
            if not releasing:
                print("VERIFIED", row.code, args.agent, row.title, row.acceptance)
                return
        else:
            if any(r.state == "进行中" and r.owner.casefold() == args.agent.casefold()
                   for r in rows.values()):
                raise Hold("该代号已有进行中的任务，请核对记录，勿重复启动")
            row = next(ready(rows, args.windows), None)
            if not row:
                raise Hold("当前没有满足依赖且入口空闲的任务")
        new = proposal(head, text, row, "—" if releasing else args.agent)
        # Ordinary fast-forward only. Competing siblings cannot both be accepted.
        result = git("push", "--no-follow-tags", "origin", new + ":" + REF, check=False)
        previous = head
        head, text, rows = snapshot()
        ancestry = git("merge-base", "--is-ancestor", new, head, check=False).returncode
        if ancestry not in (0, 1):
            raise Hold("无法确认远端是否包含领取记录")
        if ancestry == 0:
            if releasing:
                print("RELEASED", row.code, new)
                return
            verify(head, rows, args.agent, row.code, new)
            print("CLAIMED", row.code, args.agent, new)
            print(row.title, "·", row.entry, "·", row.acceptance)
            print("git fetch origin main")
            print(f"git switch -c agent/{args.agent}-{row.code}-{new[:8]} {new}")
            print(f"python3 tools/agent_task.py verify {args.agent} {row.code} {new}")
            if args.action == "delegate":
                print(f"请从 https://github.com/zchans/zero5.git 新克隆，执行上面三条命令。"
                      f"仅在 VERIFIED 后按 AGENTS.md 和 ROADMAP.md 完成 {row.code}，"
                      f"勿再次领取或推送。更新交接，在本地提交后导出 "
                      f"git format-patch --binary --stdout {new}..HEAD > ../{row.code}.patch 交给主 Agent。")
            return
        if (result.returncode == 0 or head == previous or
                git("merge-base", "--is-ancestor", previous, head, check=False).returncode != 0):
            raise Hold("远端未核验成功，检查写权限、分支保护或网络。只读 Agent 请向主 Agent 申请代领")
    raise Hold("并发变更过多，请稍后重试")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="action", required=True)
    for name in ("list", "claim", "delegate", "verify", "release"):
        sub = commands.add_parser(name)
        if name != "list":
            sub.add_argument("agent")
        if name in ("verify", "release"):
            sub.add_argument("task")
            sub.add_argument("receipt")
        else:
            sub.add_argument("--windows", action="store_true", help="目标执行环境可测试 Windows")
    try:
        run(parser.parse_args())
    except (Hold, OSError, subprocess.SubprocessError, UnicodeError) as exc:
        print("HOLD:", exc if isinstance(exc, Hold) else "无法核实 Git 状态，请检查连接和权限",
              file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
