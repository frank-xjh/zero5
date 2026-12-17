# Zero5 工作日志

每轮结束在末尾追加一条，最新记录在文件底部。[当前摘要](HANDOFF.md) · [总表](TASKS.md) · [填写模板](AGENTS.md)。时间采用 UTC。用任务编号搜索同一项的多次尝试，使用 Git 历史查看当时的文件内容。

## 历史补录

以下取自 Git 提交人时间，不代表开工或验收时间。合并在同一提交的任务共用一行，历史任务编号按现有任务表对应。

| 提交时间 UTC | 编号 | 负责人 | 交付与证据 |
| --- | --- | --- | --- |
| 2026-12-16T21:33:17Z | DEV01、DEV02 | Codex | [6e89e35](https://github.com/zchans/zero5/commit/6e89e35) 统一物理与输入、加入布局检查和海堤及工厂初版。 |
| 2026-12-17T00:57:19Z | DEV03、DEV04 | Codex | [24f368e](https://github.com/zchans/zero5/commit/24f368e) 工厂扩至 15 区，加入首领、通关回放及本地包资源。 |
| 2026-12-17T07:53:54Z | OPS01 | Codex | [c668e7c](https://github.com/zchans/zero5/commit/c668e7c) 建立协作规范、任务表、交接与额度判定工具。 |

## 2026-12-17T08:01:15Z | OPS03 | Codex | 已完成
- 开始时间　2026-12-17T07:58:02Z
- 基线　main c668e7c，历史补录提交 f7a2703
- 改动　为方便下一个 Agent 定位工作内容和时间，按四阶段拆分 18 项后续工作。区分当前摘要、任务状态与历史记录，增加提交前检查。
- 文件　ROADMAP.md 写执行步骤，AGENTS.md 写维护规则，README.md 提供入口，TASKS.md、HANDOFF.md、WORKLOG.md 登记本轮，tools/check_handoff.py 和 tools/tests/test_handoff.py 实现与测试检查。
- 验证　python3 -B -m unittest discover -s tools/tests 通过，覆盖三种收尾状态、历史改写、时间倒序、遗漏字段与文件不一致。未改游戏，未重跑 Godot。
- 遗留　检查器需提交前手动执行，只检查结构与一致性。历史五项任务仅能核实提交时间。
- 额度　未知，平台未提供账号余额。推送核验后暂停。
- 下一步　QA01 从 prototype/tests/layout_test.gd 提取现有检查方法，先让工厂正常布局和两类故意错误的测试数据可区分。

## 2026-12-17T08:54:50Z | OPS04 | Codex | 已完成
- 开始时间　2026-12-17T08:49:40Z
- 基线　main 72fd56b（当前历史）
- 改动　统一项目提交身份，更新文档引用，补充新克隆下的身份检查步骤。
- 文件　AGENTS.md、TASKS.md、HANDOFF.md 和 WORKLOG.md 记录规范及交接。
- 验证　校验八条历史提交顺序、消息和各版本文件差异，检查七组快照与归档。游戏文件未修改，未重跑 Godot。
- 遗留　检查范围限于仓库可见内容，第三方复制与外部缓存需另行处理。
- 额度　未知，未取得账号额度读数，核验远端后暂停。
- 下一步　QA01 从 prototype/tests/layout_test.gd 着手，验证工厂守卫射击高度及密度。
