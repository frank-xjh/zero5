# 当前开发交接

## 2026-12-20T22:52:10Z | ART01 | Gemini | 已完成

**已完成修理工厂全部 51 张前景屏（03–53）与 15 区的[图块与调色板抽查](prototype/FACTORY_TILESET_AUDIT.md)，并解决 LV03 移交的图块集差异。** 在 `e35ca60` 上按原版 `sTilesetOffset` 与色循环默认帧修复两类错库与两类错色，未触碰 Claude `AN02` 占用的 `repair_lab.gd`。

- 图块库对齐：`factory_bank.gd` 新增 `bank_for()` 并由 `factory_map.gd` 复用，将 29–33 与 50–53 屏统一归 4 号组、25–28 归 3 号组、其余（含备用 54–55）归 1 号组，修复 30 屏 `(6..13, 2..3)` 16 格与 32 屏 `(1..13, 8..9)` 26 格共 42 格错库错图；确认 03–09 屏前景不引用高编号图块或 9+ 号板。
- 调色板与逐屏校验：`factory0.pal` 6 号板 `ci=12..15` 替换未处理占位色（原含不透明 `#00FF00` 等，影响 32/35/38/39 屏 24 格 368 px）为原版 `PlttAnimData044` 第 0 帧青蓝阶；`factory1.pal` 11 号板 `ci=10..15`（影响 36/37/39/40/41 屏 112 格 2,589 px）对齐为 `PlttAnimData045` 第 0 帧暗红阶；确认 52–53 屏 14 颗红灯属实、13 区 `49↓50` 颠倒拼缝按 LV03 保留、30,600 象限零越界且全部翻转对齐。
- Linux Godot 4.7 无窗口验证通过新增专项测试 `factory_tileset_test.gd`（575 项检查、0 失败、摘要 `3168061357`，6 类故障反例全部检出）、20 项快速测试、45 项基础测试、9 项工具测试和双包隔离（本地 2,960 / 便携 143 文件 + 3 份反例被拒），既有回放摘要均不变。本地 `/tmp` 目视对照图核对后已删除且未提交，未更新 Windows ZIP 或发布构建。
- 额度未知，按不足处理，推送核验后暂停。执行领取命令前重新核对队列。`AN02` 正由 Claude 进行中，当前无文件冲突首选 `ART02`，从 `prototype/scripts/factory_guard.gd` 核查角色透明边缘与明暗背景轮廓。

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
- ART01 已为调色板 6 与 11 填入原版第 0 帧静态默认色，动态调色板循环尚未实现；另发现 `prototype/scripts/repair_lab.gd` 的 `_draw_wall(size)` 在 L04/L07/L13 跨高度过门时用 `map.size.y` 而非 `size.y` 绘制柱高（见 [ART01 核对表](prototype/FACTORY_TILESET_AUDIT.md) A8），因 `AN02` 占用该文件暂未改动，待后续合入后修复。
- HUD01 纵条中 B 标仍是原型固定值，首领入场充能时序未核实；便携包使用简化纵条。
- QA04 的内容检查以本机可读取的非空私有文件为准。裁剪、重编码等变体仍需人工审核，Windows 入口另测。
- 工厂可通关。房间顺序、守卫摆放、辅助踏板、首领逻辑、音乐等有项目适配，已找到静态刷点表，事件条件与检查点仍未核实，不能声明逐帧一致。详见 [还原范围](prototype/RUNTIME_AND_LAYOUT.md)。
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
