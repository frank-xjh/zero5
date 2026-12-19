# 当前开发交接

## 2026-12-19T18:09:23Z | AN01 | Codex | 已完成

**[AN01 传送带动画](prototype/FACTORY_MACHINERY.md) 已完成。** 基线为 `agent/Codex-AN01-e6752a81` 的 `e6752a8`。第 08、09、10 区共 15 段带纹、双箭头和端轮按地面速度同步。没有改碰撞、玩家参数或通关输入。

- Linux Godot 4.7 通过 15 项快速检查、39 项基础测试、9 项工具测试和双包隔离检查。无界面四档传送带回放各 2,967 项，摘要 308915656。软件渲染专项共 10,599 项，检查相邻反向带的 48 种相位。重试、随带、四次下穿和 15 区通关均通过。
- 本次图形测试提前停止背景音乐以释放测试资源。常规切区与退出音频问题保留给 AUD01。未测 Windows 真机，未重建分发包。额度未知，核验远端后暂停。
- 下一轮核对[自动领取队列](AGENT_QUEUE.md)。AI03 优先补 [首领战](prototype/FACTORY_BOSS_WINDOWS.md) 跨周期与击败后清场。地图方向可并行推进 [AN02](ROADMAP.md#地图背景动画)，从第 08 区装配线和第 13 区泄压出口入手，保留传送带动画层及现有关卡输入。

## GitHub 进度

目标仓库为 [zchans/zero5](https://github.com/zchans/zero5/tree/main)，主分支 main。当前交接所在提交用 `git log -1 --oneline -- HANDOFF.md` 查看。

| 提交 | 已交付 | 验证证据 |
| --- | --- | --- |
| [6e89e35](https://github.com/zchans/zero5/commit/6e89e35) | 物理阶段、输入、布局验收、海堤接力、工厂初版 | runtime_order_test、layout_test、skyway_test |
| [24f368e](https://github.com/zchans/zero5/commit/24f368e) | 工厂 51 张前景屏、15 区、8 名守卫、首领、结算及分区重试 | repair_lab_test 连续通关，另测掉坑恢复 |
| [c668e7c](https://github.com/zchans/zero5/commit/c668e7c) | README 协作入口、任务表、交接、额度与 Git 检查工具 | 文档链接和表格检查，干净同步、未提交及额度判定分支检查 |
| [02647bc](https://github.com/zchans/zero5/commit/02647bc) | Claude 的 [QA03 重试检查](prototype/FACTORY_RETRY_AUDIT.md) 已审核合入 | 15 区、123 次重试、679 项断言，四档摘要 470065064 |
| [84de60b](https://github.com/zchans/zero5/commit/84de60b) | QA04 [双包隔离检查](CLOUD_START.md) | 本地包可进工厂，便携包可进磁轨熔炉，三份误打包反例被拒绝 |

AN01 在 Linux Godot 4.7 验证通过 15 项快速检查和 39 项基础测试。30、60、120、144 FPS 的通用物理回放均为 43 个采样，摘要 3333353905。QA04 重建并检查了两种 PCK，未发布构建或重建 Windows ZIP。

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
