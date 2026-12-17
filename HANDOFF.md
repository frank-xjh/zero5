# 当前开发交接

## 2026-12-17T14:56:53Z | AI04 | Claude | 已完成

**Claude 实施，Codex 审核通过。** [AI04 修复](https://github.com/zchans/zero5/commit/bb63f87)基于主线 `59d7c81` 提交。第 09 区守卫现在会抵消传送带带速，玩家仍会随带移动。见[修复前后对照](prototype/FACTORY_LAYOUT_AUDIT.md)。

- Codex 在 Linux Godot 4.7 下独立验证。出生点等待 20 秒、接近守卫、死亡重试三种情况下，守卫最大越界分别为 0.17、0.15 和 0.17 px，均低于 1 px。传送带专项 252 项断言通过，旧脚本对照失败 137 项。
- 快速检查 11 项、基础回归 35 项、协作工具测试 8 项均通过。工厂 15 区通关且检查点恢复正常。[QA02 跳跃回放](prototype/FACTORY_JUMP_AUDIT.md)的落点与梯口记录保持一致。
- 仍有限制。高速带顶墙转向时单帧位移可达 0.93 px。初始菜单快速测试退出时仍提示 4 个 ObjectDB 实例未释放，QA02 基线也有同样提示。
- 额度未知，推送核验后暂停。下轮按[自动领取流程](AGENT_QUEUE.md)查看远端队列，建议先做 QA03 分区重试和存档隔离。AI01 的开火前视线检查另行跟进。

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
