# -*- coding: utf-8 -*-
"""把 Noto Sans SC / Noto Serif SC 裁剪为游戏实际用到的字符，供网页版等无系统字体的平台使用。

修改游戏中的任何中文文字后，重新运行：
    python tools/subset_fonts.py <NotoSansSC-Regular.otf> <NotoSerifSC-Bold.otf>
字体来自 https://github.com/notofonts/noto-cjk （SIL OFL 1.1）。
依赖： fonttools
"""
import glob, os, sys
from fontTools import subset

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "assets", "fonts")

chars = set(chr(c) for c in range(0x20, 0x7F))
chars |= set("，。、：；！？「」『』（）《》·—…→←↑↓✦◇◆●○■□×％／～“”‘’ⅡⅠ")
for pattern in ["scripts/*.gd", "assets/levels/design.json"]:
    for path in glob.glob(os.path.join(ROOT, pattern)):
        chars |= set(open(path, encoding="utf-8").read())
chars = sorted(c for c in chars if ord(c) >= 0x20)
text = "".join(chars)
print("字符数：", len(chars))

for source, name in [(sys.argv[1], "NotoSansSC-Subset.otf"), (sys.argv[2], "NotoSerifSC-Bold-Subset.otf")]:
    options = subset.Options()
    options.layout_features = ["*"]
    options.name_IDs = ["*"]
    options.notdef_outline = True
    font = subset.load_font(source, options)
    subsetter = subset.Subsetter(options)
    subsetter.populate(text=text)
    subsetter.subset(font)
    target = os.path.join(OUT, name)
    subset.save_font(font, target, options)
    print(name, os.path.getsize(target) // 1024, "KB")
