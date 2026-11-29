# 美术与声音素材说明

本项目的程序使用 AI 辅助编写，手绘图片由 Qwen-Image 2.1 生成。已使用的图片均随源码保存在 assets/art 中。

| 素材 | 文件 | 游戏中的用途 |
| --- | --- | --- |
| 春季森林 | assets/art/spring.png | 春季背景 |
| 夏季森林 | assets/art/v2/summer.png | 夏季背景与秋季着色基础 |
| 冬季森林 | assets/art/v2/winter.png | 冬季背景 |
| 母树标题画 | assets/art/v2/title.png | 主菜单与母树场景 |
| 季芽 | assets/art/v2/seasonling.png | 角色部件动画 |
| 岩石 | assets/art/v2/stone.png | 地形材质 |
| 森林植物图集 | assets/art/v2/flora.png | 蕨类、花草、枯木、蘑菇等场景装饰 |
| 五张关卡分层画 | assets/levels/*/bg_*.png | 画师绘制，由 tools/build_levels.py 合成并生成碰撞 |

季障（根障、藤幕、枯枝、冰棘）、墓芽和季核由引擎按各地图的剪影颜色绘制。秋季通过引擎着色呈现；角色的待机、行走、跳跃和攀爬采用图片部件动画。母树场景复用标题图中的树木。

当前氛围底音、短音与脚步音由引擎合成。游戏不包含未取得下载产物的图片或音乐。

已用 0.2 版图片的生成请求保存在 assets/art/v2/prompts/，先前春季图的请求保存在 assets/art/spring.prompt.json。请求中的 reference_images 是生成时使用的临时引用标识，重新生成时应先上传相应参考图并替换标识。

界面字体使用 Noto Sans SC 与 Noto Serif SC Bold 的子集（assets/fonts/，SIL OFL 1.1，许可证见 assets/fonts/OFL.txt），由 tools/subset_fonts.py 从 https://github.com/notofonts/noto-cjk 的原始字体裁剪。

Godot 的许可证及第三方声明位于 third_party/godot/。没有将生成服务的凭据或连接配置纳入仓库。
