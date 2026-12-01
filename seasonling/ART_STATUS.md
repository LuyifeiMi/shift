# 美术与声音素材说明

本项目的程序使用 AI 辅助编写，手绘图片由 Qwen-Image 2.1 生成。已使用的图片均随源码保存在 assets/art 中。

| 素材 | 文件 | 游戏中的用途 |
| --- | --- | --- |
| 春季森林 | assets/art/spring.png | 春之谷背景 |
| 夏季森林 | assets/art/v2/summer.png | 夏之森背景；秋之崖用同一张画加秋色着色 |
| 冬季森林 | assets/art/v2/winter.png | 冬之冢背景 |
| 母树标题画 | assets/art/v2/title.png | 主菜单、开场说明页背景、归种之地背景（角色已改为垂手站立，由角色部件拼合） |
| 季芽 | assets/art/v2/seasonling.png | 角色部件动画 |
| 岩石 | assets/art/v2/stone.png | 地形石头纹理 |
| 森林植物图集 | assets/art/v2/flora.png | 蕨类、花草、枯木、蘑菇，放在地面上作装饰（位置由 build_terrain.py 选） |
| 五张关卡分层画 | assets/levels/*/bg_*.png | 画师绘制，只作地形参考：tools/build_levels.py 描出碰撞，不放进游戏包 |
| 地形图 | assets/levels/*/terrain_*.png | tools/build_terrain.py 由碰撞生成，游戏用 shaders/terrain.gdshader 按季节画成石头、苔藓、落叶或积雪 |

季障（根障、藤幕、枯枝、冰棘）、墓芽和季核由引擎按各地图的剪影颜色绘制。秋季通过引擎着色呈现；角色的待机、行走、跳跃和攀爬采用图片部件动画。母树场景复用标题图中的树木。

当前氛围底音、短音与脚步音由引擎合成。游戏不包含未取得下载产物的图片或音乐。

已用 0.2 版图片的生成请求保存在 assets/art/v2/prompts/，先前春季图的请求保存在 assets/art/spring.prompt.json。请求中的 reference_images 是生成时使用的临时引用标识，重新生成时应先上传相应参考图并替换标识。

英文标题字体为 AstroVision（assets/fonts/AstroVision.ttf，SIL OFL 1.1）。界面字体使用 Noto Sans SC 与 Noto Serif SC Bold 的子集（assets/fonts/，SIL OFL 1.1，许可证见 assets/fonts/OFL.txt），由 tools/subset_fonts.py 从 https://github.com/notofonts/noto-cjk 的原始字体裁剪。

Godot 的许可证及第三方声明位于 third_party/godot/。没有将生成服务的凭据或连接配置纳入仓库。
