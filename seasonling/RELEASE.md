# 发布清单与 itch.io 文案

提交截止：**2026 年 12 月 1 日 13:37 PST（北京时间 12 月 2 日 05:37）**。

## 提交前清单

- [ ] 提交并推送 1.0 的全部改动到公开 GitHub 仓库 `LuyifeiMi/shift`。
- [ ] 在仓库根目录添加开源许可文件（规则不限许可种类，由团队决定；代码常用 MIT，美术可另行声明）。
- [ ] 运行 `tools/build_windows.ps1`，把 `dist-v1.0/`（`Seasonling.exe` 和 `licenses/`）打成 zip 上传到 itch.io，平台勾选 Windows。2026-11-29 已重新生成 `Seasonling-windows.zip`（约 68 MB，含音乐）。
- [ ] 运行 `tools/build_web.ps1`，上传 `Seasonling-web.zip`，勾选「This file will be played in the browser」，视口 1280×720，打开「Fullscreen button」。不需要开启 SharedArrayBuffer。2026-11-29 已重新生成（约 41 MB，含音乐）。
- [ ] 修改地图或 `design.json` 的 `ramps` 后，重新跑探索机器人并运行 `tools/build_routes.py`，否则萤火路线和季核掉落点会过时。
- [ ] 修改中文文字后运行 `python tools/i18n_extract.py`，确认 `assets/i18n/en.json` 没有漏翻。
- [ ] 修改游戏中的中文文字后，先运行 `python tools/subset_fonts.py` 重新裁剪字体，否则网页版会缺字。
- [ ] 至少一人在真实时间里完整通关一次，记录用时与代数。
- [ ] itch.io 页面：封面、5 张截图和完整的英文页面文案都已在仓库根目录 [`itch/`](../itch/page.md)（`cover.png`、`screenshots/`、`page.md`），照着 `page.md` 填写即可。重新生成：`--capture` 截图后运行 `python tools/make_itch_assets.py 截图目录`。
- [ ] 在 Game Off 2026 活动页提交。

## itch.io 文案

### 一句话

> 四季被割裂。撕开季节，或者长眠于此，把路留给下一代。

### 中文简介

森林曾由一棵贯通四季的母树庇护。凛冬枯竭之后，四季被季障割裂，母树陷入沉睡。

你是季芽，母树播下的最后一批灵种之一。每张季节地图的尽头都有一道季障：

- **短按 Shift**，用季核强行跃迁。成功则撕开季障，带着季核继续前进；失败则此生结束。
- **长按 Shift 2.5 秒**，在季障前长眠。你的养分会让季障永远为后来者敞开。

季芽不会继承记忆，但森林会。前代撕开的季障、长眠时留下的墓芽，都会留给下一代。打开四道季障，把季核带回归种之地，唤醒森林。

### English

> The seasons have been torn apart. Tear through them — or rest here, and leave the way open for those who follow.

You are a Seasonling, one of the last seeds of a sleeping Mother Tree. At the end of every season stands a seal of roots, vines, branches or ice.

- **Tap Shift** to force a season shift with your Season Core. Survive, and the seal is torn open for good. Fail, and this life ends.
- **Hold Shift for 2.5 s** to rest before the seal. Your life feeds the forest, and the seal opens for every Seasonling after you.

Seasonlings remember nothing. The forest remembers everything. Open all four seals and carry the core home.

*Interface languages: English (default) and Simplified Chinese.*

### 操作 / Controls

A/D move · Space jump · S crouch (automatic in low tunnels) · Tap Shift shift season · Hold Shift 2.5 s rest · Tab core & seals · Esc pause · F11 fullscreen. Gamepad supported.

### AI 使用说明 / AI disclosure

- 程序使用 AI 辅助编写。Code was written with AI assistance.
- 主菜单画、角色和装饰图由 Qwen-Image 2.1 生成；关卡分层画由团队画师绘制。Title art, character and decoration images were generated with Qwen-Image 2.1; the level paintings were drawn by our artist.
- 音效由引擎实时合成；背景音乐为人类创作的 CC BY 4.0 作品（Scott Buckley、Kevin MacLeod），见 `assets/music/CREDITS.txt`。Sound effects are synthesized in-engine; the music is human-made, CC BY 4.0 (Scott Buckley, Kevin MacLeod).
- 字体 Noto Sans SC / Noto Serif SC（SIL OFL 1.1）。Fonts: Noto Sans SC / Noto Serif SC (SIL OFL 1.1).
