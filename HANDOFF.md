# 当前开发交接

## 2026-12-22T10:03:43Z | PERF03 | Claude | 已完成

**首块踏板、首颗敌弹和通关面板引起的停顿已移到载入阶段，见[载入时预热绘制](prototype/PERFORMANCE.md#载入时预热绘制perf03)。** 在 fork `frank-xjh/zero5` 的分支 `lv02-camera` 上接着 PERF02 完成，起始提交 `26fffe3`。该分支叠在尚未合并的 UX01 和 AUD01（[zchans/zero5#1](https://github.com/zchans/zero5/pull/1)）之上，应在它们之后合入。LV02、PERF01 未在上游领取，PERF02、PERF03 是本分支新增的编号，合入前请核对上游任务表。

- 着色器缓存为空时，踏板和敌弹首次出现的停顿由 92 至 100 ms 降到 28 ms 以下，载入多约 160 ms。已有缓存时载入总时长无可见差别。只改 `prototype/scripts/repair_lab.gd`。
- **第一次开枪仍停约 60 ms**，由贴图尺寸触发，推断只在软件渲染中出现，需实机确认。其他关卡未预热。
- Linux Godot 4.7 通过 26 项快速测试、51 项基础测试、16 项工具测试、双包隔离和音频退出检查。未测实体显卡和 Windows。
- 同一分支的 [PERF02 锁灯](prototype/PERFORMANCE.md#锁灯停顿修复perf02)已完成，06 区首次进入的停顿由约 125 ms 降到约 12.5 ms。
- 同一分支的 [PERF01 切区耗时](prototype/PERFORMANCE.md#修理工厂切区耗时2026-12-22)已完成，首次进入最慢为 15、04、08 区，重试最慢为 01、08、04 区。
- 同一分支的 [LV02 下落镜头](prototype/FACTORY_JUMP_AUDIT.md#lv02-下落镜头实测)已完成。站到可下穿平台时画面会缓慢下沉，手感需真人试玩。
- 同一叠加分支上的 [UX01 按键提示](prototype/INPUT_PROMPTS.md)和 [AUD01 音频释放](prototype/AUDIO_RELEASE.md)均已完成，手柄为模拟输入，音频使用 Dummy 驱动。
- 下一步可按[任务书](tasks/EDITOR.md#ext01)领取 EXT01。P1 中待领取的 OPS02 需要 Windows 实机。
- 额度未知，按不足处理，推送核验后暂停。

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

- 六处二维门已验证开门末帧按 R 取消切区，普通通道的同帧竞态仍待复现。AI04 高速带顶墙转向时单帧位移可达 0.93 px。
- 调色板 6 与 11 当前采用第 0 帧静态色。`PlttAnimData044` 和 `045` 的循环节奏尚未核实，驱动轮与泄压口使用独立的区域物理帧。
- ART02 顺带记录的范围外美术项（见 [角色透明边缘核对](prototype/FACTORY_SPRITE_EDGE_AUDIT.md)）：共享预烘焙库 `assets_local/rmz3_classic_enemies/`（`feel_lab.gd`、`ferric_slice.gd` 使用）因构建脚本未去索引 0 黑底留有黑框与躯干缺口；`rmz_classic_enemy.gd:151` 开火仍固定播放 `submotion 0` 而未串联 `1/2`；非工厂的 `foundry_boar.gd` 全局蓝键会误抠机身内部青蓝像素。
- AN03 的耗时来自软件渲染。默认窗口下 08 区 P95 为 16.36 ms，实机余量待测。
- HUD01 纵条中 B 标仍是原型固定值，首领入场充能时序未核实；便携包使用简化纵条。
- QA04 的内容检查以本机可读取的非空私有文件为准。裁剪、重编码等变体仍需人工审核，Windows 入口另测。
- 工厂可通关。房间顺序、守卫摆放、辅助踏板、首领逻辑、音乐等有项目适配，已找到静态刷点表，事件条件与检查点仍未核实，不能声明逐帧一致。详见 [还原范围](prototype/RUNTIME_AND_LAYOUT.md)。
- LV02 的预看幅度与速度待真人试玩，参数为 `repair_lab.gd` 的 `LOOK` 和 `EDGE`。
- QA01 已覆盖守卫身高与同屏密度，AI04 已消除传送带越界警告。
- 真实声卡下的退出听感（[AUD01](prototype/AUDIO_RELEASE.md)）、手柄（按[对照表](prototype/INPUT_PROMPTS.md)逐行核对）和 Windows 源码启动也待实机验收。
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
