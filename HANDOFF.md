# 当前开发交接

## 2026-12-17T10:55:13Z | AI04 | Claude | 已完成

**AI04 已修复，待主 Agent 审核合并。** 第 09 区守卫被传送带推到 x=1033.13 的原因是 `move_and_slide()` 把带速 +36 px/s 叠加到守卫 −28 px/s 上，而转向只在朝外越过端点时触发，守卫 1200 帧内一次未转。现由 `prototype/scripts/rmz_classic_enemy.gd` 的 `_ground_velocity_x` 按世界速度补偿平台速度，开火与站立同样不被带走。只在面前有墙时转向，行走无前进视为受阻。修复后 1200 帧 x∈[937.83,962.13]，3600 帧越界 0.24 px，玩家随带位移仍为 ±36 px/s。

- 开始 2026-12-17T10:41:24Z，基线 main `adad4d8`，分支 claude/factory-conveyor-guard-fix-kr78vv。离线补丁交付，未推 main。
- 复现：`tools/godot-4.7/Godot_v4.7-stable_linux.x86_64 --headless --fixed-fps 60 --path prototype --script res://tests/factory_conveyor_test.gd`，252 项断言；原脚本上失败 137 项。对照数据见 [工厂审计](prototype/FACTORY_LAYOUT_AUDIT.md)，规则见 [运行规范](prototype/RUNTIME_AND_LAYOUT.md) 的「移动地面」。
- 验证：十一项快速检查、35 项基础测试通过，工厂布局 94 项断言 0 警告、16 次命中，整关通关。四档渲染帧率轨迹一致。Xvfb 截图确认画面行为，未做桌面实机与手柄验收。
- 遗留：高速带顶墙的转向帧最多走 0.93 px。额度未知，按不足处理，交付后暂停。下一项建议 AI01，从 `factory_guard.gd` 的 `_target_in_front` 开始。

## 2026-12-17T10:55:03Z | QA02 | Codex | 已完成

**接手请先看[自动领取流程](AGENT_QUEUE.md)。** 无写权限者由主 Agent 代领，代码合并仍由主 Agent 审核。

- 本轮基线为 `agent/Codex-QA02-71fae832` 的 `71fae83`。原输入连续通过工厂 15 区，33 次跳上平台均满足可视与净空要求，10 次进梯另列。详见[逐跳数据与复现](prototype/FACTORY_JUMP_AUDIT.md)。本轮只改测试及文档。
- 10 项快速检查、34 项基础测试通过。隔离副本将镜头跟随目标左移 90 px 后触发 22 次跳跃失败，退出码 1。
- 额度未知，平台无可信读数，远端核验后暂停。下次先运行 `python3 tools/agent_task.py list`，以远端队列为准。建议 QA03 从工厂重试逻辑开始，用独立存档核对各区重复重试前后的状态。

## GitHub 进度

目标仓库为 [zchans/zero5](https://github.com/zchans/zero5/tree/main)，主分支 main。当前交接所在提交用 `git log -1 --oneline -- HANDOFF.md` 查看。

| 提交 | 已交付 | 验证证据 |
| --- | --- | --- |
| [6e89e35](https://github.com/zchans/zero5/commit/6e89e35) | 物理阶段、输入、布局验收、海堤接力、工厂初版 | runtime_order_test、layout_test、skyway_test |
| [24f368e](https://github.com/zchans/zero5/commit/24f368e) | 工厂 51 张前景屏、15 区、8 名守卫、首领、结算及分区重试 | repair_lab_test 连续通关，另测掉坑恢复 |
| [c668e7c](https://github.com/zchans/zero5/commit/c668e7c) | README 协作入口、任务表、交接、额度与 Git 检查工具 | 文档链接和表格检查，干净同步、未提交及额度判定分支检查 |

游戏最近一次 Linux Godot 4.7 验证通过 11 项快速检查和 35 项基础测试。30、60、120、144 FPS 的通用物理回放均为 43 个采样，摘要 3333353905。历史包体验证显示本地 PCK 通关，便携包无私有目录及工厂入口。本轮没有重建包。

## 仍需处理

- 工厂可通关。房间顺序、守卫摆放、辅助踏板、首领逻辑、音乐等有项目适配，缺少原始事件和刷怪数据，不能声明逐帧一致。详见 [还原范围](prototype/RUNTIME_AND_LAYOUT.md)。
- LV01 先测 09 区 j210 首次接触仅搭上 3.01 px 的位置。LV02 对照 02 区走落和 10 区四次下穿，回收井第三次下穿看清落点后仅余 9 帧。
- QA01 已覆盖守卫身高与同屏密度，AI04 已消除传送带越界警告。
- 图形模式截图脚本退出时出现过音频资源未释放提示，后来增加停止播放逻辑，仍需桌面复测。手柄和 Windows 源码启动也待实机验收。
- 快照里的预构建包可能早于当前代码。新克隆按 [启动说明](CLOUD_START.md) 恢复，选源码版「修理工厂 · 突入」。不要公开私有素材或构建。

## 接手与收尾

在仓库根目录执行。第一组用于接手和游戏回归，第二组用于推送后确认。

```bash
git status -sb
git fetch origin
git log -3 --oneline
bash tools/cloud_smoke.sh
```

```bash
python3 tools/agent_checkpoint.py --quota unknown
```

额度由执行者按平台读数传入。退出码 0 表示同步且报告额度充足，1 表示同步但暂停，2 表示工作区或远端需核查。授权、依赖与测试结果由执行者另行核实。
