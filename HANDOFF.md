# 当前开发交接

## 2026-12-17T08:54:50Z | OPS04 | Codex | 已完成

从当前 main 新克隆接手，使用 [Agent 规范](AGENTS.md) 中的项目提交身份。不要合入旧克隆的提交历史。上一轮计划仍有效。

**下一项建议 QA01，尚未领取。** 先打开 [任务总表](TASKS.md) 登记负责人，再按 [第一阶段计划](ROADMAP.md) 对照 `prototype/tests/layout_test.gd` 和工厂 PATROLS，新增守卫高度与密度测试。先测原有摆放，不改玩法数值。

- 本轮以 main 的 `72fd56b` 为更新后的基线。已复核提交身份、快照分卷、内嵌归档和文档链接。游戏及素材无改动，沿用上次玩法验收结果。
- 当前平台未提供可信的账号余额，额度判定未知。QA01 为中等工作量，需要编写正反例并运行 Godot 回归，本轮交接后暂停。
- 每次收尾更新 [任务表](TASKS.md)、[日志](WORKLOG.md) 和本页。时间、字段、专项文件及提交前检查见 [Agent 规范](AGENTS.md)。

## GitHub 进度

目标仓库为 [zchans/zero5](https://github.com/zchans/zero5/tree/main)，主分支 main。当前交接所在提交用 `git log -1 --oneline -- HANDOFF.md` 查看。

| 提交 | 已交付 | 验证证据 |
| --- | --- | --- |
| [6e89e35](https://github.com/zchans/zero5/commit/6e89e35) | 物理阶段、输入、布局验收、海堤接力、工厂初版 | runtime_order_test、layout_test、skyway_test |
| [24f368e](https://github.com/zchans/zero5/commit/24f368e) | 工厂 51 张前景屏、15 区、8 名守卫、首领、结算及分区重试 | repair_lab_test 连续通关，另测掉坑恢复 |
| [c668e7c](https://github.com/zchans/zero5/commit/c668e7c) | README 协作入口、任务表、交接、额度与 Git 检查工具 | 文档链接和表格检查，干净同步、未提交及额度判定分支检查 |

游戏最近一次 Linux Godot 4.7 验证通过 9 项快速检查和 33 项基础测试。30、60、120、144 FPS 的通用物理回放均为 43 个采样，摘要 3333353905。本地 PCK 通关，便携包无私有目录及工厂入口。

## 仍需处理

- 工厂可通关。房间顺序、守卫摆放、辅助踏板、首领逻辑、音乐等有项目适配，缺少原始事件和刷怪数据，不能声明逐帧一致。详见 [还原范围](prototype/RUNTIME_AND_LAYOUT.md)。
- 工厂缺少海堤和熔炉已有的布局自动检查。QA01 先读取 PATROLS 与实际武器射线，沿巡逻范围逐像素核对。建议新增 `prototype/tests/factory_layout_test.gd`，覆盖正常及故意放低、过密的反例，报告区域与坐标。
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
