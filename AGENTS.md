# 开发环境

从新克隆的工作区开始开发时，在仓库根目录先运行 `python3 tools/restore_project.py`。运行素材、参考图和引擎已保存在 `private_snapshot/`，脚本会按平台恢复，保留已有文件。不要根据刚克隆时缺少 `assets_local/` 判断资源丢失。

在 Linux x86-64 上运行 `bash tools/cloud_smoke.sh` 可以自动恢复、导入并执行三项快速测试。完整测试、Windows 启动方式和已知问题见 [CLOUD_START.md](CLOUD_START.md)。

私有快照包含本地测试素材和构建。对外分发时遵循 [素材清单](prototype/ASSET_INVENTORY.md)，不要把私有快照打入公开包。
