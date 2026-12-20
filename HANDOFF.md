# 当前开发交接

## 2026-12-20T09:26:34Z | AI03 | Gemini | 已完成

**[AI03 首领两阶段回归与清场](prototype/FACTORY_BOSS_WINDOWS.md#ai03-两阶段回归与清场) 已完成。** Gemini 在 `agent/Gemini-AI03-76f2b0a4` 上从 `76f2b0a` 开发。新增跨两轮周期、二阶段散射/冲刺/反击窗重试、真实受击死亡重开、同帧弹体/冲刺重叠击杀、同归于尽重试及结算按键回归，并修复首领归零当帧残留弹伤与通关后 `PROCESS_MODE_PAUSABLE` 弹体滞留问题。未改 AI02 攻击时序与伤害数值。

- Linux Godot 4.7 通过 18 项快速检查、43 项基础测试、9 项工具测试与双包隔离（`local` 2,960 / `portable` 143，三份反例被拒）。[AI03 回归](prototype/tests/factory_boss_regression_test.gd) 30、60、120、144 FPS 四档均通过 2,788 项检查、0 失败、摘要 `347417271`（未修复基线 60 FPS 报 21 项失败）。AI02 首领窗（`966643034`）、重试（`294109461`）、过门（`132248197`）和通用物理回放（`3333353905`）摘要不变。
- 无界面回归不替代桌面实机画面与音效听感验收；未重建 Windows 分发包或更新 ZIP。额度未知，推送核验后暂停。
- `LV03` 正由 Claude 进行中（占用 `factory_map.gd`）。队列下一项优先 `AN02`（工厂背景机械与泄压口），从 `prototype/scripts/repair_lab.gd` 的 `_draw` 与 `_draw_machinery` 着手；其他可并行项含 `ART01`、`ART02`。

## GitHub 进度

目标仓库为 [zchans/zero5](https://github.com/zchans/zero5/tree/main)，主分支 main。当前交接所在提交用 `git log -1 --oneline -- HANDOFF.md` 查看。

| 提交 | 已交付 | 验证证据 |
| --- | --- | --- |
| [6e89e35](https://github.com/zchans/zero5/commit/6e89e35) | 物理阶段、输入、布局验收、海堤接力、工厂初版 | runtime_order_test、layout_test、skyway_test |
| [24f368e](https://github.com/zchans/zero5/commit/24f368e) | 工厂 51 张前景屏、15 区、8 名守卫、首领、结算及分区重试 | repair_lab_test 连续通关，另测掉坑恢复 |
| [c668e7c](https://github.com/zchans/zero5/commit/c668e7c) | README 协作入口、任务表、交接、额度与 Git 检查工具 | 文档链接和表格检查，干净同步、未提交及额度判定分支检查 |
| [02647bc](https://github.com/zchans/zero5/commit/02647bc) | Claude 的 [QA03 重试检查](prototype/FACTORY_RETRY_AUDIT.md) 已审核合入 | 15 区、123 次重试、679 项断言，四档摘要 470065064 |
| [84de60b](https://github.com/zchans/zero5/commit/84de60b) | QA04 [双包隔离检查](CLOUD_START.md) | 本地包可进工厂，便携包可进磁轨熔炉，三份误打包反例被拒绝 |

[ART03 门过场审核](prototype/FACTORY_PASSAGES.md#art03-审核复测)在 Linux Godot 4.7 验证通过 17 项快速检查和 41 项基础测试。30、60、120、144 FPS 的通用物理回放均为 43 个采样，摘要 3333353905。QA04 重建并检查了两种 PCK，未发布构建或重建 Windows ZIP。

## 仍需处理

- 六处二维门已验证开门末帧按 R 取消切区，普通通道的同帧竞态仍待复现。初始菜单快速测试退出时仍提示 4 个 ObjectDB 实例未释放。AI04 高速带顶墙转向时单帧位移可达 0.93 px。
- HUD01 纵条中 B 标仍是原型固定值，首领入场充能时序未核实；便携包使用简化纵条。
- QA04 的内容检查以本机可读取的非空私有文件为准。裁剪、重编码等变体仍需人工审核，Windows 入口另测。
- 工厂可通关。房间顺序、守卫摆放、辅助踏板、首领逻辑、音乐等有项目适配，缺少原始事件和刷怪数据，不能声明逐帧一致。详见 [还原范围](prototype/RUNTIME_AND_LAYOUT.md)。
- LV01 先测 09 区 j210 首次接触仅搭上 3.01 px 的位置。LV02 对照 02 区走落和 10 区四次下穿，回收井第三次下穿看清落点后仅余 9 帧。
- QA01 已覆盖守卫身高与同屏密度，AI04 已消除传送带越界警告。
- 图形模式截图脚本退出时出现过音频资源未释放提示，后来增加停止播放逻辑，仍需桌面复测（AUD01 持续跟踪）。手柄和 Windows 源码启动也待实机验收。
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
