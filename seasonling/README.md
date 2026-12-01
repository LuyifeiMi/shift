# 季芽 四季回响 1.0 · 工程目录

玩法、操作和运行方式见仓库根目录的 [README](../README.md)，设计规则见 [DESIGN.md](DESIGN.md)。

## 目录

| 路径 | 内容 |
| --- | --- |
| `scripts/world_state.gd` | 唯一的持久状态：季节、世代、季核、季障、世代谱系、存档 |
| `scripts/game.gd` | 游戏规则：跃迁、长眠、季障判定、提示文字、归土流程 |
| `scripts/forest.gd` | 地图加载、碰撞、季障与墓芽的绘制 |
| `scripts/game_ui.gd` | 菜单、HUD、归土画面、季核档案、结局 |
| `assets/levels/<季节>/level.json` | 由 `tools/build_levels.py` 从画师分层图生成的碰撞与出生点 |
| `assets/levels/design.json` | 手工设计数据：季障的位置、样式、颜色 |
| `tools/build_terrain.py` | 应用 `design.json` 里的地形修改（如秋之崖地下通道），重描碰撞，生成地形图 `terrain_*.png` 和植物位置 |
| `tools/seal_spans.py` | 关卡图重建后重新计算季障的绘制高度 |
| `tools/subset_fonts.py` | 修改中文文字后重新裁剪内置字体 |
| `tools/build_windows.ps1`、`tools/build_web.ps1` | 构建 Windows 与网页发行版 |
| `tests/` | 自动测试 |

## 存档

正式存档位于 `user://forest_v2.json`（存档格式第 3 版，可读取 0.2/0.3 的第 2 版存档，旧存档的季障全部视为关闭）；设置位于 `user://presentation.cfg`。

- 通过启动脚本运行时，文件保存在本工程的 `.local-data` 中。
- 直接运行 exe 时，文件位于 `%APPDATA%/Godot/app_userdata/季芽 · 四季回响/`。

测试与截图模式不会写入正式存档。

## 截图

```shell
godot --path . -- --capture ABSOLUTE_DIRECTORY
```

生成标题、说明、设置、四季、每道季障关闭与打开的状态、归土画面、种子放置地、季核档案、暂停与结局截图。
