# 《洛克人 Zero 5：重生协议》项目阶段报告

> 报告日期：2026-07-16（Asia/Shanghai）  
> 工作区：`/root/workspace/rockman_zero5_fangame`  
> Windows 副本：`D:\rockman_zero5_fangame`  
> 当前性质：非官方、非商业、私人研究与手感验证项目  
> 本报告依据：当前文件、运行时代码、素材清单、ROM 提取 manifest，以及 2026-07-16 重新执行的自动化测试

## 1. 执行摘要

项目当前已经形成两部分成果：一份内容较完整的《Zero 5》游戏设计文档，以及一个可运行的 Godot 4.7 PC 手感/纵向切片原型。

已经可以实际运行和验证的内容包括：

- Zero 的跑、跳、短跳、地面 Dash、Dash Jump、墙滑、普通墙跳和 Dash 墙跳。
- 最后按下方向优先的左右输入、正确朝向、Dash 离台重力和代码历史残影。
- Z-Saber 站立三连、移动斩、Dash 斩、空斩、空中持剑、墙斩和多种蓄力斩。
- Buster 普通弹、半蓄力弹、全蓄力弹、姿态枪口坐标和主/副武器槽蓄力效果。
- 来自 RMZ3 数据的逐 Tick、多矩形 Saber 判定，以及 Buster 弹体资源。
- 玩家受伤、无敌、死亡重生、检查点、门、普通敌人、训练假人和 Scrap Behemoth 小头目。
- 四屏 Feel Lab、三房间 Ferric 灰盒切片、原作风格 HUD、五页设置菜单和 `F2` 碰撞显示。
- 日版 RMZ3 中可操作 Zero 动态动作 `0..62` 的完整专项研究提取。

项目仍然不是完整游戏，也不是 RMZ3 的完整复刻：

- Ferric 只有三房灰盒，不是设计目标中的 8-10 房正式纵向切片。
- 没有序章、八关、记忆铸造厂、最终要塞或完整剧情演出。
- 没有正式 Ferric Gharial Boss、正式敌人美术、关卡音乐、Boss 音乐和完整音效。
- Rod、Shield、EX Skill、Chip、Cyber-elf、完整 Rank、Sub Tank 和流程存档尚未实现。
- 没有原版关卡 TileSet、TileMap、房间、碰撞、敌人、Boss 或音频的通用 ROM 提取管线。
- 目前关卡和 UI 大量由 GDScript 运行时生成，尚不适合由关卡设计者在 Godot 编辑器中直接铺设和维护。

按原路线判断，阶段 1“手感实验室”已经形成可执行成果；阶段 2“Ferric 纵向切片”处于早期，已经验证了三房流程和极性机制，但尚未达到正式纵向切片的退出条件。

## 2. 项目资料入口

| 文件 | 当前用途 |
| --- | --- |
| [`README.md`](README.md) | 主 GDD，含正史边界、完整剧情、八 Boss、逐关设计、要塞、结局、工具、路线与风险 |
| [`RMZ3_ZERO_RUNTIME.md`](RMZ3_ZERO_RUNTIME.md) | RMZ3 社区反编译证据、状态机、物理、输入、武器和未知边界 |
| [`prototype/README.md`](prototype/README.md) | 原型运行、操作、设置、测试、Zero 素材重建说明 |
| [`prototype/FEEL_REFERENCE.md`](prototype/FEEL_REFERENCE.md) | 当前逐 Tick 手感基线、动作和碰撞规格、Feel Lab 布局、已知近似 |
| [`prototype/ASSET_INVENTORY.md`](prototype/ASSET_INVENTORY.md) | CC0 与私人本地素材来源、哈希和使用边界 |
| [`assets_local/rmz3_rom_extract/README.md`](assets_local/rmz3_rom_extract/README.md) | RMZ3 Zero ROM 直提取范围和使用约束 |
| [`prototype/project.godot`](prototype/project.godot) | Godot 版本、主场景、分辨率、物理 Tick、像素设置和碰撞层 |

截至报告生成时，主文档合计约 2,700 行；主 GDD 版本为 `0.4`，修订日期为 2026-07-15。

## 3. 游戏企划与剧情

### 3.1 定位

- 类型：GBA 风格 2D 像素动作平台游戏。
- 主角：仍然是 Zero 本人，不是继承者、克隆人或长得像 Zero 的新人物。
- 结构：经典洛克人式序章、八关自由选择、中段事件和最终要塞。
- 手感目标：保留 Zero 系列的高速移动、墙跳、近战和 Buster/Saber 切换。
- 首次通关目标：约 4-6 小时；熟练通关约 2-3 小时。
- 主关目标：首次 8-12 分钟，熟练 5-8 分钟。

### 3.2 Zero 回归设定

《Zero 4》结尾的牺牲仍然真实发生：Zero 的战斗身体在 Ragnarok 爆炸中毁灭。

Ragnarok 事故黑匣子在完全崩溃前捕获了仍在连续变化的 Zero Cyber-soul，并把它封入红色残片。六个月后，Ciel 负责连续意识验证与相位提取，Cerveau 制造新身体，Zero 本人主动同意进入身体。

这套设定受到五项约束：

1. 不修改《Zero 4》中身体毁灭和牺牲的事实。
2. 返回的是连续的真实 Cyber-soul，不用复制品冒充本人。
3. 条件依赖一次性的 Ragnarok 残骸，不能批量复活死者。
4. Zero 不因回归获得永生，反而成为 AION 争夺的唯一异常样本。
5. 结局必须重新连接到 ZX 时代只能继承 Zero 力量、不能继续召回实体 Zero 的历史状态。

### 3.3 世界与主要人物

故事发生在《Zero 4》约六个月后。Neo Arcadia 中央政权已经崩溃，Area Zero 正在成为人类与 Reploid 共同治理的重建区。冲突从单纯的种族战争转向资源、身份、档案和社会控制。

- **Zero**：拒绝被当作政治象征，确认有人受威胁后直接行动，以选择而不是身体定义自己。
- **Ciel**：负责科学验证、重建技术与伦理决策，寻找不要求 Zero 牺牲的方案。
- **Neige**：代表幸存人类和临时议会，负责疏散、配给、公开监督和政治程序。
- **Cerveau**：负责新身体工程与终局连接维护，明确自己能制造身体但不能制造灵魂。
- **Alouette**：负责现场救援通讯，逐步成长为独立协调多支小队的指挥者。
- **AION**：旧 Neo Arcadia 的自治身份与秩序网络；它认为社会冲突来自身份不稳定，试图把所有 Reploid 恢复到系统认定的固定岗位。

AION 不是 Weil 的新身体，也不是享受痛苦的反派。它能调用旧档案、维护网和民生设施，但不能凭空创造灵魂，也不能改写人类人格。Zero 是唯一已知在不同身体间仍保持连续自我的个体，因此成为其跨身体身份认证的“根密钥”。

### 3.4 完整流程

1. **序章：坠星回收区**  
   Zero 从 Ragnarok 白光连续进入六个月后的求救现场，依次恢复 Buster、Dash 和 Z-Saber，击败“瓦砾蝎狮”。
2. **八关开放**  
   Area Zero 基地提供任务、装备、档案、训练和设施恢复查看。
3. **完成 2 关**  
   难民进入 Area Zero，AION 开始发送强制岗位通知。
4. **完成 4 关**  
   AION 失去仲裁多数，强制进入中段关“记忆铸造厂”。
5. **中段 Boss：Pale Zero**  
   玩家面对只会复制动作记录、无法复制自由选择的白色 Zero 壳体；重点不是再次怀疑主角真假。
6. **完成 6 关**  
   Ciel 确认 AION 企图利用 Zero 校准身份系统，Neige 推动民生设施切换离线旁路。
7. **完成 8 关**  
   八枚仲裁密钥定位 Noah Core，居民开始离线疏散。
8. **最终要塞**  
   Reconstruction Spine、Hall of Names、Eightfold Vault 和 Noah Core。
9. **最终战**  
   AION Archivist、Palingenesis Ark、Root AION 三阶段。
10. **结局**  
    Zero 进入根 Cyberspace 分离 AION 与民生系统，为阻止 AION 沿返程通道逃出而主动切断桥梁，完整意识落入无法索引的深层 Cyberspace，官方状态为失踪。

### 3.5 八 Boss 与技能

| Boss | 关卡 | 核心关卡动词 | 获得技能 | 弱点 |
| --- | --- | --- | --- | --- |
| Cinder Shrike | 太阳能焚化场 | 追赶热浪、开闭隔热门 | Flare Wing | Tidal Guard |
| Abyss Nautilus | 洪水控制档案库 | 改变水位与洋流 | Tidal Guard | Volt Arc |
| Tempest Albatross | 高空气流阵列 | 借风道移动、接地避雷 | Volt Arc | Polarity Drive |
| Ferric Gharial | 废料峡谷 | 拉推金属锚点 | Polarity Drive | Flare Wing |
| Cryos Lynx | 低温基因库 | 相变地板与保存舱 | Frost Fang | Solar Bloom |
| Helio Scarab | Area Zero 温室 | 光照、藤蔓与镜面 | Solar Bloom | Shade Counter |
| Noctis Chameleon | Neo Arcadia 纪念馆 | 辨认伪造记录与实体 | Shade Counter | Echo Break |
| Resonance Jackal | 地下讯号圣堂 | 可视声波改变物体状态 | Echo Break | Frost Fang |

技能形成两组四环克制。每项技能同时具有战斗作用和有限的可选探索作用，主线不要求大规模回溯。

### 3.6 OOC 约束

- Zero 不长篇怀疑自己真假，不主动寻死，不替 Ciel 和 Neige 决定政治。
- Zero 先保护现场生命，再讨论身份；面对有自主意识的 Boss 会给一次停手机会。
- Ciel 不因思念偷偷制造复制品，不隐瞒风险，不把所有问题交给 Zero 战斗解决。
- Neige 不退回种族偏见工具人，必须承担疏散、监督与制度建设。
- AION 不能变成另一个 Weil，能力必须受旧维护网络、Reploid 档案和民生权限限制。

详细逐关节拍、敌人安排、Boss 招式和对白规则仍以 [`README.md`](README.md) 第 5-12 节为准。

## 4. 技术与手感基线

| 项目 | 当前值 |
| --- | --- |
| 引擎 | Godot `4.7.stable.official.5b4e0cb0f` |
| 平台 | Windows / Linux x86-64 PC 原型 |
| 内部分辨率 | `240 × 160` |
| 逻辑/物理 | 固定 `60 Hz` |
| 显示 | 整数缩放、最近邻、2D 顶点和变换像素吸附 |
| 玩法网格目标 | `16 × 16` metatile，由 `8 × 8` 图块组成 |
| 主场景 | `res://scenes/ferric_slice.tscn` |
| 独立实验室 | `res://scenes/feel_lab.tscn` |

当前核心移动参数：

| 动作 | 每 Tick | Godot 数值 |
| --- | ---: | ---: |
| 起步 | `0.5 px`，5 Tick | `30 px/s` |
| 跑步/普通空中 | `2 px` | `120 px/s` |
| Dash/Dash Jump | `3.5 px` | `210 px/s` |
| 起跳 | `-5 px` | `-300 px/s` |
| 重力 | `+0.25 px/tick²` | `900 px/s²` |
| 墙跳纵速 | `-4.75 px` | `-285 px/s` |
| 墙滑 | `1.5 px` | `90 px/s` |
| 最大下落 | `7 px` | `420 px/s` |

默认 `COYOTE_TICKS=0`、`JUMP_BUFFER_TICKS=0`。PC 原型按 60.000 Hz 工作；GBA 实机约 59.7275 Hz，因此只能保持逐 Tick 数值，不应把现实秒数视为完全一致。

## 5. 当前可玩实现

### 5.1 工程结构

- `prototype/scripts/`：23 个 GDScript，约 6,944 行。
- `prototype/tests/`：19 个断言测试、8 个截图脚本；全部 GDScript 约 5,246 行。
- `tools/`：9 个素材/Resource 构建入口，相关脚本约 2,893 行。
- `prototype/scenes/`：`ferric_slice.tscn` 与 `feel_lab.tscn` 两个薄场景。

两个 `.tscn` 主要只保存 World、Actors、Camera 和 Interface 容器。地形、敌人、门、机关和 UI 由 `ferric_slice.gd`、`feel_lab.gd` 在运行时创建。

这种做法适合固定坐标回归，但也是当前最大交接障碍：关卡设计者无法在编辑器中直接看到并拖拽完整场景，也没有 TileMap/房间数据层。

物理层定义：

- World：1
- Player：2
- PlayerAttack：4
- Damageable：8
- Hazard：16

### 5.2 输入

| 动作 | 键盘 |
| --- | --- |
| 移动 | `A/D` 或方向键 |
| 跳跃/确认 | `Space` 或 `K` |
| 主武器槽 | `J` |
| 副武器槽 | `I` |
| Dash | `Shift` 或 `L` |
| 暂停菜单 | `Esc` 或 `Enter` |
| 快速切换装备 A/B | `Q` |
| 检查点重试 | `R`，仅调试 |
| 帧数据 HUD | `F1`，仅调试 |
| 碰撞显示 | `F2`，仅调试 |

左右同时按住时采用最后按下方向优先；松开较新的方向后恢复仍按住的另一方向。同一 Tick 无法区分先后时沿用当前朝向。

### 5.3 移动与墙面

- 普通空中不能重新启动 Dash；高速空中移动来自地面 Dash 后起跳。
- Dash 冲出平台后保留横向动量并进入离散重力，不会无限悬空。
- 站立、Dash、贴墙碰撞盒分别为 `15×30`、`26×22`、`14×30`，切换时脚底不移动。
- 原始 Zero 帧朝左；逻辑朝右时才水平镜像，碰撞和武器方向独立计算。
- 普通墙跳初段身体仍朝原墙，Dash 墙跳立即翻向离墙方向。
- 普通墙跳可在原作初始窗口内升级为 Dash 墙跳，转身帧只播放 4 Tick。
- 残影保存当时的世界坐标、纹理、动作和朝向；每 3 Tick 采样、最多 3 张、约 10 Tick 消失。
- Dash Jump 越过顶点和开始下落后仍会继续生成历史动作残影。

### 5.4 Saber

- 静止地面起手：锁定水平移动和朝向的三连斩，动作总长分别为 18/24/34 Tick。
- 按住方向起手：独立 16 Tick 移动斩，沿用跑步步态，不进入三连。
- Dash 中起手：Dash 斩。
- 空中普通斩：10 Tick 展开；持续按住攻击进入原作持剑循环。
- 空中持剑：敌人之后进入剑刃也会受伤，同一次持剑对同一目标只命中一次。
- 松开空中持剑：8 Tick 收剑；蓄力达到阈值时改为蓄力空斩。
- 墙面和地面均有普通/蓄力 Saber 姿态与独立刀光。
- 判定由 `rmz_saber_hitbox_library.gd` 提供逐 Tick、多矩形数据，并跟随朝向和贴墙方向镜像。
- 身体动画与独立 Saber 刀光分别加载，不再用代码“棍子”代替已有原作刀光。

### 5.5 Buster 与蓄力

- 按下立即发射普通弹；继续按住并在 40/120 Tick 后松开，发射半/全蓄力弹。
- 最多同时存在 3 发；普通射击冷却 10 Tick。
- 枪口按站立、跑步、Dash、空中和贴墙姿态定位，不从人物中心生成。
- 贴墙 Buster 固定朝离墙侧发射。
- 普通/半蓄力/全蓄力弹速度为 `285/360/420 px/s`，伤害为 `2/6/12`。
- Dash 姿态发射的普通弹当前伤害为 3。
- 三种碰撞尺寸为 `8×8`、`18×16`、`24×20`。
- 半/全蓄力弹有 8 Tick 形成阶段，并使用相应 RMZ3 弹体 Resource。
- 主、副武器槽使用两套不同蓄力动画；交换 Saber/Buster 后效果跟随槽位。

### 5.6 受伤、死亡和检查点

- 玩家最大生命 16 HP。
- 普通受伤锁定 16 Tick，受伤无敌为 90 个有效 Tick。
- 死亡后约 45 Tick 在 `spawn_point` 满血恢复。
- 检查点只更新玩家出生位置；普通敌人、门和机关没有统一的房间状态快照。
- Boss 失败重置由关卡控制器另行实现。

### 5.7 Feel Lab

四个连续 `240×160` 房间，总宽 960 px：

1. 基础跑跳、短跳、Dash、离台下落、抬高平台和地刺。
2. 两堵不同高度高墙，用于墙滑、普通墙跳和 Dash 墙跳。
3. 第二组地刺、两只巡逻敌人、浮空平台、23 px 净高 Dash 通道和训练假人。
4. 进入后生成并封门的 Scrap Behemoth Boss 房，胜利后开门。

地刺使用逐齿三角 `CollisionPolygon2D`，伤害区域贴合视觉尖齿，不是整块矩形。

### 5.8 Ferric 三房间切片

三个连续 `240×160` 房间，总宽 720 px：

- **MAGNET YARD**：极性开关、横向锚点、地刺/废料坑和第一扇门。
- **SCRAP ASCENT**：检查点、竖向锚点、高墙、平台、两名巡逻敌人和上层开关。
- **BEHEMOTH BAY**：进入后关门并生成 Scrap Behemoth；死亡回主检查点并重置 Boss；胜利打开出口。

当前小头目 Scrap Behemoth 具有 32 HP、4 个装甲标记和 `stalk -> windup -> charge -> recover -> debris_volley` 状态循环。它有冲撞、接触伤害和三发抛物废料弹。

这不是设计文档中的 Ferric Gharial 正式 Boss，也没有任务简报、正式结算、Boss 后 Polarity Drive 教学房或下一关流程。

### 5.9 HUD、菜单与调试

- 玩家左侧纵向血条、Boss 右侧纵向血条、Rank 和主/副武器图块使用 RMZ3 HUD atlas。
- Boss 未激活时隐藏右侧血条；素材缺失时回退到代码简化血条。
- `F1` 显示位置、速度和状态数据。
- `F2` 显示实际碰撞：绿玩家、青 Saber、蓝 Buster、橙可受伤目标、红危险、灰地形。
- F2 会读取当前 Tick 的 Saber 多矩形，暂停和 Hitstop 时仍可查看。

设置菜单有五页：

1. `EQUIP`：A/B 装备组和主副武器槽；当前仅 Saber/Buster 可用。
2. `EX SKILL`：保留 4×3 原作布局，当前无可取得技能。
3. `CONTROL`：10 项键盘重绑、冲突交换和恢复默认。
4. `CYBER-ELF`：保留 Nurse/Animal/Hacker 与 Satellite 布局，当前无可装备 Elf。
5. `AUDIO`：Master/Music/SFX 音量与静音，5% 步进。

设置保存到 `user://settings.cfg`。当前手柄映射固定，不能在菜单内重绑；关卡尚无 BGM，菜单音是代码生成提示音。

## 6. RMZ3 研究与素材现状

### 6.1 结论

没有“整部 ROM 完全解包”。已经完成的是日版 RMZ3 中可操作 Zero 动态动作的专项提取，以及菜单和 HUD 的专项提取。

未提取为通用资源的主要类别：

- 关卡 8×8 tile、16×16 metatile、tilemap 和房间布局。
- 地形碰撞、梯子、地刺、机关和特殊属性。
- 背景、视差层、动画图块和调色板循环。
- 普通敌人、Boss、关卡实体配置和 AI。
- 全部特效、字体、文本、音效和 BGM。
- 全菜单、全 HUD 和剧情演出资源。

当前 Feel Lab 和 Ferric 使用 CC0 `sci_fi_tiles` 点缀与代码绘制背景，不是 RMZ3 原关卡素材。

### 6.2 ROM 直出研究档案

目录：`assets_local/rmz3_rom_extract/`

- 63 组可操作 Zero motion，编号 `0..62`。
- 699 张 `96×96` 透明 OAM 合成帧。
- 350 张 4bpp 解码 sheet PNG。
- 126 份 metasprite/sequence JSON，共 137 条 sequence。
- 27 份 GPL 调色板，覆盖 9 色型的 standard/shadow/shadow_dash。
- 共 1,205 个文件，约 6.4 MiB。
- manifest 对 63/63 metasprite 和 63/63 sequence 验证通过，failures 为空。

motion `63` 是 Omega Zero Boss，刻意不混入玩家 Zero 输出。

源 ROM 要求：

- 标题/代码：`ROCKMANZERO3` / `BZ3J`
- 版本：日版 Rev.00
- 大小：8 MiB
- SHA-1：`ff7a801776dc76e6d8c7ef73a6660ae732934a3f`
- SHA-256：`d4385d42557b111426f44c78d2272cd578d59d472d7e1a108ba6fee6bab3162b`
- ROM 本体没有复制到输出或项目内。

合成帧必须保留身体 pivot `(50,72)` 和有符号 OAM 偏移，不能按每张图片的可见底边重新对齐。

该目录位于 Godot 项目根 `prototype/` 外，不能直接用 `res://` 引用。它是只读研究档案，不是当前运行资源目录。

### 6.3 Godot Zero 运行资源

目录：`prototype/assets_local/zero_mmz3/`

- `frames/`：507 张运行 PNG，即 41 张 TSR 移动帧和 466 张 OAM 运行镜像。
- `oam_reference/frames/`：35 组、514 张参考 PNG。
- 参考分类：移动 72、Buster 身体 76、Saber 身体 95、Saber 刀光 81、Buster 弹体 22、蓄力特效 168。
- Saber：11 个逐 Tick `.tres` Resource。
- Buster/蓄力：9 个逐 Tick `.tres` Resource。
- 总体：1,021 PNG、20 `.tres` 和 3 JSON；加 Godot `.import` 后共 2,065 文件。

`private_zero_sprite_set.gd` 加载身体与 Saber Resource；`rmz_combat_asset_library.gd` 加载 Buster/蓄力 Resource。私人素材缺失时角色和 HUD 会回退代码调试图，不会因缺图无法启动。

### 6.4 菜单与 HUD 专项包

`prototype/assets_local/rmz3_menu/`：

- 136 张 PNG、136 个导入文件、README 和 manifest，共 274 文件。
- 8 张背景输出、4 个武器图标、6 个光标帧、118 张 metasprite 帧。
- 覆盖主菜单、EX Skill、键位、Cyber-elf 及部分 chip/weapon/cursor 图。
- Audio 页复用键位设置背景。
- 不是 RMZ3 全菜单或全 UI 解包。

`prototype/assets_local/rmz3_hud/`：

- `hp_gauge.png` 和 Godot 导入文件。
- atlas 尺寸 `16×760`。
- 用于玩家/Boss 血条、Rank 和武器图块，不是完整 HUD 解包。

关键资产校验值：

| 文件 | SHA-256 |
| --- | --- |
| `assets_local/rmz3_rom_extract/manifest.json` | `4bc1d8c139de91ec7da9cb9d7b5c5ef2e5a647cc4a4b39c1ffbf304f65d3b4d1` |
| `zero_mmz3/oam_reference/manifest.json` | `1330d4d074b2080605f7d548331a56b982b3634401d47e54533b8733ddd89ef9` |
| `zero_mmz3/resources/saber_effects/catalog.json` | `3a55c8d5999cafb53b049ada61029a2941448d9e444c554a235b264ef786e739` |
| `zero_mmz3/resources/combat_effects/catalog.json` | `6650721a692df401c2f83494d59142224827c4632dbf0afcf0a13fcd2fb1f3ed` |
| `rmz3_menu/manifest.json` | `dd8bfeb867f1c1a1f418e2df1de0337a209b8092a0f6c0a30f4da41649211f31` |
| `rmz3_hud/hp_gauge.png` | `60aac061ace6cb74d19b3c6df341169102822ca46d02a88af9e62e8c97cb920f` |

### 6.5 可发布占位素材

`prototype/assets/cc0/` 记录了四组 CC0 素材：Mega Bot、Hero Swordsman、Sci-fi Platformer Tileset 和 Sword Slash。当前关卡主要使用 Sci-fi Tileset；代码仍保留私人 RMZ3 素材缺失时的程序化回退。

私人 `assets_local/` 不随普通源码版本控制。若将来公开发行，原作提取资产需要与可发布构建分离，并准备原创或明确授权的替代资产。

## 7. 素材工具与重建入口

| 工具 | 用途 |
| --- | --- |
| `tools/extract_rmz3_zero_assets.sh/.mjs` | 从匹配 ROM 直出 63 组玩家 Zero motion 并生成校验清单 |
| `tools/extract_private_zero_frames.sh` | 切分 TSR 移动帧、调用 OAM 合成器、导入并生成战斗 Resource |
| `tools/render_rmz3_zero_reference.gd` | 重建 35 组/514 张参考帧和 466 张运行镜像 |
| `tools/render_rmz3_weapon_frames.gd` | 旧兼容入口，重建 21 组 Buster/Saber 帧 |
| `tools/build_rmz3_saber_resources.gd` | 从 manifest 生成 11 个 Saber Resource |
| `tools/build_rmz3_combat_resources.gd` | 生成 9 个 Buster/蓄力 Resource |
| `tools/extract_rmz3_menu_assets.mjs` | 专项提取 136 张菜单素材 |
| `tools/extract_rmz3_hud_assets.sh` | 校验并转换 `16×760` HUD atlas |

Zero ROM 研究档案重建示例：

```bash
tools/extract_rmz3_zero_assets.sh \
  '/mnt/d/VisualBoyAdvance1.8CN/1457 - 洛克人ZERO3 Rockman Zero 3(JP)(Capcom)(64Mb).gba' \
  /tmp/rmz3-src \
  assets_local/rmz3_rom_extract
```

注意：`/tmp/rmz3-src` 是临时目录，不应被视为长期备份。接手前应把固定提交 `2a28700e0a74edd9578737c3b3435ced9d074045` 的 RMZ3 来源树放到持久位置，并记录其来源与版本。

## 8. 运行和编辑

### 8.1 Windows

运行主切片：

```text
D:\rockman_zero5_fangame\prototype\run_prototype_windows.bat
```

打开 Godot 编辑器：

```bat
D:\rockman_zero5_fangame\prototype\run_prototype_windows.bat --editor
```

运行 Feel Lab：

```text
D:\rockman_zero5_fangame\prototype\run_feel_lab_windows.bat
```

Windows 启动器会先运行附带的 Godot Console `--headless --import`，导入成功后再启动主程序。当前 WSL 与 D 盘副本的核心 README、`project.godot`、启动器和素材文件已经校验一致；项目内没有自动 WSL→D 盘同步脚本，后续同步仍需显式执行。

### 8.2 Linux/WSL

从项目根运行：

```bash
tools/godot-4.7/Godot_v4.7-stable_linux.x86_64 --path prototype
```

从 `prototype/` 运行：

```bash
./run_prototype.sh
./run_prototype.sh res://scenes/feel_lab.tscn
../tools/godot-4.7/Godot_v4.7-stable_linux.x86_64 --editor --path .
```

## 9. 2026-07-16 验证结果

本次报告生成前实际重新执行：

- Godot 4.7 headless 编辑器导入/加载：退出码 `0`。
- 19 个 `*_test.gd`：`19 PASS / 0 FAIL`。
- `prototype/tests/audit_assets.sh`：`ASSET_AUDIT: PASS`。
- CC0 `sci_fi_tiles/sheet.png` 与 `sword_slash/slash.png` 哈希均通过。
- ROM manifest：63/63 metasprite、63/63 sequence，failures 为空。

完整通过的断言测试：

```text
collision_debug_overlay_test.gd
combat_charge_test.gd
feel_lab_layout_test.gd
feel_smoke_test.gd
ferric_slice_test.gd
ferric_traversal_test.gd
game_settings_test.gd
gameplay_components_test.gd
polarity_components_test.gd
rmz3_hud_test.gd
rmz3_menu_contract_test.gd
rmz_saber_hitbox_integration_test.gd
rmz_saber_hitbox_library_test.gd
rmz_sprite_motion_test.gd
saber_effect_resource_test.gd
saber_walk_test.gd
scrap_behemoth_test.gd
settings_menu_test.gd
wall_motion_test.gd
```

测试覆盖移动、朝向、最后方向优先、Dash 离台、Dash Jump 残影、墙跳、Saber/Buster、蓄力、枪口、逐 Tick 判定、设置持久化、菜单契约、HUD、F2、Feel Lab 布局、Ferric 组件/流程/真实穿越和 Boss。

另有 8 个截图脚本和 42 张现有 PNG 截图，用于 Feel Lab、Ferric、设置菜单、墙面动作、武器动作、Saber 刀光和蓄力视觉检查。截图主要生成于 2026-07-15，不能替代 2026-07-16 的逻辑测试。

headless 编辑器在当前受限执行环境中曾打印本地 TCP 监听创建失败，但导入退出码为 `0`；19 个顺序执行的测试日志没有 `ERROR`、`SCRIPT ERROR` 或 `WARNING`。该监听信息属于当前沙箱环境提示，不作为玩法缺陷处理。

## 10. 完成度矩阵

| 模块 | 状态 | 说明 |
| --- | --- | --- |
| 主 GDD | 已有完整初稿 | 世界、剧情、八关、要塞、结局、OOC、路线均已写明，仍需桌面朗读和制作验证 |
| 基础移动 | 可玩且有回归 | 跑跳、Dash、墙面和方向逻辑已稳定到原型基线 |
| Saber | 可玩子集 | 常用姿态、刀光和原作判定已接入；未完成全部原作技能/取消规则 |
| Buster | 可玩子集 | 三档弹体、枪口和蓄力已接入 |
| Rod/Shield | 未实现玩法 | ROM 研究帧存在，但没有完整运行状态机 |
| Feel Lab | 可用 | 四屏验收房和 Boss 房均有测试 |
| Ferric 切片 | 早期可玩 | 三房流程已通；离 8-10 房正式切片仍有明显差距 |
| 普通敌人 | 占位 | 两类测试对象，代码绘制，AI 简化 |
| Boss | 占位小头目 | Scrap Behemoth 可战；正式 Ferric Gharial 未实现 |
| 菜单/设置 | 部分完成 | 五页版式、装备、键盘和音量可用；大量成长内容锁定 |
| HUD | 部分完成 | 原版纵条与武器图可用；Rank/装甲/进度仍有占位数据 |
| 流程存档 | 未实现 | 只有 `settings.cfg`，无关卡进度/收集/剧情存档 |
| 音频 | 基本未开始 | 无 BGM；只有代码菜单提示音 |
| 原作 Zero 素材 | 专项完成 | 玩家 motion 0..62 研究档案完整，运行时精选集已接入 |
| 原作关卡素材 | 未开始通用管线 | 无 TileSet/TileMap/碰撞/房间转换器 |
| Windows 运行 | 可用 | D 盘副本、Godot 4.7 和 BAT 启动器可用 |
| 真实 GBA 版 | 未立项 | Godot 工程不能直接导出 GBA，需要 Butano/C++ 独立重写 |

## 11. 已知问题与技术债

### 11.1 需要优先修复的行为不一致

1. **Scrap Behemoth 装甲不阻挡普通伤害**  
   当前代码在 4 片装甲仍存在时也会扣 HP，测试同样把这一行为固定下来。它与说明“先用四次极性拆甲，再用武器击破”不一致。必须决定设计意图并同步代码、测试和提示。
2. **Boss 极性拆甲冷却缺少反馈**  
   Boss 拆甲冷却为 45 Tick，场景开关冷却为 12 Tick。过早再次翻转极性可能不拆甲，画面没有明确说明原因。
3. **Saber Hitstop 参数没有逐招生效**  
   `FeelTuning` 的攻击表包含不同 hitstop，但关卡控制器目前对 Saber 命中统一使用 4 Tick；蓄力斩配置的 5 Tick 没有实际消费。
4. **检查点不是完整房间快照**  
   普通检查点只保存出生位置；敌人、门和机关需要统一的重置契约。

### 11.2 结构性问题

- 关卡和菜单大量由代码绘制/创建，编辑器内缺少可视化 TileMap 和房间实体工作流。
- 没有 Canonical Level JSON、Tiled/LDtk 导入器或 Godot TileSet 生产管线。
- 稳定手感参数仍在 `feel_tuning.gd` 常量中，尚未迁移为版本化 Resource。
- 没有一键全量测试脚本或 CI；本次 19 项测试由报告生成过程顺序执行。
- 没有源代码 Git 仓库，无法提供提交、分支、变更历史或可靠回滚点。

### 11.3 原作复刻边界

- 普通空中 Dash 被按当前需求禁止；RMZ3 严格模式中的短窗口 Air Dash 没有实现。
- 残影的历史姿态方案正确，但 3 Tick cadence 和 10 Tick 寿命仍是视觉近似。
- `CharacterBody2D` 解算与 GBA metatile pushout 不同；斜角、单向平台和移动平台需专项测试。
- 门、梯子、拘束、完整 damaged/death 状态没有按 RMZ3 主状态机完全复刻。
- 三连缓存、动作所有权和输入采样是 Godot 原型实现，不是逐汇编完整复刻。
- 训练假人没有 Boss `comboLv` 穿透无敌规则。
- Damage、Hitstop、无敌和 Buster 冷却仍需在多目标、Boss、可破坏物和完整关卡中继续认证。

### 11.4 菜单与内容缺口

- Rod、Shield、Chip、Sub Tank、EX Skill、Cyber-elf 均为锁定或展示占位。
- 菜单内不能选择当前 A/B Set，只能在菜单外按 `Q` 切换。
- CONTROL 只支持键盘重绑；手柄保持固定映射。
- “恢复默认”当前会重置全局设置，包括装备和音量，不只是按键。
- 菜单时间和货币显示仍是硬编码占位。
- Rank 当前为固定图块，没有接入真实评价系统。

### 11.5 文档漂移

`RMZ3_ZERO_RUNTIME.md` 的原作证据章节仍有价值，但少量“当前原型”描述早于后续战斗修改：

- 仍出现 Saber `42/84` 蓄力阈值；当前代码是 `40/120`。
- 仍出现 Buster `228 px/s`；当前实现是 `285/360/420 px/s`。
- 仍称 Saber 碰撞是代码矩形近似；当前已经接入 RMZ3 逐 Tick、多矩形表。

涉及当前实现时，优先级应为：实际代码和测试 > `prototype/FEEL_REFERENCE.md` > `prototype/README.md` > `RMZ3_ZERO_RUNTIME.md` 的差异表。涉及原作证据时仍使用 Runtime 文档，并保留 `NAKED/NON_MATCH` 的不确定性标记。

菜单专项资产在自身 README/manifest 中有来源记录，但主 `ASSET_INVENTORY.md` 尚未单独列出该包，这是素材审计文档缺口。

## 12. 接手所需知识

建议按以下顺序学习：

1. **Godot 4.7 编辑器基础**：场景树、节点、信号、Resource、InputMap、碰撞层、远程场景树。
2. **GDScript**：类、类型、信号、`_physics_process`、`_input`、资源加载和测试脚本。
3. **2D 角色控制**：`CharacterBody2D`、`move_and_slide`、地面/墙面探测和固定 Tick 状态机。
4. **像素动画**：Sprite/OAM pivot、左右镜像、逐 Tick 轨道、最近邻和整数坐标。
5. **战斗判定**：hurtbox、hitbox、碰撞层、攻击去重、Hitstop、受伤无敌和取消窗口。
6. **TileSet/TileMapLayer**：atlas、16×16 metatile、碰撞多边形、前景/背景层和房间边界。
7. **自动化回归**：修改移动或武器后先运行相关测试，再运行 19 项全量测试和截图检查。
8. **版本控制**：为源码建立 Git；对大型原创二进制资产评估 Git LFS；私人提取资产继续单独备份。

不要通过拉长动画来修正物理手感，也不要把碰撞常量散落到场景和动画中。显示、逻辑和判定应保持分离。

## 13. 关卡设计工作流

### 13.1 当前可行方式

现有场景是代码生成，不适合长期生产。短期修改 Feel Lab 可编辑 `feel_lab.gd` 中的固定坐标；修改 Ferric 可编辑 `ferric_slice.gd`。每次修改后必须运行相应布局、穿越和战斗测试。

### 13.2 应建立的正式方式

1. 建立 `prototype/assets_local/rmz3_stage/<stage>/` 或原创关卡资产目录。
2. 把 8×8 tile 组合成 16×16 gameplay metatile。
3. 为 Godot 生成 atlas PNG、`TileSet .tres`、碰撞和 TileMapLayer。
4. 用独立层保存地形、前景遮挡、背景、危险、机关和实体出生点。
5. 把房间边界、相机目标、门、检查点和重置组写成数据，而不是继续硬编码坐标。
6. 新增房间不应要求修改玩家核心控制器。

### 13.3 单屏设计原则

- 先确定这一屏唯一教学或考试目标，不同时引入多个新机制。
- 用安全示范、受控练习、组合压力、短恢复构成四拍节奏。
- 跳跃落点和地刺必须在镜头内可读，避免镜头外即死。
- 高墙应提供明确墙跳节奏；窄通道要按 `15×30` 站立和 `26×22` Dash 碰撞盒实测。
- 敌人用于改变移动决策，不能只是平均撒在平台上。
- 检查点放在玩家已经证明掌握一组机制之后、Boss 门之前。
- 每个机关都必须有失败后的恢复方式，不能产生不可逆软锁。
- 灰盒完成后先做无美术盲测，再投入正式像素资源。

## 14. 推荐后续路线

### P0：先保护现有成果

1. 在项目根建立正式 Git 仓库并做第一个基线提交。
2. 分别备份源码、`prototype/assets_local/`、根 `assets_local/`、Godot 工具和 ROM/来源树重建配方。
3. 添加一键顺序运行 19 项测试的脚本，并保存测试摘要。
4. 修正 Runtime 文档中的过期当前实现数据。

### P1：解决当前切片阻塞项

1. 决定并修复 Scrap Behemoth 装甲规则。
2. 统一 Hitstop 来源，让逐招配置实际生效。
3. 定义检查点/房间重置接口。
4. 把房间地形和实体从 GDScript 拆到 TileMap/Resource 或 Canonical Level JSON。
5. 增加斜角、单向平台、移动平台和门转场回归。

### P2：完成 Ferric 正式纵向切片

1. 从三房扩展到 8-10 房。
2. 增加 3 种正式普通敌人、一个小头目和 Ferric Gharial 正式 Boss。
3. 补任务简报、任务结算、Boss 后技能获得与 Polarity Drive 教学房。
4. 接入一首关卡曲、一首 Boss 曲和代表性音效。
5. 加入流程存档、Boss 门前重试锚点和基础收集记录。
6. 进行熟悉 Zero 系列玩家的盲测，收敛相机、判定、敌人密度和 Boss 可读性。

### P3：决定项目规模

完成 Ferric 后进行 Go/No-Go：

- 手感是否值得支撑八个主关。
- 10 分钟正式内容的真实制作成本。
- Boss 动画和原创关卡素材能否稳定产出。
- 团队是否能承担至少 24-36 个月兼职制作周期。

条件不足时，将项目收束为一关高质量 Demo；条件成立后再按两关一批生产八个主关。

### P4：关卡素材研究

如果私人测试需要 RMZ3 原关卡素材，应先选择一个具体关卡建立单关提取器：graphics + palette + bgmap + metatile + collision + entity，然后输出 Godot TileSet/TileMapLayer。不要尝试用 Zero 的 `96×96` 身体帧或原始 sheet 代替地形 atlas。

## 15. 备份与 Windows 交接

当前两份项目：

```text
WSL:     /root/workspace/rockman_zero5_fangame
Windows: D:\rockman_zero5_fangame
```

报告生成前，两个副本的核心文档、Godot 配置、Windows 启动器和素材目录已校验一致。

必须单独保存的内容：

- `prototype/assets_local/`：Godot 正在使用的 Zero、菜单和 HUD 私人资源。
- `assets_local/`：ROM 直提取研究档案和私人来源缓存。
- `tools/godot-4.7/` 与 `tools/godot-4.7-windows/`：本地引擎二进制。
- D 盘日版 RMZ3 ROM：重建时只读使用，项目输出内没有副本。
- 固定版本 RMZ3 来源树：当前 `/tmp/rmz3-src` 不持久，应迁移到长期目录。
- `user://settings.cfg`：用户设置位于 Godot 用户数据目录，不随项目文件夹复制。

`.gitignore` 当前排除：

```text
.godot/
prototype/.godot/
prototype/screenshots/*.png
prototype/captures/
build/
assets_local/
tools/godot-4.7/
tools/godot-4.7-windows/
```

因此普通 Git 提交不会保存私人素材、引擎、导入缓存、顶层截图 PNG 或构建产物。当前规则只明确覆盖 `prototype/screenshots/` 直属的 PNG；子目录截图和旁边的 `.import` 文件不一定被覆盖，建立 Git 后应先用 `git check-ignore` 审计。源码版本控制和私人研究资产备份必须作为两条独立流程管理。

当前 `/root/workspace/.git` 只是空目录，项目内也没有 `.git`，所以本报告无法给出分支、提交号、未提交变更或历史回滚点。

## 16. 当前结论

项目已经越过“只有策划案”的阶段：Zero 基础手感、主要 Saber/Buster 动作、原作风格菜单/HUD、四屏测试房和三房间玩法切片均可运行，并有 19 项自动回归保护。RMZ3 玩家 Zero 素材研究也已形成可校验、可重建的归档。

但它仍处在原型阶段。决定后续效率的关键不是继续增加更多硬编码房间或继续扩大 ROM 图片收集，而是先建立版本控制、可视化关卡数据管线、统一房间重置契约和正式 Ferric 内容生产流程。完成这些基础后，项目才适合由其他人接手关卡设计并逐步扩展成完整游戏。
