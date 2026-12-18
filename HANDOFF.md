# 当前开发交接

## 2026-12-18T00:22:20Z | QA03 | Claude | 已完成

**QA03 完成，未发现缺陷。** 修理工厂 15 区经过反复死亡、按 R 重试、坑死和出口旁重试，共 123 次，每次重建后同一帧的角色、守卫、首领、弹体和区域节点都与干净进入时一致。节点数不增长，会话与任务存档不变。详见 [QA03 重试实测](prototype/FACTORY_RETRY_AUDIT.md)。

- 开始 2026-12-18T00:08:07Z，由 `agent_task.py claim Claude` 领取，领取提交 `708414d`（VERIFIED），基线 main `e280098`。分支 claude/factory-conveyor-guard-fix-kr78vv，等待主 Agent 审核合入。
- 复现：`tools/godot-4.7/Godot_v4.7-stable_linux.x86_64 --headless --fixed-fps 60 --path prototype --script res://tests/repair_retry_test.gd`，679 项断言；30、60、120、144 FPS 摘要均为 470065064。三种临时篡改均能报错。
- 验证：快速检查十二项、基础测试 36 项通过，整关通关，QA02 跳跃审计 0 失败。AI04 的高速带顶墙限制和初始菜单 4 个 ObjectDB 实例未释放的提示仍然存在。
- 遗留：出口已触发但延迟重建未执行时按 R 的竞态没有出现，未能覆盖。额度未知，按不足处理，推送后暂停。下轮先运行 `python3 tools/agent_task.py list`，建议 QA04。

## GitHub 进度

目标仓库为 [zchans/zero5](https://github.com/zchans/zero5/tree/main)，主分支 main。当前交接所在提交用 `git log -1 --oneline -- HANDOFF.md` 查看。

| 提交 | 已交付 | 验证证据 |
| --- | --- | --- |
| [6e89e35](https://github.com/zchans/zero5/commit/6e89e35) | 物理阶段、输入、布局验收、海堤接力、工厂初版 | runtime_order_test、layout_test、skyway_test |
| [24f368e](https://github.com/zchans/zero5/commit/24f368e) | 工厂 51 张前景屏、15 区、8 名守卫、首领、结算及分区重试 | repair_lab_test 连续通关，另测掉坑恢复 |
| [c668e7c](https://github.com/zchans/zero5/commit/c668e7c) | README 协作入口、任务表、交接、额度与 Git 检查工具 | 文档链接和表格检查，干净同步、未提交及额度判定分支检查 |

游戏最近一次 Linux Godot 4.7 验证通过 12 项快速检查和 36 项基础测试。30、60、120、144 FPS 的通用物理回放均为 43 个采样，摘要 3333353905。历史包体验证显示本地 PCK 通关，便携包无私有目录及工厂入口。本轮没有重建包。

## 仍需处理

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
