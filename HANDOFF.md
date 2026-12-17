# 当前开发交接

**本轮 OPS01 已完成。下一项建议 QA01，尚未领取。** 当前账号额度没有可信读数，按未知处理，本轮推送并核验后暂停。下一位先读 [协作流程](AGENTS.md) 与 [任务总表](TASKS.md)。

## GitHub 进度

目标仓库为 [zchans/zero5](https://github.com/zchans/zero5/tree/main)，主分支 main。已核验两次开发提交在远端。当前交接所在提交用 `git log -1 --oneline -- HANDOFF.md` 查看。

| 提交 | 已交付 | 验证证据 |
| --- | --- | --- |
| [6e89e35](https://github.com/zchans/zero5/commit/6e89e35) | 物理阶段、输入、布局验收、海堤接力、工厂初版 | runtime_order_test、layout_test、skyway_test |
| [24f368e](https://github.com/zchans/zero5/commit/24f368e) | 工厂 51 张前景屏、15 区、8 名守卫、首领、结算及分区重试 | repair_lab_test 连续通关，另测掉坑恢复 |
| OPS01 | README 协作入口、任务表、交接、额度与 Git 检查工具 | 文档链接和表格检查，干净同步、未提交及额度判定分支检查 |

游戏最近一次 Linux Godot 4.7 验证通过 9 项快速检查和 33 项基础测试。30、60、120、144 FPS 的通用物理回放均为 43 个采样，摘要 3333353905。本地 PCK 通关，便携包无私有目录及工厂入口。OPS01 沿用游戏验证结果，本次仅改文档和工具。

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

## 下次更新模板

任务编号和负责人 · 基线与目标分支 · 本次交付 · 验证命令和实测结果 · 尚未验证或阻塞原因 · 额度来源与判定 · 下一项、成本和首个动作 · 已核验的远端提交。交接本身的最新哈希在推送后回复用户。
