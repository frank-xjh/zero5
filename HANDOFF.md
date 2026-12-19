# 当前开发交接

## 2026-12-19T19:21:59Z | LV05 | Codex | 已完成

**[LV05 工厂二维门](prototype/FACTORY_PASSAGES.md) 已完成。** 基线为 `agent/Codex-LV05-8ed33ef4` 的 `8ed33ef`。04、05、06、07、13、14 区的出口从原始图块与动作指令读取开门 68、关门 74 个动作帧。按[角色记录](RMZ3_ZERO_RUNTIME.md#73-doors)清除攻击、残影和速度，区分跑入与空中进入。末帧按 R 回到原区。

- Linux Godot 4.7 通过 16 项快速检查、40 项基础测试、9 项工具测试与双包隔离。四档连接检查各 1,898 项，摘要 775608290。重试各 697 项，摘要 294109461。15 区原路线增加等待控制恢复的步骤后通关。
- 地图仍单向重建，进区满血。门型分配、触发范围和 16 帧镜头跟进沿用项目设定。原始序列 4 缺第二张图集，当前开关门只用序列 0–3。没有重建 Windows 分发包。额度未知，推送核验后暂停。
- 用户要求优先对齐原版机制，已更新 [Agent 规范](AGENTS.md)和[领取顺序](TASKS.md)。下一项 LV03 从 `prototype/scripts/runtime/factory_map.gd` 与前景屏 03–19 开始核对原始相邻关系，逐项分清地形证据、推断和项目改编。其他方向保留 AI03 与 AN02。

## GitHub 进度

目标仓库为 [zchans/zero5](https://github.com/zchans/zero5/tree/main)，主分支 main。当前交接所在提交用 `git log -1 --oneline -- HANDOFF.md` 查看。

| 提交 | 已交付 | 验证证据 |
| --- | --- | --- |
| [6e89e35](https://github.com/zchans/zero5/commit/6e89e35) | 物理阶段、输入、布局验收、海堤接力、工厂初版 | runtime_order_test、layout_test、skyway_test |
| [24f368e](https://github.com/zchans/zero5/commit/24f368e) | 工厂 51 张前景屏、15 区、8 名守卫、首领、结算及分区重试 | repair_lab_test 连续通关，另测掉坑恢复 |
| [c668e7c](https://github.com/zchans/zero5/commit/c668e7c) | README 协作入口、任务表、交接、额度与 Git 检查工具 | 文档链接和表格检查，干净同步、未提交及额度判定分支检查 |
| [02647bc](https://github.com/zchans/zero5/commit/02647bc) | Claude 的 [QA03 重试检查](prototype/FACTORY_RETRY_AUDIT.md) 已审核合入 | 15 区、123 次重试、679 项断言，四档摘要 470065064 |
| [84de60b](https://github.com/zchans/zero5/commit/84de60b) | QA04 [双包隔离检查](CLOUD_START.md) | 本地包可进工厂，便携包可进磁轨熔炉，三份误打包反例被拒绝 |

LV05 在 Linux Godot 4.7 验证通过 16 项快速检查和 40 项基础测试。30、60、120、144 FPS 的通用物理回放均为 43 个采样，摘要 3333353905。QA04 重建并检查了两种 PCK，未发布构建或重建 Windows ZIP。

## 仍需处理

- 六处二维门已验证开门末帧按 R 取消切区，普通通道的同帧竞态仍待复现。初始菜单快速测试退出时仍提示 4 个 ObjectDB 实例未释放。AI04 高速带顶墙转向时单帧位移可达 0.93 px。
- QA04 的内容检查以本机可读取的非空私有文件为准。裁剪、重编码等变体仍需人工审核，Windows 入口另测。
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
