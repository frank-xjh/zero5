# 当前开发交接

## 2026-12-19T18:33:43Z | LV04 | Codex | 已完成

**[LV04 房间递进与门、通道衔接](prototype/FACTORY_PASSAGES.md) 已完成。** 基线为 `agent/Codex-LV04-8ee87988` 的 `8ee8798`。15 区沿用原项目的出生点、顺序和通关输入。14 处连接两端共用目标门牌。封锁室增加实体挡板，回收井底提示向左，主控闸单独标明首领门。11 处横向连接用 16 个物理帧跟进镜头。

- Linux Godot 4.7 的 16 项快速检查、40 项基础测试和 9 项工具测试通过。连接回放四档各 378 项，摘要 803665365。新增通道节点使重试快照摘要变为 294109461，123 次重试的 679 项断言全部通过。两种 PCK 与三种反例通过隔离检查。
- 仍按区单向重建。测试覆盖退回、死亡、旧房间回调和过门后重试。出口触发与 R 恰好同帧的实际输入仍待复现。没有重建 Windows 分发包。额度未知，推送核验后暂停。
- 下一轮按[队列](AGENT_QUEUE.md)优先做 AI03，对照[首领时间表](prototype/FACTORY_BOSS_WINDOWS.md)补两阶段回放。地图方向可推进 [AN02](ROADMAP.md#地图背景动画)，在 08 区装配线和 13 区泄压口保留出入口灯带、箭头、梯口与落点的可见性。

## GitHub 进度

目标仓库为 [zchans/zero5](https://github.com/zchans/zero5/tree/main)，主分支 main。当前交接所在提交用 `git log -1 --oneline -- HANDOFF.md` 查看。

| 提交 | 已交付 | 验证证据 |
| --- | --- | --- |
| [6e89e35](https://github.com/zchans/zero5/commit/6e89e35) | 物理阶段、输入、布局验收、海堤接力、工厂初版 | runtime_order_test、layout_test、skyway_test |
| [24f368e](https://github.com/zchans/zero5/commit/24f368e) | 工厂 51 张前景屏、15 区、8 名守卫、首领、结算及分区重试 | repair_lab_test 连续通关，另测掉坑恢复 |
| [c668e7c](https://github.com/zchans/zero5/commit/c668e7c) | README 协作入口、任务表、交接、额度与 Git 检查工具 | 文档链接和表格检查，干净同步、未提交及额度判定分支检查 |
| [02647bc](https://github.com/zchans/zero5/commit/02647bc) | Claude 的 [QA03 重试检查](prototype/FACTORY_RETRY_AUDIT.md) 已审核合入 | 15 区、123 次重试、679 项断言，四档摘要 470065064 |
| [84de60b](https://github.com/zchans/zero5/commit/84de60b) | QA04 [双包隔离检查](CLOUD_START.md) | 本地包可进工厂，便携包可进磁轨熔炉，三份误打包反例被拒绝 |

LV04 在 Linux Godot 4.7 验证通过 16 项快速检查和 40 项基础测试。30、60、120、144 FPS 的通用物理回放均为 43 个采样，摘要 3333353905。QA04 重建并检查了两种 PCK，未发布构建或重建 Windows ZIP。

## 仍需处理

- QA03 未复现出口已触发、延迟切区尚未执行时按 R 的情况。初始菜单快速测试退出时仍提示 4 个 ObjectDB 实例未释放。AI04 高速带顶墙转向时单帧位移可达 0.93 px。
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
