# 洛克人 Zero 5 云端开发起点

本包是 2026-12-16 的开发快照。解压后从本文件所在目录工作。Godot 入口为 `prototype/project.godot`，菜单场景为 `prototype/scenes/initial_menu.tscn`，磁轨熔炉为 `prototype/scenes/foundry.tscn`。先读 `prototype/README.md` 的磁轨熔炉章节。根目录 README 是长期企划，旧报告描述历史状态。

## 在 Linux 云端验证

使用 Godot 4.7 Stable 标准版，原环境版本为 `4.7.stable.official.5b4e0cb0f`。若镜像缺少引擎，可在允许下载的环境从 [Godot 官方归档](https://godotengine.org/download/archive/4.7-stable/) 获取对应平台版本。把可执行文件加入 PATH 并命名为 godot，或指定 GODOT_BIN 为绝对路径。

```bash
bash tools/cloud_smoke.sh
```

脚本使用 Bash、timeout 和 grep，导入项目并以每秒 60 帧运行通关、关卡安全和组合键回归测试。没有图形桌面也可以运行。测试数据写进临时目录。画面、音效和手柄仍需在桌面上验收。

## 验证范围和保存

- 本包按源码迁移，不含 Git 历史、构建包、引擎、导入缓存、截图或两处 assets_local。原有 Windows 快速启动脚本依赖本地引擎和构建包。桌面试玩可用 Godot 导入工程后按 F5。
- 缺少私人素材时自动显示占位图。全量测试涉及原版素材，部分会报资源缺失或超时。另有 clearance_test 的 expired dash finishes crossing 断言在迁移前的无私有素材副本中失败。不要把这三项快速回归通过当成全部测试通过。
- 继续同一云端任务时先核对最新改动。切换任务前将源文件变更保存到私有仓库，或导出新的带日期源码包并记录测试结果。避免将本机存档、私有素材、密钥或引擎加入版本库。
