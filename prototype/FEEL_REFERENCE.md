# GBA Zero 手感基线

本文件记录手感实验室的证据、换算和已知偏差。目标不是声称掌握 Capcom 官方源码，而是建立一套可复测、可替换的 60 Hz 基线。

## 证据等级

- **A：ROM 匹配逆向工程。** [mmzret/rmz3](https://github.com/mmzret/rmz3/tree/2a28700e0a74edd9578737c3b3435ced9d074045) 的代码能与《Zero 3》日版 ROM 匹配，但它是社区逆向工程，不是 Capcom 发布的源码。核心参考为 [移动常量](https://github.com/mmzret/rmz3/blob/2a28700e0a74edd9578737c3b3435ced9d074045/src/player/zero/util.c)、[移动状态机](https://github.com/mmzret/rmz3/blob/2a28700e0a74edd9578737c3b3435ced9d074045/src/player/zero/update.c)、[碰撞与 Hitstop](https://github.com/mmzret/rmz3/blob/2a28700e0a74edd9578737c3b3435ced9d074045/src/collision.c)、[Saber 武器判定表](https://github.com/mmzret/rmz3/blob/2a28700e0a74edd9578737c3b3435ced9d074045/src/weapon/saber.c) 和 [地面 Saber 状态](https://github.com/mmzret/rmz3/blob/2a28700e0a74edd9578737c3b3435ced9d074045/src/player/zero/attack/ground/idle.c)。
- **B：逐帧实测资料。** [Zero 1 TAS 技术说明](https://tasvideos.org/5497S) 与 [Zero 2 TAS 技术说明](https://tasvideos.org/5781S) 独立列出跑、Dash、跳和墙跳速度；[Zero 4 TAS 技术说明](https://tasvideos.org/2239S) 用于交叉检查受击无敌时长。
- **C：离散推导。** 高度与距离由上述逐帧速度及“先移动、后加重力”的更新顺序计算，再由本项目自动回放验证。

官方 [《Mega Man Zero》GBA 英文说明书](https://www.nintendo.com/eu/media/downloads/games_8/emanuals/game_boy_advance_8/Manual_GameBoyAdvance_MegaManZero_EN_DE_FR.pdf) 用于核对 D-pad、A 跳、B 攻击、L Dash 的默认操作事实，不用于提取或再发布图像。

## 严格基线

Godot 固定 60 Hz；原版 GBA 实际刷新率约 59.7275 Hz，因此现实时间约快 0.46%，但每 Tick 位移保持一致。

| 项目 | 每 Tick | Godot 数值 | 自动验收 |
| --- | ---: | ---: | --- |
| 起步 | `0.5 px`，持续 5 Tick | `30 px/s` | 按右 60 Tick 共 `112.5 px` |
| 跑、普通空中 | `2 px` | `120 px/s` | 反向输入立即换向 |
| Dash、冲跳 | `3.5 px` | `210 px/s` | 按住 29 Tick 共 `101.5 px` |
| 起跳 | `-5 px` | `-300 px/s` | 满跳峰值 `52.5 px` |
| 重力 | `+0.25 px/tick` | `900 px/s²` | 位置更新后再加重力 |
| 墙跳上升 | `-4.75 px` | `-285 px/s` | 强制离墙 7 Tick |
| 墙滑 | `1.5 px` | `90 px/s` | 30 Tick 下降 `45 px` |
| 终端下落 | `7 px` | `420 px/s` | 不超过上限 |
| Saber Hitstop | 4 Tick | 全场暂停 | 玩家、目标、投射物和关卡 Tick 均暂停 |
| 普通受击 | 16 Tick | 禁止输入 | 取消当前攻击 |
| 受击无敌 | 90 个有效 Tick | 暂停不扣减 | 两次伤害最少间隔 90 次有效更新 |

默认 `COYOTE_TICKS=0`、`JUMP_BUFFER_TICKS=0`。若后续加入辅助模式，应另存预设并保持严格基线可一键恢复，不能悄悄改变默认回放。

2026-10-24：恢复 RMZ3 普通跳起始四次 rise 检查的冲跳转换窗口（初始化 Tick 加后续 3 Tick）。窗口外不允许自由空中 Dash；地面冲跳和墙面冲跳保留各自入口。普通地面 Dash 可按方向转向，移除了额外 6 Tick 冷却。

墙跳是独立路径：普通 DM005 墙跳只把水平速度改为离墙方向，初始身体仍朝原墙；Dash 墙跳 DM006 才在离墙时立即翻面。7 Tick 强制期后，普通墙跳按离墙方向会播放 DM005/sub2 转身，Dash 墙跳改按反方向会播放 DM006/sub2 转身，两者都只显示 4 Tick，随后回到普通空中姿态。起跳时已经按住 Dash 会直接进入 DM006；先进入普通 DM005 墙跳后，在初始 command-0 的四 Tick 窗口内再按住 Dash，也会从当前 Tick 转为 DM006、把水平速度提升到 `3.5 px/tick`、立即翻向离墙方向并开始代码残影。纵速恰好为 0 的顶点 Tick仍保留墙跳上升帧，只有加重力后纵速变为正数才切换到普通下落。

地面 Dash 冲出平台时，当 Tick 仍按 `3.5 px` 完成水平移动且 `dy=0`，随后结束地面 Dash 状态并保留 `210 px/s` 的空中水平幅值。下一 Tick 先以 `dy=0` 移动、再把纵速加到 `15 px/s`；再下一 Tick 才实际下落 `0.25 px`。因此离台不会悬空，也不会因状态切换突然丢失 Dash 动量。

残影由代码保存历史世界坐标、当时动作纹理和当时朝向，不是把当前帧固定画在角色身后。每 3 Tick 采样一次，最多保留 3 张，停止生成后约 9 Tick 淡出。Dash Jump 使用独立来源标志，越过顶点和进入下落仍继续采样；普通跳跃不会生成残影，落地后的普通 idle/run、贴墙、受伤和死亡会停止生成。

## 四屏 Feel Lab

`scenes/feel_lab.tscn` 的世界宽度为 `960 px`，由四个连续的 `240 × 160` 验收房组成。相机仍连续跟随 Zero，房间划分用于安排测试内容，不额外改变玩家物理。

| 屏 | X 范围 | 验收内容 |
| --- | ---: | --- |
| 1 | `0..239` | 基础跑跳、短跳、Dash、离台下落、抬高平台、第一组地刺和旧墙面传感坐标 |
| 2 | `240..479` | 两堵不同高度的垂直墙、墙滑、普通墙跳、Dash 墙跳及上升路线 |
| 3 | `480..719` | 第二组地刺、两只 PatrolEnemy、浮空平台、净高 `23 px` 的 Dash 通道和原坐标训练假人 |
| 4 | `720..959` | 入口触发区、前后门和 Scrap Behemoth；进入后才生成 Boss 并关闭入口，击败后打开两扇门 |

旧手感回归依赖的关键坐标保持不变：玩家出生点 `(42,125)`、离台平台 `Rect2(102,92,52,8)`、墙面检测柱 `Rect2(182,74,12,66)`、第一组地刺床 `Rect2(238,140,32,20)`、训练假人 `(704,127)`。地刺床的 `Rect2` 描述视觉基线；每个 `8 px` 尖齿使用同一组三角顶点建立 `CollisionPolygon2D`，伤害不会落在视觉尖端以下的整块矩形中。

第三屏低通道从 Y=`117` 到地面 Y=`140`。站立碰撞高 `30 px`，无法进入；Dash 碰撞高 `22 px`、脚底不移动，可以实际穿过。第四屏 Boss 的生命、装甲、失败重置和门状态都接入现有 Scrap Behemoth/Ferric HUD 接口，训练假人的状态信号仍保持独立。

## 武器身体与刀光动画

私人测试帧不再把 TSR 大图中的一个 `sheetIdx` 当成一个完整时序帧。`tools/render_rmz3_zero_reference.gd` 读取 RMZ3 的 `metasprite.json`，按每个 OAM 子精灵的 tile、位置和翻转重新合成身体、独立刀光、Buster 弹体和蓄力特效。身体使用 `96 × 96` 画布及 `(50,72)` 原作 OAM 原点；刀光和蓄力特效使用 `160 × 128` 画布及 `(80,96)` 原点；弹体使用 `96 × 64` 画布及 `(48,32)` 原点。身体动作的 `sequence.json` 轨道明确录入 `private_zero_sprite_set.gd`；刀光和战斗特效轨道则分别由 `tools/build_rmz3_saber_resources.gd`、`tools/build_rmz3_combat_resources.gd` 从 OAM manifest 生成 Resource，运行时不直接解析原始 JSON。地面三连身体动画严格使用 `18 / 24 / 34 Tick`；移动斩是独立单次攻击，先显示 DM021 2 Tick、再显示 DM022 14 Tick，总计 16 Tick；Dash 斩原作轨道为 `20 Tick`，当前 18 Tick 攻击只截掉最后两 Tick；地面和空中蓄力原作轨道为 `26 Tick`，当前 25 Tick 攻击只截掉最后一 Tick。

Buster 当前射击冷却是 10 Tick，因此原作身体动作约 `2 / 4 / 16` 的三阶段只在显示层适配为 `2 / 4 / 4`。普通弹使用 DM133；半蓄力使用 DM134 形成 8 Tick 后切换 DM135 飞行；全蓄力使用 DM136 形成 8 Tick 后切换 DM137 飞行。三种弹速分别为 `285 / 360 / 420 px/s`，基础伤害为 `2 / 6 / 12`，碰撞尺寸为 `8 × 8 / 18 × 16 / 24 × 20`。弹体实体从 RMZ3 `CreateBuster` 的姿态枪口偏移生成：站立 `±30,-21`、奔跑 `±32,-18`、Dash `±36,-16`、空中 `±30,-22`、贴墙离墙侧 `±27,-18`；运行时再加身体 OAM 原点到 Godot 玩家节点的 `(2,12)` 校正。半/全蓄力形成阶段冻结发射方向与 Y，只在非贴墙姿态跟随玩家 X，并使用各自的原作水平展开轨道。普通跑步、跑射和移动斩共享玩家本地的原作四 Tick 步态时钟：首次经过 command 槽位 `10,5,6,7,8,9,0,1,2,3,4`，随后按原作 `GOTO 1` 只循环后十格；切换 DM002/DM021/DM022 时不重置，Hitstop 期间也冻结。Buster 会按实时站立、跑步、Dash、空中或贴墙状态换用身体帧。Saber 在起手时区分动作族：静止地面进入三连并锁定水平移动与朝向；按住方向的地面起手进入单次移动斩，DM021/DM022 沿用普通跑步的 command 槽位和本地步态相位，不从身体 frame 0 重播，也不接受第二、第三斩。移动斩松开方向、跳跃或切入 Dash 时按原作取消；站立连段离地或进入 Dash 后会清除缓存续段。其他攻击仍会在离地或贴墙时换用对应姿态，避免旧地面帧悬空。显示优先级固定为受伤/死亡、Saber、Buster、普通移动。Saber 最后一个逻辑 Tick 另存一帧只供当次绘制，不会延长判定或取消窗口。

当前 OAM 清单含 8 组 81 张独立刀光，Resource catalog 将 DM088/089/090/094/095/096/098/101 的各有效 submotion 展开成 11 个逐 Tick 动作。三连、移动、Dash、地面蓄力、普通/蓄力空斩和普通/蓄力墙斩均通过 `saber_visual_kind` 选择对应 Resource。`rmz_saber_hitbox_library.gd` 同步转录 `src/weapon/saber.c` 的 command 时长和原作矩形；每 Tick 可组合 1 至 5 个矩形，世界坐标与刀光共同使用 `(2,12)` actor/OAM 原点校正，左右和贴墙方向按同一视觉朝向镜像。有效期为三连一、二段 Tick 0–5，三段 0–13，移动斩 0–5，Dash 斩 0–9，普通空斩 2–9，墙斩 0–7，地面蓄力 0–17，空中蓄力 0–18，墙面蓄力 6–17；其余显示 Tick 没有伤害框。

普通空斩先播放 10 Tick 展开动作；持续按住主武器会进入 DM025 身体循环与 DM098 的 4/5/6 刀光循环，松开后播放 8 Tick 收剑。持剑判定以朝向左为源数据中心 `(-19,-1)`、尺寸 `21 × 10`、Hitstop 4 Tick，朝右时镜像；同一次持剑对每个目标只造成一次伤害。RMZ3 原作通过空斩期间按下方向进入持剑，本项目按操作需求改为持续按住 Saber 键。蓄力空斩先完整播放 sub2，Tick 18 按原状态机桥接一次 sub0 command 4 及其持剑框，Tick 19–24 播放无伤害的收尾。控制命令只用于组合时间线，不会被误当成可见帧。

主、副武器蓄力阈值均为 40/120 Tick。原作两套 `SM000_BATTLE_EFFECT` 动画按装备槽区分：当前装备在主槽的武器使用 submotion 8，在副槽的武器使用 submotion 18，交换 Saber/Buster 后动画也随槽位切换；半蓄力和全蓄力共用同一动作时钟，只在达到 120 Tick 时由 palette 14 切到 palette 15。

## 碰撞基线

脚底保持在同一 Y：站立 `15×30`，Dash `26×22`，墙面 `14×30`。实验室低通道净高 `23 px`，Dash 能通过，站立不能进入。切换碰撞盒只改变高度与宽度，不移动脚底。

本地 MMZ3 Zero 原始帧默认朝左：普通动作逻辑朝左直接绘制，逻辑朝右只对角色纹理做水平镜像。附着墙面时，身体图朝原墙而墙面 Buster 固定向离墙侧发射；普通 DM005 墙跳在离墙初段继续使用朝原墙的朝向，水平速度由独立的 `wall_jump_direction` 保存，不能把离墙速度直接当作身体翻转。Dash DM006 墙跳则按原状态机在起跳或延迟升级当 Tick 翻向离墙方向。

## F2 碰撞显示

调试动作 `toggle_hitboxes` 默认绑定 `F2`，不属于正式玩法输入。在 Ferric 切片和四屏 Feel Lab 中按下后，`collision_debug_overlay.gd` 会在游戏画面上即时绘制当前物理形状：

- 绿色：Zero 身体碰撞。
- 青色：当前 Tick 的 Saber 一个或多个矩形。
- 蓝色：Buster 弹体。
- 橙色：训练假人、普通敌人和 Boss 等可受伤对象。
- 红色：地刺、敌人接触伤害和敌方投射物等危险区。
- 灰色：地面、墙、平台和房门。

Overlay 直接读取 `CollisionShape2D`、`CollisionPolygon2D` 的画布变换，并额外调用玩家的 `current_saber_hitboxes_local()`；因此 Saber 颜色框会随逐 Tick 原作判定出现、拆分、镜像和消失，而不是显示一块固定攻击范围。被禁用的碰撞不会绘制。Overlay 使用 `PROCESS_MODE_ALWAYS`，在暂停和 Hitstop 中仍保持当下帧可见，但不会改变碰撞层、伤害、时间推进或输入结果。设置菜单打开时不响应切换，避免调试键穿透暂停界面。

## RMZ3 原版 HUD 基线

私人测试版从 `assets_local/rmz3_hud/hp_gauge.png` 读取 RMZ3 的 `16 × 760` HUD 图集。`rmz_hud_gauge_layout.gd` 保留原 tile ID 和 `8 × 8` 网格：玩家血条固定在左侧 X=`0`，Boss 血条固定在右侧 X=`224`；玩家每格 4 HP，并按最大血量改变顶部位置，Boss 每层为 32 HP、共 8 段。玩家 Rank、主/副武器图标和 Boss 装甲标记也由同一布局模块给出。

`ferric_hud.gd` 继承[共用血条控件](scripts/runtime/health_gauges.gd)，在关卡开始时绘制玩家条，只有 `set_boss_active(true)` 后才绘制 Boss 条。其他关卡的接入方式和测试见[纵向血条](RUNTIME_AND_LAYOUT.md#纵向血条)。Feel Lab 仍保留原有 `FeelDebugHud` 对象和训练假人数据，但面板默认隐藏，只在 `F1` 调试模式显示；正常画面只保留 Ferric HUD 的玩家/Boss 原版纵条，且 Boss 受伤不会占用训练假人的读数。图集缺失时退回代码绘制的简化血量显示。来源、哈希和重建命令见 [ASSET_INVENTORY.md](ASSET_INVENTORY.md)。

## 专项回归

以下命令从项目根目录执行：

```bash
# 四屏布局、尖齿伤害、低通道、两名敌人与触发式 Boss
env HOME=/tmp/godot-home tools/godot-4.7/Godot_v4.7-stable_linux.x86_64 \
  --headless --path prototype --script res://tests/feel_lab_layout_test.gd

# F2 形状、分类、CollisionPolygon2D、Saber 即时框与暂停行为
env HOME=/tmp/godot-home tools/godot-4.7/Godot_v4.7-stable_linux.x86_64 \
  --headless --path prototype --script res://tests/collision_debug_overlay_test.gd

# 原版 HUD 图集、玩家/Boss 分段布局和显隐 API
env HOME=/tmp/godot-home tools/godot-4.7/Godot_v4.7-stable_linux.x86_64 \
  --headless --path prototype --script res://tests/rmz3_hud_test.gd

# Saber 数据表及玩家逐 Tick 物理集成
env HOME=/tmp/godot-home tools/godot-4.7/Godot_v4.7-stable_linux.x86_64 \
  --headless --path prototype --script res://tests/rmz_saber_hitbox_library_test.gd
env HOME=/tmp/godot-home tools/godot-4.7/Godot_v4.7-stable_linux.x86_64 \
  --headless --path prototype --script res://tests/rmz_saber_hitbox_integration_test.gd
```

四屏视觉截图由 `tests/capture_feel_lab.gd` 生成到 `screenshots/feel_lab/room_*.png`。该脚本需要图形环境；WSL 可使用 `xvfb-run -a` 启动。

## 当前近似与待补项

- 地面三连斩总动作长和身体动画已设为 18、24、34 Tick，前 6 Tick 后接受缓存转段；碰撞表和 command 有效期已来自 RMZ3，但连段缓存、动作所有权和 Godot 输入采样仍是本原型实现，尚未逐状态复刻原版玩家攻击代码。
- 常用 Saber 已使用对应角色本体帧、8 组独立 weapon 刀光和逐 command 原作多矩形判定；伤害值、一次攻击去重规则与全场 Hitstop 的 Godot 接入仍需在 Boss、可破坏物和多目标场景继续验证。
- 训练假人尚未实现 Boss 的 `comboLv` 穿透无敌规则；当前用于验证攻击有效帧和一次攻击只命中一次。
- Saber/Buster 的 40/120 Tick 蓄力阈值、Buster 弹速、伤害、碰撞尺寸与 8 Tick 形成阶段来自当前 RMZ3 逆向工程数据；普通 Buster 的 10 Tick 冷却仍是本原型参数；新增梯上 Buster 采用 23 Tick 动作锁。
- Godot `CharacterBody2D` 的角落解算不等同于 GBA 原作碰撞器；单向平台穿降、移动平台承载已加入 foundation_test；斜角仍需逐关实测。
- Zero 4 的基础物理沿用只作高度可信推定。若要逐作认证，应在 BizHawk/mGBA 中对 Zero 1-4 使用相同网格逐帧导出脚点坐标再比较。


## 2026-10-24 新增基础交互

梯子 120px/s（2px/Tick），DM007 的进入/登顶/静止停帧、DM013/029 梯上武器与 DM102 刀光。水中重力 450px/s²、最大落速 210px/s、墙滑 45px/s。补给、平台、门、对话、检查点、菜单的完整验收见 [BASE_SYSTEMS.md](BASE_SYSTEMS.md)。
