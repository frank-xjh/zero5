# 当前开发交接

## 2026-12-17T10:31:54Z | QA01 | Codex | 已完成

**Claude 正在执行 AI04，等待离线补丁。请勿重复领取。** 第 09 区传送带会把守卫推到 x=1033.13，超过声明右端 71.13 px。先运行 [QA01 报告](prototype/FACTORY_LAYOUT_AUDIT.md) 的布局测试复现，检查 `prototype/scripts/factory_guard.gd` 和父类巡逻速度。不要改变玩家随带移动的手感。

- 本轮基线 main `b790864`。两个子 Agent 分别核实射击判定和密度算法。新增测试覆盖全部 15 区、8 名守卫，站射和跑射共 16 次均命中。未改正式玩法参数。
- 十项快速检查与 34 项基础测试通过。越界按警告报告，AI04 需检查玩家接近和重试两种情况。
- 额度未知，当前平台未提供账号余额。AI04 为中等工作量，需复测首轮等待、接近与重试，再跑通关回放。本轮同步后暂停。
- 先看 [任务表](TASKS.md)、[日志](WORKLOG.md) 和 [提交规范](AGENTS.md)。从最新 main 开始，使用项目提交身份。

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
