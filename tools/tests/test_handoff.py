"""Run from the repository root with python3 -B -m unittest discover -s tools/tests."""
import unittest

from tools.check_handoff import check


class HandoffTest(unittest.TestCase):
    old = "# 历史\n"
    table = "| QA01 | P0 | 待续 | Agent A | 高度 | tests | 无 | 命中 | 中 | 2026-12-17T09:00:00Z |"
    title = "## 2026-12-17T09:00:00Z | QA01 | Agent A | 待续"
    entry = """
- 开始时间　2026-12-17T08:00:00Z
- 基线　main abc1234
- 改动　补充高度检查
- 文件　tests
- 验证　尚未执行，缺少引擎
- 遗留　等待恢复
- 额度　未知，停止
- 下一步　QA01 恢复引擎后运行
"""

    def test_valid(self):
        for status in ["待续", "已完成", "阻塞"]:
            title = self.title.replace("待续", status)
            check("QA01", self.table.replace("待续", status), title, self.old,
                  self.old + title + self.entry)

    def test_invalid(self):
        log = self.old + self.title + self.entry
        for bad in [log.replace("历史", "改写"), self.old, log + self.title,
                    log.replace("08:00", "10:00"), log.replace("验证", "其他"),
                    log.replace("高度检查", "<请填写>"), log.replace("未知", "猜测")]:
            with self.subTest(log=bad), self.assertRaises(ValueError):
                check("QA01", self.table, self.title, self.old, bad)
        for column in ["QA01", "Agent A", "09:00", "待续"]:
            with self.subTest(column=column), self.assertRaises(ValueError):
                check("QA01", self.table.replace(column, "不一致"), self.title, self.old, log)
        with self.assertRaises(ValueError):
            check("QA01", self.table, "## 旧摘要", self.old, log)
