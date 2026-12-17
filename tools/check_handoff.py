"""Check the staged handoff for one task. Never edits files or accesses the network."""
import argparse
from datetime import datetime
import re
import subprocess
import sys

UTC = "%Y-%m-%dT%H:%M:%SZ"
FIELDS = ("开始时间", "基线", "改动", "文件", "验证", "遗留", "额度", "下一步")


def read(revision, path):
    return subprocess.check_output(["git", "show", f"{revision}:{path}"], text=True)


def check(task, table, handoff, old, log):
    if not log.startswith(old):
        raise ValueError("WORKLOG.md 只能在旧记录末尾追加")
    entry = log[len(old):].strip()
    if len(re.findall(r"^## ", entry, re.M)) != 1:
        raise ValueError("每轮在 WORKLOG.md 追加一个二级标题")
    title = entry.splitlines()[0]
    if not title.startswith("## ") or "<" in title:
        raise ValueError("请填写工作日志标题")
    cells = title[3:].split(" | ")
    if len(cells) != 4 or cells[1] != task:
        raise ValueError("日志标题应为结束UTC | 本轮编号 | 负责人 | 状态")
    end, _, owner, status = cells
    if not owner.strip() or owner == "—" or status not in ("已完成", "待续", "阻塞"):
        raise ValueError("请填负责人及收尾状态")
    rows = [[c.strip() for c in row.strip("|").split("|")]
            for row in table.splitlines() if row.startswith("|")]
    match = [row for row in rows if row[0] == task]
    if len(match) != 1 or len(match[0]) != 10 or match[0][2:4] != [status, owner] or match[0][-1] != end:
        raise ValueError("TASKS.md 应有唯一匹配的编号、状态、负责人和最后交接时间")
    headings = re.findall(r"^## .*", handoff, re.M)
    if not headings or headings[0] != title:
        raise ValueError("HANDOFF.md 的首个二级标题须与本次工作日志一致")
    for field in FIELDS:
        values = re.findall(rf"^- {field}[ \t　]+(.+)$", entry, re.M)
        if len(values) != 1 or not values[0].strip() or re.search(r"<[^>]+>", values[0]):
            raise ValueError(f"日志字段缺失、重复或未填：{field}")
        if field == "开始时间" and datetime.strptime(values[0], UTC) > datetime.strptime(end, UTC):
            raise ValueError("结束时间早于开始时间")
        if field == "额度" and not values[0].startswith(("未知", "不足", "充足")):
            raise ValueError("额度须以未知、不足或充足开头")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("task")
    args = parser.parse_args()
    try:
        old = read("HEAD", "WORKLOG.md")
        table = read("", "TASKS.md")
        handoff = read("", "HANDOFF.md")
        if table == read("HEAD", "TASKS.md") or handoff == read("HEAD", "HANDOFF.md"):
            raise ValueError("请同时更新并暂存 TASKS.md 和 HANDOFF.md")
        check(args.task, table, handoff, old, read("", "WORKLOG.md"))
    except (ValueError, subprocess.CalledProcessError) as error:
        print(f"交接检查失败：{error}", file=sys.stderr)
        return 1
    print(f"{args.task} 交接检查通过")
    return 0


if __name__ == "__main__":
    sys.exit(main())
