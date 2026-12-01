# 季芽 · 四季回响

**Seasonling — A Forest Remembers**

GitHub Game Off 2026（主题 SHIFT）参赛作品。使用 Godot 4 制作的 2D 横版平台游戏。

四季被季障割裂。季芽可以用季核强行跃迁（Shift），赌上性命撕开季障；也可以在季障前长眠，用自己的养分为下一代开路。季芽不会继承记忆，但森林会。

![主菜单](docs/menu.png)

## 玩法

- 每张季节地图的尽头都有一道 **季障**：春之谷的根障、夏之森的藤幕、秋之崖的枯枝、冬之冢的冰棘。
- 在季障前 **短按 Shift**：消耗 34 季灵跃迁（一代最多跃迁两次）。成功则季障永久敞开，你带着季核进入下一季；失败则此生结束（春夏 20%、夏秋 30%、秋冬 50%）。
- 在季障前 **长按 Shift**：长眠于此。季障从此为后来者敞开，季核留在原地并回满季灵。
- 冬季跃迁必然归土，冰棘只为长眠者融化，所以至少需要两代才能通关。
- 打开四道季障，把季核带到归种之地，短按 Shift 唤醒森林。
- 原地打转 30 秒，会有一只萤火出来引路（设置里关掉「提示」就不会出现）。

| 操作 | 键鼠 | 手柄 |
| --- | --- | --- |
| 移动 | A / D、左右方向键 | 左摇杆、方向键 |
| 跳跃 | 空格（短按跳得低） | A |
| 蹲下 | S / ↓（走进低矮通道会自动蹲下） | 左摇杆下、方向键下 |
| 跃迁 | 短按 Shift | 短按 RB |
| 长眠 | 长按 Shift 2.5 秒 | 长按 RB 2.5 秒 |
| 季核与季障 | Tab / I | Y |
| 暂停 | Esc | Start |
| 全屏 | F11 | 设置页 |

![游戏画面](docs/gameplay.png)

## 运行

- 直接游玩：运行 `dist-v1.0/Seasonling.exe`（单文件，由下方构建脚本生成），或把 `dist-web/` 用任意静态服务器打开（浏览器版）。
- 编辑：安装 Godot 4.5 或更高版本（验证版本 4.7.2），导入 [`seasonling/project.godot`](seasonling/project.godot)，按 **F5**。
- Windows 上可以双击根目录的 `启动游戏.cmd`。

## 测试与构建

```shell
godot --headless --path seasonling --fixed-fps 60 -- --self-test
godot --headless --path seasonling --script res://tests/menu_save_test.gd
```

自动测试共 104 项，用真实物理验证季障的阻挡与开启、跃迁与长眠的各个分支、低矮通道的蹲行、防卡关措施、季核掉落位置和存档迁移。

另有两个机器人：

- 探索机器人：检查每张地图有没有掉进去就出不来的地方，并生成萤火引路的路线。
- 通关机器人：用真实操作从新开局一直玩到结局。

```shell
godot --headless --path seasonling --fixed-fps 60 -- --explore OUT.json
python seasonling/tools/build_routes.py OUT.json
godot --headless --path seasonling --fixed-fps 60 -- --playthrough
```

详见 [`VALIDATION.md`](seasonling/VALIDATION.md)。

构建 Windows 发行版（需要安装 Godot 4.7.2 导出模板）：

```powershell
powershell -ExecutionPolicy Bypass -File seasonling/tools/build_windows.ps1 -GodotExe "C:\Path\To\Godot.exe"
```

输出位于 `dist-v1.0/`。

构建网页版（itch.io 浏览器游玩，无线程变体，不需要特殊响应头）：

```powershell
powershell -ExecutionPolicy Bypass -File seasonling/tools/build_web.ps1 -GodotExe "C:\Path\To\Godot.exe"
```

输出 `dist-web/` 和可直接上传的 `Seasonling-web.zip`（约 41 MB）。构建产物、Godot 缓存和个人存档都不纳入版本控制。

## 文档

- [设计说明](seasonling/DESIGN.md)：季障规则、设计取舍、可调参数
- [发布清单与 itch.io 文案](seasonling/RELEASE.md)
- [素材说明](seasonling/ART_STATUS.md)

## 素材与 AI 使用

游戏默认英文，可在「设置 → Language · 语言」切换为简体中文（英文文本见 `seasonling/assets/i18n/en.json`，修改中文文字后运行 `python seasonling/tools/i18n_extract.py` 检查漏翻）。

背景音乐来自 Scott Buckley 与 Kevin MacLeod（incompetech.com），均为 CC BY 4.0，完整署名见 [`assets/music/CREDITS.txt`](seasonling/assets/music/CREDITS.txt)。itch.io 页面素材与文案在 [`itch/`](itch/)。

程序使用 AI 辅助编写。关卡分层画由画师绘制，作为地形参考；游戏里的地形由引擎按碰撞形状画成石头、苔藓与积雪，背景用森林画；主菜单画、角色和装饰图由 Qwen-Image 2.1 生成。季障、墓芽、季节着色、角色部件动画、交互音效由引擎绘制或合成。界面字体为 Noto Sans SC / Noto Serif SC 的子集（SIL OFL 1.1，见 `seasonling/assets/fonts/OFL.txt`）。

已用素材的生成请求见 [`prompts/`](seasonling/assets/art/v2/prompts/)。Godot 及其第三方组件声明保留在 [`third_party/godot/`](seasonling/third_party/godot/)。

## 制作与许可

- 策划与程序：Miranda Lu
- 美术：AquaZ

| 内容 | 许可 |
| --- | --- |
| 源代码（脚本、着色器、场景、测试、工具） | [MIT](LICENSE)，© 2026 Miranda Lu |
| 美术（`assets/art/`、关卡画 `assets/levels/*/bg_*.png`、`itch/` 图片） | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)，© 2026 AquaZ、Miranda Lu |
| 音乐 | CC BY 4.0，作者见 [`CREDITS.txt`](seasonling/assets/music/CREDITS.txt) |
| 字体（Noto Sans/Serif SC、AstroVision） | SIL OFL 1.1 |
