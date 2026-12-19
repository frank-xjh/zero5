# Zero5 AI 任务总表

先读 [交接](HANDOFF.md) 和 [工作流程](AGENTS.md)。下表是建议排期。P0 保证可玩与可交接，P1 改进体验，P2 后续扩展。小、中、大仅表示相对工作量，大项先拆分。空缺负责人用「—」表示。普通领取请用[自动领取工具](AGENT_QUEUE.md)，只有远端确认后才开工。执行步骤见[分阶段计划](ROADMAP.md)，收尾记录见[工作日志](WORKLOG.md)。待领取仅表示无人占用，先核对依赖。路径默认相对 prototype/。最后一列记录最近一次收尾时间，DEV01–04 和 OPS01 为 Git 提交时间补录。后续每轮从 WORKLOG.md 标题复制结束时间，领取时保留上次交接时间。

| 编号 | 优先级 | 状态 | 负责人 | 方向与任务 | 入口 | 依赖 | 验收条件 | 规模 | 最后交接 UTC |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| DEV01 | P0 | 已完成 | Codex | 统一物理阶段和输入回放 | scripts/runtime/ | 无 | 四档帧率回放一致 | 大 | 2026-12-16T21:33:17Z |
| DEV02 | P0 | 已完成 | Codex | 海堤和熔炉布局检查 | tests/layout_test.gd | DEV01 | 密度、视野与落点检查通过 | 中 | 2026-12-16T21:33:17Z |
| DEV03 | P0 | 已完成 | Codex | 修理工厂可玩路线 | tests/repair_lab_test.gd | DEV01 | 15 区连续通关及掉坑重生 | 大 | 2026-12-17T00:57:19Z |
| DEV04 | P0 | 已完成 | Codex | 本地与便携包隔离 | ../tools/build_playtest_pack.gd | DEV03 | 本地可通关，便携无私有目录 | 中 | 2026-12-17T00:57:19Z |
| OPS01 | P0 | 已完成 | Codex | 交接流程与额度检查 | ../AGENTS.md | 无 | 记录三种判定，核验远端 | 小 | 2026-12-17T07:53:54Z |
| OPS03 | P0 | 已完成 | Codex | 任务分解、带时间的工作日志和交接检查 | ../AGENTS.md | OPS01 | 每项有步骤和产出，漏填交接时检查失败 | 中 | 2026-12-17T08:01:15Z |
| OPS04 | P0 | 已完成 | Codex | 公开仓库身份与归档检查 | ../AGENTS.md | OPS03 | 核对提交身份、历史链接和快照 | 中 | 2026-12-17T08:54:50Z |
| OPS05 | P0 | 已完成 | Codex | 自动选取与互斥领取 | ../tools/agent_task.py | OPS03、OPS04 | 跨克隆并发不重复、可核验和安全退回、只读可代领 | 中 | 2026-12-17T10:47:10Z |
| OPS06 | P1 | 已完成 | Codex | 工厂守卫任务书与交接 | ../tasks/AI01.md | OPS05 | 可从队列定位复现步骤、回归命令和交付要求，保留 AI01 供执行者领取 | 小 | 2026-12-19T10:02:02Z |
| QA01 | P0 | 已完成 | Codex | 工厂守卫高度与密度测试 | scripts/repair_lab.gd 中 PATROLS | DEV03 | 对每个巡逻区间检查站姿射线和 240 px 窗口，故意下移或堆叠能报区号 | 中 | 2026-12-17T10:31:54Z |
| QA02 | P0 | 已完成 | Codex | 工厂跑跳可视范围 | tests/repair_lab_test.gd | DEV03 | 记录每次起跳可见落点和净空，特殊梯口单列 | 中 | 2026-12-17T10:55:03Z |
| QA03 | P0 | 已完成 | Claude | 复活与关卡切换压力测试 | scenes/repair_lab.tscn | DEV03 | 各区重复死亡和手动重试，无重复角色、残留弹体或存档变化 | 中 | 2026-12-18T00:22:20Z |
| QA04 | P0 | 已完成 | Codex | 包体隔离自动检查 | ../tools/build_playtest.sh | DEV04 | 两种包在空目录启动，私有资源误入便携包时返回失败 | 小 | 2026-12-19T09:19:12Z |
| AI04 | P0 | 已完成 | Claude | 第 09 区传送带守卫越界 | scripts/rmz_classic_enemy.gd、tests/factory_conveyor_test.gd | QA01 | 出生点等待 20 秒、接近和重试后均不越界超过 1 px，玩家随带运动及通关正常 | 中 | 2026-12-17T14:56:53Z |
| AI01 | P1 | 已完成 | Codex | 守卫开火前重查视线 | scripts/factory_guard.gd [任务书](tasks/AI01.md)、scripts/rmz_classic_enemy.gd | QA01 | 遮挡或离屏取消射击，站姿可反击 | 中 | 2026-12-19T10:13:28Z |
| AI02 | P1 | 已完成 | Codex | 首领攻击预警和恢复窗口 | scripts/factory_hellbat.gd | DEV03 | 半血前后均可闪避，冲刺结束能近战反击 | 中 | 2026-12-19T17:45:22Z |
| AN01 | P1 | 已完成 | Codex | 地图动画一 · 传送带带面与滚轮 | scripts/repair_lab.gd 中 _draw_machinery [任务书](tasks/AN01.md)、scripts/runtime/factory_map.gd | AI04 | 双向带面按地面速度滚动，端点不越界，跨帧率一致，站立随带与下穿通过 | 中 | 2026-12-19T18:09:23Z |
| LV04 | P1 | 已完成 | Codex | 房间递进与门、通道衔接 | scripts/repair_lab.gd、scripts/runtime/factory_passage.gd | DEV03、QA03 | 14 处出入口成对，封锁、梯井和首领门可辨，通关与重试通过 | 中 | 2026-12-19T18:33:43Z |
| LV05 | P1 | 已完成 | Codex | 工厂二维门按原版动作与角色状态过门 | scripts/repair_lab.gd、scripts/runtime/factory_passage.gd、scripts/player.gd | LV04 | 依据已有原版数据校验开关门时序、过门控制交还与重试，标记未核实项 | 中 | 2026-12-19T19:21:59Z |
| ART03 | P1 | 已完成 | Claude | 修复过门画面错位与遮挡 | scripts/runtime/factory_passage.gd、scripts/runtime/factory_door_frames.gd | LV05 | 逐帧复核门扇、门牌、前景接缝与角色遮挡，保持原动作时序 | 中 | 2026-12-19T20:53:44Z |
| LV03 | P1 | 待领取 | — | 验证原始房间连接 | scripts/runtime/factory_map.gd | DEV03 | 逐个记录连接证据，区分确定、推断和改编 | 大 | — |
| AI03 | P1 | 待领取 | — | 首领两阶段回归 | tests/repair_lab_test.gd | AI02 | 覆盖散射、冲刺、重试及击败后停止伤害 | 中 | — |
| AN02 | P1 | 待领取 | — | 地图动画二 · 工厂背景机械与泄压口 | scripts/repair_lab.gd 中 _draw 和 _draw_machinery | AN01 | 08 区装配线和 13 区泄压口各完成一个循环，保留落点、危险物、敌弹和 HUD 可读性 | 中 | — |
| AN03 | P1 | 待领取 | — | 地图动画回归与性能复核 | tests/factory_machinery_test.gd | AN02 | 四档帧率、暂停、重试及切区复测，记录动画前后帧耗时和节点数，15 区原回放通过 | 中 | — |
| LV01 | P1 | 待领取 | — | 低顶和尖刺容错 | scripts/repair_lab.gd 中 PADS | QA02 | 每处高风险跳跃至少验证早、中、晚三个起跳点 | 中 | — |
| LV02 | P1 | 待领取 | — | 装配线和回收井镜头 | scripts/repair_lab.gd 中 _present | QA02 | 上下梯不突跳，下落可见下一落点 | 中 | — |
| ART01 | P1 | 待领取 | — | 工厂图块和调色板抽查 | scripts/runtime/factory_bank.gd | DEV03 | 按编号检查 51 屏并列出错色或接缝坐标 | 中 | — |
| ART02 | P1 | 待领取 | — | 角色透明边缘检查 | scripts/factory_guard.gd | DEV03 | 明暗背景对照，黑底消失且有效轮廓保留 | 小 | — |
| UX01 | P1 | 待领取 | — | 提示适配按键重映射 | scripts/repair_lab.gd 中 _tip | DEV03 | 键盘和手柄提示符合绑定，240 像素内无遮挡 | 中 | — |
| AUD01 | P1 | 待领取 | — | 切场和退出音频释放 | scripts/repair_lab.gd 中 music | DEV03 | 图形模式反复进出后无播放残留或资源泄漏日志 | 小 | — |
| PERF01 | P1 | 待领取 | — | 统计切区耗时 | scripts/repair_lab.gd 中 _enter | DEV03 | 同机记录首进与重试耗时，列出最慢三区和复现条件 | 中 | — |
| OPS02 | P1 | 待领取 | — | Windows 源码启动复核 | ../CLOUD_START.md | DEV04、Windows | 新克隆恢复并从源码进工厂，注明快照包版本差异 | 小 | — |
| REF01 | P2 | 阻塞 | — | 原始刷怪与事件对照 | RUNTIME_AND_LAYOUT.md | 缺原始事件和刷怪表 | 收到来源后逐区列出位置、触发条件和差异 | 大 | — |
| EXT01 | P2 | 待领取 | — | 抽取可复用分区配置 | scripts/runtime/factory_map.gd | QA01、QA02、QA03 | 新增最小测试区无需修改通用流程，原路线仍通过 | 大 | — |

## 可直接分给其他 AI 的工作

- **测试 AI** 在 AI02 验收后做 AI03，检查首领两阶段攻击与重试。
- **关卡 AI** 先做 LV03，依据[门与通道表](prototype/FACTORY_PASSAGES.md)核对原始连接。之后按 [QA02 风险清单](prototype/FACTORY_JUMP_AUDIT.md)做 LV01，先复测 09 区第一跳。
- **地图动画 AI** 按 [动画计划](ROADMAP.md#地图背景动画)参考 [AN01 实测](prototype/FACTORY_MACHINERY.md) 做 AN02。AN03 复核视觉与性能。
- **美术检查 AI** 做 ART01，记录编号和坐标，私有截图只在授权环境保存。
- **工程 AI** 在有 Windows 实机的环境做 OPS02，对照源码版与快照版的启动入口。
- **性能 AI** 做 PERF01，先用外部测试脚本采样，不与关卡 AI 同改场景控制器。

各任务只提交本项改动。并行时指定一名整合者合并表格与交接，修改同一文件的任务串行处理。
