# 洛克人 Zero 5 私有开发环境

2026-12-16 的本地工程已按原目录归档。源码直接在仓库中，素材、引擎和构建等文件位于 `private_snapshot/`。新工作区先恢复再启动 Godot。所有命令都从仓库根目录运行。

## Codex Cloud 和 Linux x86-64

```bash
bash tools/cloud_smoke.sh
```

脚本使用 Python 3 标准库恢复两处素材和 Linux 版 Godot 4.7 Stable，不需联网下载。接着导入 `prototype/project.godot`，再以 60 帧运行磁轨熔炉通关、关卡安全和组合键测试。需要 Bash、timeout、grep 和能够运行 Godot 的系统库。已指定 `GODOT_BIN` 时会使用该引擎，只恢复素材。

单独恢复和执行完整测试可用以下命令。测试过程会读写游戏存档，建议使用临时数据目录。

```bash
python3 tools/restore_project.py
export XDG_DATA_HOME="$(mktemp -d)"
./prototype/run_prototype.sh --headless --import
bash tools/run_foundation_tests.sh
```

全量测试需要 ripgrep。原始版本中，补回素材后 29 项测试有 28 项通过。`clearance_test` 的 `expired dash finishes crossing` 断言仍失败。画面、音效和手柄需要桌面试玩验收。

## Windows x86-64

在 PowerShell 运行 `py -3 tools/restore_project.py`，恢复引擎、素材和构建包。运行 `prototype\run_prototype_windows.bat` 重新导入并启动源码版。运行 `play_ferric_windows.bat` 只会启动快照中的预构建版本。Windows 引擎主程序和便携 PCK 与试玩 ZIP 中的文件完全相同，脚本会从 ZIP 恢复到原路径。

## 完整还原与版本管理

- `python3 tools/restore_project.py --all` 在全新目录还原本次归档的全部 15,774 个补充文件，加上仓库中的 290 个原始工程文件，共 16,064 个文件。包含两个平台的引擎、两处素材、构建、截图及旧导入缓存。日常开发推荐默认恢复，让 Godot 重建本机缓存。
- `python3 tools/restore_project.py --assets-only` 只恢复 `prototype/assets_local/` 和 `assets_local/`，共 9,029 个文件。
- 恢复脚本校验分卷和完整 ZIP 的 SHA-256。已存在的文件保留原样，若要逐字节复现请用干净的克隆目录。恢复出的文件由 Git 忽略，修改后不会自动更新归档。
- `build/` 中较早的迁移 ZIP 和 Git bundle 只保留历史源码快照。继续开发请使用当前私有仓库。原始工程不含 ROM 本体。请勿公开包含私人素材的仓库、归档、截图或构建。
- 当前关卡和操作说明见 [原型 README](prototype/README.md)。菜单入口为 `prototype/scenes/initial_menu.tscn`，关卡入口为 `prototype/scenes/foundry.tscn`。
