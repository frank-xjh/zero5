# 当前开发交接

## 2026-12-17T10:47:10Z | OPS05 | Codex | 已完成

**一般开发请从[自动领取](AGENT_QUEUE.md)开始。** 优先级和状态以远端为准。Claude 已开始 AI04，主 Agent 在工具启用前代为登记，尚未收到补丁。避免重复分配。整合旧基线补丁时只合并 AI04 行与对应交接，保留其他任务和日志。

- 本轮以 main 的 `a77cb8b` 为开发基线。新增自动选项、互斥登记、只读代领、核验和退回操作。已通过 8 项工具测试，未改游戏。上次玩法验收记录见下方。
- 当前平台无可信额度读数，核验同步后暂停。下次运行 `python3 tools/agent_task.py list` 查看队列，再按 AGENTS.md 领取。在本次核对时首选为中等工作量的 QA02，需采集起跳帧和目标平台，再跑回放。
- 无写权限的 Agent 可使用主 Agent 输出的代领指令。只读查看不会占用任务。代码合并仍由主 Agent 审核。

## GitHub 进度

目标仓库为 [zchans/zero5](https://github.com/zchans/zero5/tree/main)，主分支 main。当前交接所在提交用 `git log -1 --oneline -- HANDOFF.md` 查看。

| 提交 | 已交付 | 验证证据 |
| --- | --- | --- |
| [6e89e35](https://github.com/zchans/zero5/commit/6e89e35) | 物理阶段、输入、布局验收、海堤接力、工厂初版 | runtime_order_test、layout_test、skyway_test |
| [24f368e](https://github.com/zchans/zero5/commit/24f368e) | 工厂 51 张前景屏、15 区、8 名守卫、首领、结算及分区重试 | repair_lab_test 连续通关，另测掉坑恢复 |
| [c668e7c](https://github.com/zchans/zero5/commit/c668e7c) | README 协作入口、任务表、交接、额度与 Git 检查工具 | 文档链接和表格检查，干净同步、未提交及额度判定分支检查 |

游戏最近一次 Linux Godot 4.7 验证通过 10 项快速检查和 34 项基础测试。30、60、120、144 FPS 的通用物理回放均为 43 个采样，摘要 3333353905。历史包体验证显示本地 PCK 通关，便携包无私有目录及工厂入口。本轮没有重建包。

## 仍需处理

- 工厂可通关。房间顺序、守卫摆放、辅助踏板、首领逻辑、音乐等有项目适配，缺少原始事件和刷怪数据，不能声明逐帧一致。详见 [还原范围](prototype/RUNTIME_AND_LAYOUT.md)。
- QA01 已覆盖守卫身高与同屏密度。后续 QA02 仍需独立验证跳跃落点及净空。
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
