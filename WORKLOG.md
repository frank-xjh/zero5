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

## 2026-12-17T10:31:54Z | QA01 | Codex | 已完成
- 开始时间　2026-12-17T10:26:33Z
- 基线　main b790864
- 改动　两个子 Agent 分别实现密度扫描、独立核对实弹及传送带漂移。整合后逐区扫描守卫，区分同帧人数与巡逻包络，实际按键验证站射与跑射。未调整玩法。
- 文件　prototype/tests/factory_layout_test.gd、factory_density.gd 与对应 UID，快速检查和基础测试脚本，prototype/FACTORY_LAYOUT_AUDIT.md、RUNTIME_AND_LAYOUT.md、AGENTS.md、CLOUD_START.md、ROADMAP.md、TASKS.md、HANDOFF.md 和本日志。
- 验证　bash tools/cloud_smoke.sh 十项通过，隔离存档运行 bash tools/run_foundation_tests.sh 34 项通过。工厂 200 个巡逻位置、16 次实弹命中、2280 帧、94 项断言通过、1 条警告。独立 500 组随机窗口与逐像素穷举一致。临时副本下移守卫和三敌堆叠均被拒绝。未重建包。
- 遗留　第 09 区出生点等待 20 秒，守卫最右 x=1033.13，超过声明右端 71.13 px，已登记 AI04。
- 额度　未知，平台无可信余额读数，推送核验后暂停。
- 下一步　AI04 检查 prototype/scripts/factory_guard.gd 的随带位移与巡逻转向，保持玩家随带速度并消除越界告警。

## 2026-12-17T10:47:10Z | OPS05 | Codex | 已完成
- 开始时间　2026-12-17T10:42:51Z
- 基线　main adad4d8，先以 a77cb8b 登记 Claude 已开始的 AI04，再实施 OPS05。
- 改动　按依赖与优先级选任务，用唯一请求和 Git 快进约束处理并发，支持只读代领与退回。完整领取提交用作核验凭据。
- 文件　tools/agent_task.py、tools/tests/test_agent_task.py、AGENT_QUEUE.md、AGENTS.md、README.md、ROADMAP.md、TASKS.md、HANDOFF.md 和 WORKLOG.md。
- 验证　python3 -B -m unittest discover -s tools/tests -v 共 8 项通过。独立克隆争抢、同名拒绝、过期凭据、拒绝写入、入口冲突均已覆盖。远端 list 确认 AI04 在执行。仅改协作工具与文档，未重跑 Godot。
- 遗留　只读 Agent 仍需协调者代领。此机制要求所有人遵循同一个分配流程，不能阻止手工改表或重复转发同一凭据。
- 额度　未知，未获得可信账号读数，核验推送后暂停。
- 下一步　从 tools/agent_task.py 查询最新候选。当前 QA02 优先，先查看 prototype/tests/repair_lab_test.gd 的跳跃输入。

## 2026-12-17T10:55:03Z | QA02 | Codex | 已完成
- 开始时间　2026-12-17T10:48:12Z
- 基线　agent/Codex-QA02-71fae832 的 71fae83
- 改动　复用原工厂连续通关输入，按物理帧记录离开支撑前的镜头和首次接触平台，检查 24 px 落点、30 px 净空与表面。单列梯口、传送带及下落，量出看清平台后离触地还有几帧。
- 文件　prototype/tests/repair_lab_test.gd 接入 factory_jump_audit.gd，prototype/FACTORY_JUMP_AUDIT.md 记录逐跳结果和反例，prototype/RUNTIME_AND_LAYOUT.md、ROADMAP.md、TASKS.md、HANDOFF.md 和本日志同步后续复测位置。
- 验证　Godot 4.7 下 bash tools/cloud_smoke.sh 通过 10 项，bash tools/run_foundation_tests.sh 通过 34 项。连续通过 15 区并验证掉坑恢复，33 次跳上平台全部通过，10 次进梯、18 次下落另记。7 个边界样例通过。隔离副本将镜头水平跟随目标左移 90 px 后报告 22 次失败并退出 1。
- 遗留　只测现有通关路线。LV01 核实 09 区 j210 仅搭上 3.01 px 时的起跳容错，LV02 复测 5 次离开时看不全落点的下落，10 区第三次下穿仅余 9 帧。未改正式玩法或重建发行包。
- 额度　未知，平台无可信额度读数，核验推送后暂停。
- 下一步　按远端队列领取，建议 QA03 从 prototype/scripts/repair_lab.gd 的重试路径入手，隔离存档，逐区核对角色、敌人、弹体和生命是否恢复。
