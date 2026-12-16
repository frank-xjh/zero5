# RMZ3 Zero 运行逻辑参考

> 用途：为本项目的 Zero 手感原型提供可实现、可回归的运行规格。本文描述《Rockman Zero 3》日版的社区逆向工程证据，并把当前 Godot 原型的取舍单独列出。它不是 Capcom 官方源码说明，也不包含 ROM、图块或音频内容。

## 1. 版本、来源与证据标记

- **ROM 对象**：《Rockman Zero 3》日版，SHA1 `ff7a801776dc76e6d8c7ef73a6660ae732934a3f`。来源声明见逆向工程仓库 `README.md:1-7`。
- **源码对象**：[mmzret/rmz3](https://github.com/mmzret/rmz3/tree/2a28700e0a74edd9578737c3b3435ced9d074045)，本项目固定到提交 `2a28700e0a74edd9578737c3b3435ced9d074045`，见 `prototype/FEEL_REFERENCE.md:5-10`。本次只读分析的是 `/tmp/rmz3-src` 快照；该目录没有 `.git` 元数据，因此提交号来自项目固定链接，不能由快照本身再次证明。
- **性质**：该仓库是社区反编译/逆向工程，不是 Capcom 发布的源码。能匹配 ROM 的汇编路径与便于阅读的现代 C 路径并不总是同一件事。
- **不复制 ROM**：本文只记录符号、控制流、常量、状态和少量必要字段名；不复制 ROM、原始精灵帧、图块、音频或大段汇编。

本文使用三个标签：

- **[原作证据]**：能在固定版本的 RMZ3 源码、常量或 motion sequence 中直接定位。
- **[本原型取舍]**：Godot 手感测试为了当前范围主动采用的实现，不宣称与原作完全相同。
- **[边界]**：源码仍为 ARM 汇编，或仅有非字节匹配的语义 C；未知字段和精确时序不作猜测。

下文的 `src/...`、`include/...`、`sprites/...` 均相对于 `/tmp/rmz3-src`；`prototype/...` 相对于本项目目录。同一段或同一表格中，首次给出完整路径后使用的 `:123-145` 表示沿用前一个完整文件路径，而不是一个无来源的行号。

## 2. 运行时数据模型

### 2.1 四层 mode

`Entity.mode[4]` 位于实体头的 `0x0C`，通用实体还保存 `coord`、速度 `d` 和 `motion`（`include/entity/entity.h:14-45`）。Zero 使用方式如下：

| 字段 | Zero 中的作用 | 证据 |
| --- | --- | --- |
| `mode[0]` | 实体生命周期例程，如 Init/Update/Die/Disappear/Exit | `src/player/zero/zero.c:470-476` |
| `mode[1]` | 主行动状态：地面、空中、墙面等 | `include/zero.h:12-26` |
| `mode[2]` | 当前主状态内的大阶段 | `src/player/zero/zero.c:414-447`，各状态分发表见 `src/player/zero/update.c` |
| `mode[3]` | 更细的进入/活动/收尾步骤；含义随 `mode[2]` 改变 | 例如地面 `src/player/zero/update.c:123-320`、空中 `:419-425,821-831` |

攻击不是另开一个 `mode[1]`。`Zero_b4.attackState` 是独立的 4 字节状态（`include/entity/player.h:72-78`），可与地面、空中、墙面、梯子移动并行调度。

### 2.2 坐标与朝向

- 坐标和速度是有符号 **24.8 fixed-point**（`include/gba/types.h:33`）；`PIXEL(n)` 等于 `n << 8`（`include/global.h:51-67`）。例如 `0x380` 是 `3.5 px/tick`，不是每秒值。
- 原作以 `X_FLIP`/sprite flip 表示方向。向左会清除 flip，向右会设置 flip（`src/player/zero/update.c:246-272,276-301`）。
- 本项目提取的 Zero 原始身体帧默认朝左，所以逻辑 `facing=-1` 直接画、逻辑 `facing=+1` 才镜像；玩法坐标和武器方向不反转（`prototype/scripts/player.gd:196-227,719-721`；`prototype/FEEL_REFERENCE.md:47-49`）。这就是当前“左走朝左、右走朝右”的正确约定。

### 2.3 姿态与碰撞盒

原作姿态索引为 idle、dash、wall、shadow dash、2D door、3D door（`include/zero.h:28-37`）。范围表为：

| 姿态 | 范围宽高 | 原作证据 |
| --- | ---: | --- |
| idle | `15 x 30 px` | `src/player/zero/util.c:566-568` |
| dash / shadow | `26 x 22 px` | `src/player/zero/util.c:568-570` |
| wall | `14 x 30 px` | `src/player/zero/util.c:569` |
| door 2D | `15 x 30 px` | `src/player/zero/util.c:571` |
| door 3D | `26 x 30 px` | `src/player/zero/util.c:572` |

`Zero_Update` 每 Tick 先把 posture 暂时重置为 idle，移动/攻击逻辑再选择实际姿态；若姿态改变，最后更换受击 DDP 和调色板（`src/player/zero/zero.c:192-201,298-305`）。因此移植时不应让动画节点自行决定物理碰撞盒。

## 3. 一次有效 Tick 的完整调用顺序

### 3.1 系统、实体、碰撞

**[原作证据]** 一次正常游戏 Tick 的关键顺序是：

1. 系统在 VBlank 区域调用 `PollKeyInput()`（`src/system.c:100-125`）。底层从 active-low `REG_KEYINPUT` 读取并求反，再以 `(old ^ now) & now` 得到边沿按下（`src/input.c:24-54`）；源码没有在该调用点附 ROM 地址，所以本文不补猜地址。
2. 脚本层把 joypad/强制输入/禁用输入整理到 `gStageRun.input`（`src/script.c:219-233`）。`StageRun_Update()` 在实体更新前运行（`src/game/main.c:500-516`）。
3. 固体、Boss、敌人先更新，然后 `UpdateEntities(gZeroHeaderPtr)` 更新 Zero（`src/game/main.c:517-520`）。实体链表逐个调用自身 `onUpdate`（`src/entity.c:29-35`）。
4. Zero 之后依次更新 projectile、weapon、pickup（`src/game/main.c:521-524`）。所以 Zero 本 Tick 创建的武器实体通常会在同一顶层 Tick 的武器阶段获得一次 Update。
5. VFX 更新后，清空并重新注册所有 hitbox（`src/game/main.c:525-537`）。
6. `CheckCollision()` 在所有上述 Update 之后执行，随后才运行伤害闪烁和绘制（`src/game/main.c:539-560`）。Zero 的受击回调因而可能在 Tick 尾把状态切成 `ZERO_DAMAGED`，该状态的移动处理从下一 Tick 开始。

这条顺序对“攻击出现在哪一帧”“受击后是否还能完成本 Tick 位移”和“新生成投射物是否立即更新”都很重要。Godot 版应显式控制顺序，不能依赖节点树的偶然排列。

### 3.2 `Zero_Update` 内部顺序

首次生成 Zero 时，`Zero_Init`（ROM 注释 **`0x08028FD8`**）初始化 motion、Body、key map 和状态，切换实体 routine 后在同一生成 Tick 直接调用 `Zero_Update`（`src/player/zero/zero.c:29-121`）。该函数也是 `NON_MATCH`，精确初始化路径仍以 ROM 匹配汇编为准。

入口符号 `Zero_Update` 的 ROM 注释地址为 **`0x080292C0`**。其可读 `MODERN` 路径是 `NON_MATCH`，ROM 匹配构建仍包含 `asm/wip/Zero_Update.inc`（`src/player/zero/zero.c:123-124,349-351`）。可操作的语义顺序如下：

1. 保存 Tick 起点 `x/y`；隐藏时重置卫星 Elf 位置（`:126-130`）。
2. 若正在播放“副坦克填满”延迟，只减计数并直接返回（`:131-135`）。
3. 处理海中循环音效（`:137-144`）。
4. 保存上一主状态/阶段，调用 `HandlePlayerInput` 生成抽象输入（`:146-148`）。
5. 处理地板反冲、地形 hazard 和即死；可立即把 HP 清零并切到 damaged（`:149-177`）。
6. 清除不该跨状态保留的吹飞速度；处理特殊流沙计数（`:180-190`）。
7. 保存上 Tick 坐标、motion、motion command/duration、posture；把本 Tick posture 先设为 idle，并重置 `isGround`/`animDisabled` 的瞬时值（`:192-201`）。
8. 检查越界/虚空死亡；特定鸟 Elf 可转入 float，否则转 damaged/death（`:203-220`）。
9. 调用 `sHandlePlayerInputs[mode[1]]`，只负责“输入引发的状态转换”（`:232`；表 `:414-427`）。
10. 维护向下穿越单向平台的 `softPlatform` 与原平台 Y（`:234-244`）。
11. HP 为 0 且尚未 damaged 时，强制进入 damaged 初始化（`:246-252`）。
12. 调用 `sZeroUpdates[mode[1]]`，执行本状态的坐标、速度、碰撞和基础 motion（`:254`；表 `:434-447`）。
13. 重置本 Tick 攻击 restriction、charge 临时标志、Rod 临时 ID；对跨状态 charge saber 做有限保留（`:255-277`）。
14. 处理 shadow dash 姿态保留（`:279-281`）。
15. 仅当 `mode[1] < 4`，即 ground/air/wall/ladder，调用姿态攻击调度；其他状态取消攻击（`:283-296`；表 `:459-464`）。注意：**移动先于攻击**。
16. posture 改变时更换身体碰撞与颜色（`:298-305`）。
17. 做边界 pushout、超过 16 px 的异常位移防护、入水 ripple 等（`:307-343`）。
18. 未禁用时推进一次 sprite animation，记录 Elf 标志与 `deltaX`（`:345-348`）。

**移植不变量**：输入转换、移动、攻击、碰撞注册、命中解算、动画推进必须有稳定顺序；暂停/hitstop 时这些计数器必须按设计整体冻结，而不是只冻结画面。

## 4. 输入管线

### 4.1 物理键与历史

GBA 物理键位为 A `0x001`、B `0x002`、Select `0x004`、Start `0x008`、Right `0x010`、Left `0x020`、Up `0x040`、Down `0x080`、R `0x100`、L `0x200`（`include/gba/io_reg.h:689-699`）。每 Tick：

- 64 项历史向后移动，`history[0] = gStageRun.input & 0x0FFF`。
- `pressed = (old ^ now) & now`，`raw = now`。
- 结构还保存抽象 `val`、按键映射、Ultimate command 状态和 command dash timer。

证据：`src/input_log.c:11-30`、`include/entity/player.h:96-112`。

默认 Type A 为 A 跳、L Dash、B 主武器、R 副武器；Type B 交换 Dash/Sub；Custom 直接读取保存映射（`src/player/zero/input/util.c:16-39`）。

### 4.2 抽象输入位

| bit | 掩码 | 含义 |
| ---: | ---: | --- |
| 0/1 | `0x0001/0x0002` | Jump 按下边沿 / 持有 |
| 2/3 | `0x0004/0x0008` | Dash 按下边沿 / 持有 |
| 4-7 | `0x0010..0x0080` | Right/Left/Up/Down 持有 |
| 8-11 | `0x0100..0x0800` | Right/Left/Up/Down 按下边沿 |
| 12/13 | `0x1000/0x2000` | 主武器按下 / 持有 |
| 14/15 | `0x4000/0x8000` | 副武器按下 / 持有 |

定义见 `include/constants/zero.h:17-32`。这里的抽象 bit 15 与 stage/raw 输入中的 `INPUT_DISABLED=0x8000` 属于不同数据域，不能混用（`include/constants/constants.h:24-26,42`；`src/player/zero/zero.c:279,326`）。

### 4.3 输入合成边界

- `HandlePlayerInput` 负责从 raw/mapping 生成 `val`、累积主副武器 charge、选择攻击模式、识别方向双击和 Ultimate 命令，但当前实现是 `NAKED` ARM 汇编（`src/player/zero/input/util.c:56-1228`）。不要凭字段名重写未读懂的指令序列。
- `tryCommandDash` 的语义 C 在最近 10 项历史中查找同方向第二次按下和中间松开；命中后产生 `PRESS_DASH`、将 timer 设为 28，继续按方向时产生 held Dash（`:1230-1292`）。该函数是 `NON_MATCH`，精确 ROM 行为以汇编路径为准。
- `CountRodButton` 统计最近 32 项历史中的按下边沿，并明确 Type A/B/C 对主副武器按钮的选择（`:1301-1331`）。
- 四个 Ultimate command 识别器仍为 `NAKED` 汇编（`:1351`、`:1522`、`:1749`、`:1903` 附近）。本文不猜其方向序列或未知计数。

## 5. 主状态与子状态矩阵

| `mode[1]` | 主状态 | `mode[2]` / `mode[3]` 的可确认含义 | 输入处理 | 更新实现 |
| ---: | --- | --- | --- | --- |
| 0 | Ground | `mode2`: idle 0 / walk 1 / dash 2；idle `mode3` 0/1；walk 0/起步1/跑2；dash 0/活动1 | `src/player/zero/input/input.c:24-189` | `src/player/zero/update.c:42-403` |
| 1 | Air | `mode2`: init 0 / rise 1 / fall 2；rise 的 `mode3` 是 jump kind 0..4，fall 的 `mode3` 是 init0/通常1/特殊攻击落地2 | `src/player/zero/input/input.c:193-270` | `src/player/zero/update.c:12-18,419-932` |
| 2 | Wall | `mode2`: init0 / slide1 | `src/player/zero/input/input.c:275-315` | `src/player/zero/update.c:939-1008` |
| 3 | Ladder | `mode2`: up0 / down1；up `mode3` 0/爬1/登顶2；down 0/入梯1/下降2/落地3 | `src/player/zero/input/input.c:320-353` | `src/player/zero/update.c:1013-1227` |
| 4 | Damaged | `mode2`: 判定0 / stun1 / death2；stun `mode3` init0/地面1/空中2；death `mode3` 0..3 | 空处理器 | `src/player/zero/update.c:1231-1483` |
| 5 | Door 2D | init0 / wait1 | 空处理器 | `src/player/zero/update.c:1488-1544` |
| 6 | Door 3D | init0 / 可疑对齐1 / wait2 | 空处理器 | `src/player/zero/update.c:1548-1624` |
| 7 | Binded | route0 / ground mash1 / air mash2 | 空处理器 | `src/player/zero/update.c:1628-2070` |
| 8 | Float | init0 / rise1 / control2 | 空处理器 | `src/player/zero/update.c:2072-2150` |
| 9 | Talk | init0 / active1 | 空处理器 | `src/player/zero/update.c:2157-2216` |
| 10 | Teleport | dispatch0 / run1 / pose2 / disappear-wait3 / reappear4 | 空处理器 | `src/player/zero/update.c:2227-2372` |
| 11 | Cyber | init0 / enter-hide1 / reappear-flow2 | 空处理器 | `src/player/zero/update.c:2380-2514` |

主状态枚举本身见 `include/zero.h:12-26`；input/update 总分发表见 `src/player/zero/zero.c:414-447`。

## 6. 移动状态详解

### 6.1 Ground：idle、run、dash

**输入优先级**大致是区域门/限制 -> Up 交互（门、对话、传送）-> Jump（含 Down 穿单向平台）-> Dash -> 水平移动 -> 梯子；不同地面子状态略有删减（`src/player/zero/input/input.c:44-110,120-149,154-189`）。相关 ROM 注释地址：idle input `0x08029AC4`、walk input `0x08029C60`、dash input `0x08029D34`。

`zeroNeutral2` 的可复现顺序是：设置地面标志和 `dy=0` -> 执行 idle/walk/dash 子更新 -> `x += dx` -> 横墙 pushout -> 地板 pushout/test -> 无地面时切到 `AIR/fall/init`（`src/player/zero/update.c:42-116`）。

- **Idle**：进入时若刚结束 dash，先播放 dash 收尾；停止 afterimage 链，然后进入活动步骤（`:123-147`）。
- **Walk 起步**：静止进入 run motion 的起步步骤；起步速度来自 `CalcMaxWalkSpeed=0x80=0.5 px/tick`，motion 进入循环后使用 `CalcDx=2 px/tick`（`:213-308`；`src/player/zero/util.c:447-477`）。
- **Dash**：`PRESS_DASH` 时设置 `dashTimer=28`、motion `DM003`、尘土、afterimages 和音效；同 Tick 进入活动函数并先递减计时（`src/player/zero/update.c:323-350`，ROM `0x0802A6A0`）。活动速度为 `0x380=3.5 px/tick`，姿态为 dash，每 3 Tick 出尘；计数从 28 递减到 `0xFF`，一共 29 次活动更新（`:352-403`，ROM `0x0802A74C`）。

#### 冲出台阶为何不能悬空

**[原作证据]** 冲刺 Tick 先完成 `x += 3.5`，随后地板检测失败才切 `AIR/fall/mode3=0`；不会把 Zero 固定在旧 Y（`:91-115`）。下一 Tick 的 fall init 把 `dy=0` 并立即调用 fall step1；step1 先 `y += dy`，最后才加 `0.25` 重力（`:821-855,857-900`）。因此：

1. 离台 Tick：水平 3.5 px，纵速 0。
2. 下一 Tick：以 `dy=0` 移动，末尾变为 0.25。
3. 再下一 Tick：实际下降 0.25 px。

这是两个离散的“零纵移 Tick”，不是无限悬浮。当前回归用例覆盖了离台后的状态和下落（`prototype/tests/feel_smoke_test.gd:109-130`）。

### 6.2 Air：跳跃、下落与 Dash 的准确边界

Air jump kind 为 normal、double、wall、rod recoil、Split Heavens（`src/player/zero/update.c:12-18`）。初始化速度：

| 类型 | 初始纵速 | 水平规则 | 证据 |
| --- | ---: | --- | --- |
| normal | `-5 px/tick` | 至少为普通 `CalcDx`；设置 `dashable=4` | `src/player/zero/update.c:433-441` |
| double | `-4` | 至少普通速度 | `:444-454` |
| wall | `-4.75` | 普通 `2` 或持 Dash 时 `3.5`，并强制离墙 7 Tick | `:457-496`; `src/player/zero/util.c:502-505` |
| rod recoil | `-7` | 使用 recoil X；达到 dash 速度时生成残影；初始化也写 `dashable=4`，但其 rise handler 不读取该字段 | `src/player/zero/update.c:500-511,741-777` |
| Split Heavens | `-4.5`，火属性 `-5.25` | 固定 `1` | `:514-526`; `src/player/zero/util.c:512-530` |

上升时原作通常先处理 X 和墙 pushout，再 `y += dy`，然后加重力，最后检查天花板/地板/过顶并切 fall（normal `src/player/zero/update.c:581-617`）。下落 step1 同样先移动、判定落地，再加重力并封顶（`:857-900`）。短跳由 air input 在上升早期检测“松开 Jump”改变上升状态（`src/player/zero/input/input.c:193-270`）。

#### 重要校正：原作不是“任何空中 Dash 都禁止”

**[原作证据]** 普通跳初始化把 `Zero_b4.dashable` 设为 4（`src/player/zero/update.c:433-441`；字段位置见 `include/entity/player.h:87-91`）。`zeroNormalJumpRise` 每次调用先递减这个值，然后在值有效时检查 `ZERO_INPUT_PRESS_DASH`；命中会播放 Dash 音效、把水平幅值改为 `GetDashSpeed` 并创建 afterimages（`src/player/zero/update.c:559-579`）。初始化函数同 Tick 立即调用 rise（`:529-531`），所以这是**从起跳初始化 Tick 开始的 4 次 rise-handler 检查机会**，不是落地前任意时刻都能使用的一次现代式 Air Dash。

此外还有两条独立路径：

- 墙跳初始化时若 held Dash，直接取 `3.5 px/tick` 并生成残影（`:457-483`）；墙跳 rise 的起始 motion 窗口也可转换为 dash wall jump（`:672-690`）。
- Rod recoil jump 若已有至少 dash 幅值会生成残影，初始化也写 `dashable=4`（`:500-511`）；但 `zeroRecoilJumpRise` 没有读取或递减它（`:741-777`），所以不能仅凭这次写入推导出 Rod 跳的空中按 Dash 转换窗。地面 Dash 起跳形成的高速空中运动来自已有水平幅值，不是重新获得自由 Air Dash。

**[2026-10-24 原型更新]** 当前已恢复普通跳初始化及其后 3 Tick 的早期冲跳转换窗口。窗口外禁止自由空冲，地面冲跳和墙跳保持独立入口。普通地面冲刺已允许方向转向，移除旧原型的额外 6 Tick 冷却。参见 `prototype/tests/foundation_test.gd`。

### 6.3 Wall

Air input 在下落时通过 `CanWallSlide` 进入 wall；wall input 仅在仍贴墙且按住朝墙方向时维持，否则翻转方向并转 air fall，Jump 则成为 wall jump（`src/player/zero/input/input.c:193-315`，wall input ROM `0x08029F74`）。

wall init 设置 `DM005`、清除 afterimage、速度归零、尘土 timer=8，然后同 Tick 进入 slide（`src/player/zero/update.c:939-962`）。slide：

- posture=wall；墙面 spike 可即死。
- 朝墙方向先探入 1 px，再做 X pushout。
- 下落速度取 `getWallFallSpeed`，普通为 `1.5 px/tick`；Frog/Elf 可为 `0.75`，水中再减半，特定组合可为 0。
- 检测地板后回 ground。

证据：`src/player/zero/update.c:964-1008`（ROM `0x0802B608`）与 `src/player/zero/util.c:422-445`。该 slide 函数为 `NON_MATCH` 语义 C。

### 6.4 Ladder

梯子 input 允许 Jump（非按 Up 时脱离）、Up/Down，并只在特定 turn phase 切换方向（`src/player/zero/input/input.c:320-353`，ROM `0x0802A0DC`）。进入梯子会：

- 把 X 对齐到 metatile 的 `...000 + 8 px` 中心；
- 清除 afterimage，`dx=0`；
- 普通上下速度 `2 px/tick`，Maya 为 `2.5`；
- 无垂直输入时用 `GotoMotion` 保持当前 cmd 并把 duration 加回 1，从而冻结攀爬帧；
- 顶部/底部使用独立 top-out/bottom-out motion 后回 ground。

证据：`src/player/zero/update.c:1013-1119,1123-1227`；down active ROM `0x0802BA74`。

### 6.5 固定点物理常量

| 项目 | 原作默认值 | 24.8 值/换算 | 证据 |
| --- | ---: | ---: | --- |
| 起步 | `0.5 px/tick` | `0x080` | `src/player/zero/util.c:467-476` |
| 跑/普通空中幅值 | `2` | `0x200` | `:447-465` |
| Quick 跑 | `2.5` | `0x280` | `:455-458` |
| Dash | `3.5` | `0x380` | `:479-488` |
| 普通跳 | `-5` | `-0x500` | `:491-495` |
| double jump | `-4` | `-0x400` | `:497-500` |
| wall jump | `-4.75` | `-0x4C0` | `:502-505` |
| Rod recoil jump | `-7` | `-0x700` | `:507-510` |
| 重力 | `+0.25`；水中 `+0.125` | `0x40/0x20` | `:408-413` |
| 最大下落 | `7`；水中 `3.5` | `0x700/0x380` | `:415-420` |

**[本原型取舍]** Godot 固定 60 Hz，把每 Tick 位移乘 60 转成 px/s：run 120、dash 210、jump -300、gravity 900、max fall 420（`prototype/scripts/feel_tuning.gd:4-18`）。GBA 刷新率约 59.7275 Hz，项目选择保持 Tick 位移而接受现实时间约 0.46% 的差异（`prototype/FEEL_REFERENCE.md:13-17`）。

## 7. 受伤、死亡、门与特殊状态

### 7.1 碰撞回调到受伤

Zero collision callback 符号位于 ROM 注释 **`0x08029A10`**。白闪伤害通常记录 damage 并切 `ZERO_DAMAGED/mode2=0`；bind flag 切 bound；2D door/cyber 等有例外（`src/player/zero/zero.c:367-395`）。由于 callback 在顶层 `CheckCollision()` 才发生，当前 Tick 的 Zero 移动与武器更新通常已经完成，下一 Tick 才执行 damaged update。

`BODY_STATUS_DEAD`、`BINDED`、`BLOCKED`、`CHAT`、`DOOR`、`TELEPORTAL` 等 bit 定义在 `include/entity/body.h:7-31`；Body 还保存 invincibility timer 和 HP（`:52-67`）。

### 7.2 Stun 与死亡

- damaged 入口先终止 afterimage、Saber/Rod 临时 action 和攻击状态；根据 DEAD/HP 路由 stun 或 death（`src/player/zero/update.c:1235-1269`）。
- stun 再按 `isGround` 路由地面/空中；motion 为 `DM049/DM050`。普通回退 1 px/tick、Light body 2、blown 4 并带 `dy=-0x440`；Absorber/Elf 可消除或降低回退（`:1274-1304,1323-1392`）。初始化为 `NON_MATCH`。
- 地面/空中 knockback 都按“坐标移动 -> pushout/落地 -> 空中再加重力”的规则运行（`:1395-1443`）。
- death 的 `mode3` 为初始化、等待、爆炸、冻结。初始化设置 mission player dead、退出 Body、播放 stun motion；随后隐藏身体、请求图形、生成死亡 firework 并保持 anim disabled（`:1310-1320,1445-1483`）。

**[本原型取舍]** 当前实验室使用 HP 16、hurt 16 Tick、无敌 90 Tick及简化 knockback（`prototype/scripts/feel_tuning.gd:25-33`）。源码的 `ZeroStatus.maxHP` 保存值由初始化逻辑决定，不能据字段值直接推断 UI 格数；本文不把原型 16 HP 说成 RMZ3 内部值。

### 7.3 Doors

- **2D Door**：设置 door2D posture；按进入前 ground/air 选择 run/fall motion，清 afterimage 和攻击、速度归零；等待 `isAreaChange` 清除后回到原地面/空中类别（`src/player/zero/update.c:1491-1544`）。init ROM `0x0802C168`，wait ROM `0x0802C1F4`。
- **3D Door**：清 afterimage/攻击并 `KillAllWeapons`，置 `gIsUsingDoor3D`，正常入口直接进 phase2；phase1 对齐函数被源码注释为“可能未使用”；全局门状态结束后落到地面（`:1552-1624`）。已注释地址 init `0x0802C258`、alignment `0x0802C2A4`；phase2 符号名含 `0802c364`，本文不把符号名当作额外验证过的 ROM 注释。

### 7.4 Binded、Float、Talk、Teleport、Cyber

- Binded 入口按地面/空中路由并清武器/残影（`src/player/zero/update.c:1632-1683`）；地面与空中挣脱主体仍是 `NAKED` ARM 汇编（`:1685`、`:1856`），只能确认调用 `IsButtonMashed`（`:1694`），不猜挣脱阈值。
- Float 有 init/rise/control，控制阶段约 60 Tick、四方向 `1.5 px/tick`，Jump 或超时回 air fall（`:2072-2150`）。
- Talk 会面向对话目标，等待 `gInChat` 结束后回 ground（`:2157-2216`）。
- Teleport 分 run、起始姿势、消失等待、再出现（`:2227-2372`）。Cyber 是独立的进入隐藏/再出现流程（`:2380-2514`）。

## 8. 四武器调度

### 8.1 通用攻击状态机

武器 ID 是 Buster 0、Saber 1、Rod 2、Shield 3、None `0xFF`（`include/constants/weapon.h:4-9`）。装备、element、EX skill、charge 等在 `ZeroStatus`，运行时的 charge frame、bullet count、saber action、rod ID 和 restriction 在 `Zero`（`include/entity/player.h:39-60,191-218`）。

`attackState8` 可按以下层次理解：

| byte | 作用 | 可确认值 |
| --- | --- | --- |
| `[0]` | 姿态攻击 shell | 0 初始化、1 等输入、2 空/过渡、3 攻击活动 |
| `[1]` | 当前武器/动作分支 | 随姿态和武器改变 |
| `[2]` | 动作内部 step | init/active/recovery 等 |
| `[3]` | 未在本文统一命名 | 不猜用途 |

证据来自地面 idle shell 和分发 `src/player/zero/attack/ground/idle.c:15-60`，以及字段定义 `include/entity/player.h:75-78`。walk/dash/air/wall/ladder 分别有自己的 shell；多个选择函数仍为汇编，见第 11 节。

`IsAttackOK` 先检查主武器，必要时再检查不同的副武器；Buster 普通上限为 3 个在场弹，Elf 可到 4；Saber/Rod 通常可发起；Shield 受 restriction 和输入禁用影响（`src/player/zero/attack/util.c:14-143`）。该函数是 `NON_MATCH`。

charge 阈值的源码数组为：

- full：120 / 90 / 60 Tick；
- semi：40 / 30 / 20 Tick；
- 下标由 quick-charge、Elf、chip 等速度修正决定。

证据：`src/player/zero/attack/util.c:218-249`，`SECOND=60` 见 `include/constants/constants.h:24-26`。**当前原型的 Saber 42/84 Tick 不是这组原作阈值**（`prototype/scripts/feel_tuning.gd:35-45`）。

### 8.2 姿态到武器

| 姿态 | Buster 身体 motion | Saber | Rod | Shield | 调度证据 |
| --- | --- | --- | --- | --- | --- |
| ground idle | `DM008` | 三连、蓄力、上斩、throw、Split | 横/上/下、蓄力、1000 | guard/throw | `attack/ground/idle.c:15-60,69-546,889-910` |
| walk | `DM009` | 行走斩/可转地面逻辑 | 重定向/保留移动 | 独立 walk 表 | `attack/ground/walk.c:19-108,117-353` |
| dash | `DM010` | dash slash 等 | 重定向并记 dash 水平 | 姿态分支 | `attack/ground/dash.c:14-141,150-371,531-536` |
| air | `DM011` | air slash、charge、EX 分支 | 空中动作表 | guard/throw 表 | `attack/air.c:16-75,84-310,482,730-755` |
| wall | `DM012` | wall slash/charge | normal/charge | guard/throw 表 | `attack/wall.c:13-106,115-459` |
| ladder | `DM013` | ladder slash/charge | 梯子动作表 | guard/throw 表 | `attack/ladder.c:1-106,115-376` |

表中的相对路径均为 `src/player/zero/...`。具体 Saber action ID 定义在 `include/constants/entity/weapon.h:27-53`。不应把所有姿态统一成一个“攻击时锁死移动”的状态：restriction 字段明确区分 move、dash、shield、main/sub charge（`include/entity/player.h:171-182`），Buster 可以随移动姿态换身体 motion。

普通行走斩是独立的单次 `SABER_WALK`，不是把 `DM014/015/016` 地面三连沿 X 轴平移。`walk_saber_1` 创建一次武器实体并把普通跑步的 command/duration 相位带入 `DM021_ZERO_SABER_RUN_1`，随后继续把同一相位带入 `DM022_ZERO_SABER_RUN_2`，最后回到 `DM002_ZERO_RUN`（`attack/ground/walk.c:242-310`）。该路径不轮询三连输入；松开方向或跳跃会改变 ground phase/main mode，并由 `zero.c:257-267` 取消普通攻击。站立三连则持续设置 `restriction.move`，所以两者必须分别实现。

### 8.3 武器实体生命周期

- **Buster**：`CreateBuster` 决定 charge/element/EX 变体后调用实体工厂（`src/player/zero/attack/util.c:145-209`，ROM 注释 `0x0803413C`）。`CreateWeaponBuster` 分配 `WEAPON_MOVE_Z_BUSTER` 并写 charge/facing（`src/weapon/buster.c:43-72`）；init 增加 `bulletCount`，delete 减少（`:83-108,120-157`）。
- **Saber**：`CreateWeaponSaber` 会结束旧 Saber 并记录 `saberAction`（`src/weapon/saber.c:46-83`）；init 根据 action 选择 weapon motion、hitbox、音效、伤害，update 跟随 Zero 坐标/朝向并分发 action（`:85-205`）。这些关键函数为 `NON_MATCH`，精确 hitbox 时点需继续对汇编或逐帧录像。
- **Rod**：工厂写入 `rodID`，以动作选择 motion/碰撞表（`src/weapon/rod.c:33-96`）。Rod 的方向输入和部分 charge 分支仍有汇编边界。
- **Shield**：guard 是 `src/weapon/shield.c:27-74` 创建的跟随实体；飞盾是独立实体 `src/weapon/shield_fly.c:99-173`，会维持 charge restriction。二者不要合并成单一 melee hitbox。
- 武器管理器初始化、清场和 ID -> routine 表见 `src/weapon/weapon.c:14-27,56-64,107-125`；公开工厂签名见 `include/weapon.h:10-45`。

因为武器实体阶段在 Zero 之后（`src/game/main.c:520-523`），正确的原型调度是：Zero 攻击步骤创建实体 -> 当 Tick 武器 Update -> 统一注册 hitbox -> collision。若 Godot 在创建后直到下一物理帧才启用碰撞，就会整体晚 1 Tick，必须用回归录像明确选择。

### 8.4 当前原型范围

**[本原型取舍]** 当前 `player.gd` 只实现了可玩的 Saber/Buster 输入与测试动作，Rod 与 Shield 尚未进入完整运行状态机。Saber 已接入三连、移动、Dash、地面蓄力、空中普通/蓄力和墙面普通/蓄力的身体与独立 weapon 刀光；移动斩仍是独立 16 Tick 单次状态并保留 walk 取消规则，DM095 的 12 Tick 视觉与前 6 Tick 有效时序匹配原表。8 组 81 张刀光由 OAM manifest 派生为 11 个 `RmzSpriteMotion` Resource，保留 motion/submotion、逐 Tick duration、普通空斩 2 Tick 隐藏延迟及 DM098 循环信息。当前碰撞几何仍用代码矩形近似；Buster 的 10 Tick cooldown、228 px/s 和 3 弹上限，以及 Saber hitbox 的 startup/active/recovery 仍是当前实验参数（`prototype/scripts/feel_tuning.gd`；`prototype/FEEL_REFERENCE.md`）。其中“最多 3 发”与源码基础上限一致，但 cooldown/速度不能因此一并视为原作认证值。

## 9. Animation 与 motion 选择

### 9.0 Godot 全量动作素材库

ROM 直出的 63 组 Zero motion 已整理到 `prototype/assets_local/zero_mmz3/library/`：699 张统一锚点的 OAM 合成帧被封装为 137 条 `RmzSpriteMotion` Resource。运行时代码可通过 `RmzZeroMotionLibrary.load_motion(motion_id, submotion)` 取得逐 Tick 轨道、循环点、锚点与原始朝向；完整索引见该目录的 `catalog.json` 和 `README.md`。

身体动作 Resource 与独立武器特效仍保持分层：Zero 身体使用全量素材库，Saber 刀光使用 `resources/saber_effects/`，Buster 弹体和蓄力光效使用 `resources/combat_effects/`。这样碰撞箱、枪口位置和刀光命中区可以由玩法状态机显式绑定，不会因为身体 PNG 更换而隐式漂移。

### 9.1 动画解释器

`motion_t` 包含 motion value/sub-ID；`AnimState` 保存 command index 和 duration（`include/motion.h:13-15,47-62`；`include/animation.h:10-35`）。`SetMotion` 选择 motion 表及 sub-ID，`GotoMotion` 可从指定 command/duration 继续（`src/entity_motion.c:94-130`）。动画解释器：

- duration 按 Tick 递减；
- command `-1` 结束；
- command `-2` 跳转；
- Zero 在自身 Update 末尾调用一次 `UpdateSpriteAnimation`，除非 `animDisabled`。

证据：`src/animation.c:9-91`、`src/player/zero/zero.c:345-348`。因此 sequence JSON 中 duration 与“屏幕出现多少次 Update”之间要按解释器语义换算，不能直接把 `sheetIdx` 数量当总帧数。

### 9.2 Zero 身体 motion 范围

| motion | 用途 | 定义 |
| --- | --- | --- |
| `DM000` | neutral/default | `include/constants/motion/dynamic.h:4-7` |
| `DM001` | dying idle | 同上；默认选择见 `src/player.c:292-297` |
| `DM002` | run | `dynamic.h:8` |
| `DM003` | dash | `dynamic.h:9` |
| `DM004` | air | `dynamic.h:10` |
| `DM005/006` | wall / wall-air | `dynamic.h:11-12` |
| `DM007` | ladder | `dynamic.h:13` |
| `DM008..013` | Buster 各姿态 | `dynamic.h:14-19` |
| `DM014..029` | Saber 身体动作 | `dynamic.h:20-35` |
| `DM030..037` | Rod 身体动作 | `dynamic.h:36-43` |
| `DM040..048` | Shield 身体动作 | `dynamic.h:46-54` |
| `DM049/050` | stun 左右变体 | `dynamic.h:55-56` |
| `DM052/053/054` | teleport / door3D | `dynamic.h:58-60` |
| `DM055..062` | charge Rod 等 | `dynamic.h:61-65` |

实际轨道在 `sprites/dynamic/zero/**/sequence.json`。可核对的代表例：run `sprites/dynamic/zero/run/sequence.json:4-52`、dash `.../zero/dash/sequence.json:4-47`、air `.../zero/air/sequence.json:4-138`、三连第一段 `.../zero/saber/triple_slash/1/sequence.json:4-46`。本文不转录 frame/OAM 数据。

**[本原型取舍]** 当前合成器按 metasprite OAM 子精灵组合身体与独立武器刀光，而不是把一个 sheet index 当完整帧。现有 manifest 为 28 组 324 张参考帧、276 张运行时镜像：6 组移动、5 组 Buster、9 组 Saber 身体和 8 组 Saber 刀光；身体使用 `96 × 96`/pivot `(50,72)`，刀光使用 `160 × 128`/pivot `(80,96)` 并对齐同一实体原点。刀光 catalog 再把 8 组帧展开成 11 个可复用 Resource。显示层已适配地面三连 18/24/34 Tick、移动斩身体 2+14 Tick 与 DM095 刀光 12 Tick、普通空斩 18、dash slash 原轨道 20 但当前逻辑 18、charge 原轨道 26 但当前 25（`prototype/FEEL_REFERENCE.md:39-47`）。这些缩短处应留在显示适配层，不应偷偷改变判定或取消窗口。

## 10. Dash 残影

### 10.1 原作证据

`CreateAfterImages` 创建 3 个链式 VFX：第一项跟随 Zero，后两项引用前项（`src/vfx/after_image.c:23-47`）。init 设置 palette/坐标（`:51-83`）；update 主体仍为 `NAKED` ARM 汇编，但可观察到：

- 在链中传递历史坐标（`:94-122`）；
- 从 parent 复制 sprite/motion/flip 数据（`:123-178`）。

可确认的生成点：

- 地面 Dash 启动：`src/player/zero/update.c:334-337`；
- 普通跳的 4 次 `dashable` 检查中按 Dash：`:568-577`；
- dash wall jump：`:457-483,672-690`；
- 达到 Dash 幅值的 Rod recoil jump：`:500-509`。

可确认的终止点包括 idle 进入（`:139-143`）、wall init（`:951-956`）、ladder 进入（`:1051-1055,1151-1155`）、damaged（`:1248-1253`）和 door（`:1511-1515,1562-1567`）。Ground Dash -> Jump 本身没有清掉 `shadow`，所以残影能继续记录冲跳的动作轨迹，而不是停留在平台边。

**[边界]** 精确采样频率、透明度曲线和每项寿命仍在 `AfterImage_Update` 汇编中（`src/vfx/after_image.c:85-256`）。仅凭“三实体链”不能推出“每 3 Tick 采样”或“10 Tick 消失”。

### 10.2 当前代码方案

**[本原型取舍]** 当前 Godot 代码保存生成时的世界坐标、动作纹理、动画帧、朝向和 physics frame（`prototype/scripts/player.gd:13-23,648-700`），绘制历史 sample 而非把当前帧画在角色身后（`:738-749`）。参数为每 3 Tick 采样、最多 3 张、寿命 10 Tick（`prototype/scripts/feel_tuning.gd:20-22`），这是视觉近似，不是已证明的 ROM 常量。

`dash_jump_trail_active` 使地面 Dash 后起跳的残影跨越上升、顶点和下落继续生成，直到落地、贴墙、受伤/死亡等明确终止（`prototype/scripts/player.gd:656-681`）。测试覆盖历史姿势/方向和冲跳延续（`prototype/tests/feel_smoke_test.gd:79-107`）。

## 11. 反编译完成度与禁止猜测区

本仓库宏的实际含义应这样阅读：

- **普通 C**：项目已经给出重建实现；仍不等于官方源码命名。
- **`NON_MATCH`**：存在便于理解的 `#if MODERN` 语义 C，但 ROM 匹配路径仍 `INCCODE` 汇编；可依赖高层控制流，不应把编译细节或未命名字段当定论。
- **`NAKED`/`INCCODE`**：权威主体仍是手写/导入 ARM 汇编；只有能从指令和调用点直接确认的行为才能写进严格规格。

对 Zero 运行最重要的边界：

| 区域 | 状态 | 位置 |
| --- | --- | --- |
| `Zero_Init` / `Zero_Update` | `NON_MATCH` | `src/player/zero/zero.c:29-124,349-351`；ROM `0x08028FD8/0x080292C0` |
| `HandlePlayerInput` | `NAKED` | `src/player/zero/input/util.c:56-1228` |
| command dash / Rod button count | `NON_MATCH` | `src/player/zero/input/util.c:1230-1331` |
| Ultimate commands | `NAKED` | `src/player/zero/input/util.c:1351,1522,1749,1903` 附近 |
| Ground idle input / Air input | `NON_MATCH` | `src/player/zero/input/input.c:44-110,193-270` |
| normal jump rise / wall slide / knockback init | `NON_MATCH` | `src/player/zero/update.c:559-620,966-1008,1323-1392` |
| Binded ground/air | `NAKED` | `src/player/zero/update.c:1685,1856` 起 |
| walk/dash/wall/ladder attack shell | 多处 `NAKED`；air shell `NON_MATCH` | `attack/ground/walk.c:35`、`attack/ground/dash.c:30`、`attack/wall.c:28`、`attack/ladder.c:28`、`attack/air.c:16-75` |
| Rod 输入/charge 分支 | 多处 `NAKED` | 如 `attack/ground/idle.c:549`、`attack/air.c:482` |
| Shield 动作选择 | 多处 `NAKED` | 如 `attack/ground/idle.c:912`、`attack/ground/walk.c:356`、`attack/air.c:758`、`attack/wall.c:462` |
| Saber weapon factory/init/update | `NON_MATCH` | `src/weapon/saber.c:46-205` |
| Shield guard update | `NAKED` | `src/weapon/shield.c:89` 起 |
| Afterimage update | `NAKED` | `src/vfx/after_image.c:85-256` |

在这些区域中，未知计数器、未命名 flag、Ultimate 指令序列、Rod/Shield 的逐 Tick取消窗和残影淡出曲线必须继续查汇编或做 ROM 逐帧实验。不能为了填表而命名。

## 12. 原作证据与当前原型差异清单

| 项目 | RMZ3 原作证据 | 当前原型 | 后续处理 |
| --- | --- | --- | --- |
| 普通跳早期按 Dash | `dashable=4`，4 次 rise 检查内可转 3.5 并出残影（`update.c:433-441,559-579`） | 地面才可启动 Dash（`player.gd:321-325`） | 保持用户当前规则；严格 RMZ3 模式另开参数和测试 |
| 地面 Dash 冲跳 | 保留高速水平幅值；跳跃不清 afterimage | 已实现 `dash_jump_trail_active` | 保留并覆盖上升/下落/落地回归 |
| 墙跳转高速墙跳 | 起跳 held Dash 或 DM005 command-0 窗口内 held Dash 转 DM006 | 两条入口均已实现；延迟转换从 DM006 command 1 开始 | 保留速度、残影、动画入口和顶点 Tick 回归 |
| Dash 冲出台阶 | 本 Tick X 后检测地板；fall init 后按重力离散下落 | 已有回归 `feel_smoke_test.gd:109-130` | 加移动平台/单向平台版本 |
| 朝向 | 左清 flip、右设 flip；提取帧默认左 | 逻辑右镜像纹理 | 不反转碰撞或武器方向 |
| 残影 | 3 实体链复制历史 parent pose；精确 cadence 未解 | 3 Tick采样/3张/10 Tick寿命 | 参数标近似；以后对 ROM 录像 |
| 时钟 | GBA 每刷新 Tick | Godot 60 Hz | 保持每 Tick位移；不按现实秒硬校正 |
| 碰撞器 | metatile pushout + posture range | `CharacterBody2D` | 斜角、单向/移动平台要专门回归 |
| 武器 | 四武器、各姿态、独立 weapon entity | Saber/Buster 可玩，Rod/Shield未完成 | 先补调度与空实体，再逐动作认证 |
| charge/cooldown | charge 源码阈值有装备修正；多处汇编 | Saber 42/84、Buster cooldown 10 | 继续标原型参数，勿伪称原作 |
| 受伤/无敌 | Body/collision 驱动，精确效果跨多个模块 | HP16、hurt16、invuln90 | 用录像与 collision 源码另做认证 |
| 门/梯子/拘束 | 独立主状态 | 玩家运行时尚未完整覆盖 | 加入显式状态，禁止塞进通用 idle |

## 13. 面向原型的实现顺序

以下顺序既保持当前可玩性，又能逐步逼近原作：

1. **固定 Tick 驱动**：输入快照 -> 状态输入转换 -> 移动/地形 -> 攻击状态 -> 武器实体 -> hitbox 注册 -> collision -> damage -> animation。为每段写单独的 frame counter，hitstop 时统一冻结。
2. **把状态结构显式化**：至少保存 main state、phase、subphase、attack shell/action/step、posture、`dx/dy`、soft-platform 状态和 facing。不要只靠动画名推断玩法状态。
3. **锁定三项移动回归**：左右朝向；Dash 离台按 `0,0.25...` 下落；Dash Jump 残影跨顶点。现有 `feel_smoke_test.gd:37,79-130` 应继续作为最低门槛。
4. **为 Air Dash 规则建模式开关**：默认继续遵守用户指定的“普通空中按 Dash 无效”；严格 RMZ3 预设再实现 normal jump 的 `dashable=4` 四次 handler 检查，并单测同 Tick、后续 1/2/3 次检查和窗口过期。墙跳已按独立的起跳 held-Dash 与 DM005 初始窗口延迟转换两条路径测试；Rod recoil 只验证已证实的初速/残影，不臆造按 Dash 转换。
5. **补 Ladder/door/damaged 的真正主状态**：状态进入时统一取消/保留 attack、afterimage 和速度，按本文第 7 节的证据实现；先不猜 bind 汇编计数。
6. **补 Rod/Shield 的调度骨架**：先实现四武器 ID、主副武器选择、charge 计数、各 posture 的 shell 和独立 weapon entity；动作细节逐个从已解 C/汇编和录像认证。
7. **动画与判定解耦**：motion sequence 只决定显示；攻击 startup/active/recovery、取消窗和实体生成 Tick由逻辑表控制。对每个动作记录“输入 Tick、实体创建 Tick、第一次注册、第一次命中”。
8. **建立证据账本**：每个调参项都写来源等级、源码行、ROM/录像版本、当前值和误差。汇编未解项保持 `unknown`，不能用看似精确的猜值替代。

## 14. 最小验收表

每次改玩家运行时至少执行：

- 60 Tick 持方向：起步阶段和总位移不漂移。
- 29 次 Dash 活动更新：距离 `101.5 px`，松键/按键转换不改变计数。
- 满跳：先移动后加重力，峰值和落地 Tick稳定。
- Dash 离台：状态立刻成为 fall，后续逐 Tick 纵向位移增量为 0、0.25、0.5...（无无限悬空）。
- 普通空中按 Dash：当前默认无效；严格 RMZ3 预设的 normal jump 仅在 `dashable` 四次 rise 检查内有效。
- 墙跳：普通 2 px/tick 与 held-Dash 3.5 px/tick 分支分开；DM005 初始窗口可延迟转 DM006；强制离墙 7 Tick；纵速为 0 的顶点 Tick不提前切 fall。
- facing：左移身体朝左，右移身体朝右，Saber/Buster hitbox 与弹道同方向。
- 残影：保存当时 pose/facing/world position；Dash Jump 过顶点仍有历史轨迹，落地/墙/伤害时停止。
- 武器：Zero 创建后同逻辑 Tick进入武器更新和 hitbox 注册；同一 Saber entity 不重复命中同一目标。
- 受击：collision Tick 尾切状态，下一 Tick 执行 damaged；攻击和残影按入口规则清除。

这份表只约束已证实或明确选择的行为。对 `NAKED`/`NON_MATCH` 边界，验收应先记录观测，再更新规格，不能反过来让当前实现成为“原作证据”。
