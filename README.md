# 季芽 · 四季回响

**Seasonling — A Forest Remembers**

一个使用 Godot 4 制作的 2D 横版平台解谜体验版。季芽借助季核跨越四季；当一代生命归土，它留下的种子、藤蔓、溪流与根桥，会成为下一代继续前行的道路。

![主菜单](docs/menu.png)

## 运行

1. 安装 Godot 4.5 或更高版本；本项目使用 Godot 4.7.2 验证。
2. 导入 [`seasonling/project.godot`](seasonling/project.godot)。
3. 按 **F5** 开始游戏。

也可以从仓库根目录执行：

```shell
godot --path seasonling
```

Windows 安装 PowerShell 7 后，可以使用根目录的 `启动游戏.cmd` 查找本机 Godot 并启动工程。

## 玩法

- 四季共用一张连续地图，换季保留角色位置并改变通路与交互能力。
- 普通换季消耗 25 季灵，归土概率为春夏 20%、夏秋 30%、秋冬 50%、冬春 100%。
- 归土后从春季开始，找回原处的满耐久季核；先前的生态变化继续保留。
- 带着任意剩余季灵抵达母树祭坛，完成最后一次短按 Shift，唤醒森林。

| 操作 | 键鼠 | 手柄 |
| --- | --- | --- |
| 移动 | A / D、左右方向键 | 左摇杆、方向键 |
| 跳跃 | 空格 | A |
| 夏季攀藤 | W / S、上下方向键 | 左摇杆上下、方向键 |
| 交互 | E | X |
| 换季 | 短按 Shift 后松开 | 短按 RB 后松开 |
| 长眠归土 | 长按 Shift 1.2 秒 | 长按 RB 1.2 秒 |
| 季核档案 | Tab / I | Y |
| 暂停 | Esc | Start |
| 全屏 | F11 | 设置页 |

![游戏画面](docs/gameplay.png)

## 工程与验证

工程、详细通关说明和构建脚本位于 [`seasonling/`](seasonling/)。

```shell
godot --headless --path seasonling --fixed-fps 60 -- --self-test
godot --headless --path seasonling --script res://tests/menu_save_test.gd
```

体验版包含 65 项自动检查，另有标题设置页退出时保持旅程存档的回归检查。验证范围见 [`VALIDATION.md`](seasonling/VALIDATION.md)。

Windows 便携包可以通过 PowerShell 7 构建：

```powershell
pwsh -File seasonling/tools/build_windows.ps1 -GodotExe "C:\Path\To\Godot.exe"
```

输出位于 `dist-v0.2/`。构建产物、Godot 缓存及个人存档均不纳入版本控制。

## 素材与 AI 使用

程序使用 AI 辅助编写。手绘背景、角色和装饰图由 Qwen-Image 2.1 生成；季节着色、角色部件动画、交互音效和氛围底音由引擎实现。

素材说明见 [`ART_STATUS.md`](seasonling/ART_STATUS.md)，已用素材的生成请求见 [`prompts/`](seasonling/assets/art/v2/prompts/)。Godot 及其第三方组件声明保留在 [`third_party/godot/`](seasonling/third_party/godot/)。
