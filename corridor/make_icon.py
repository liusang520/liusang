#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""生成 1024x1024 应用图标：一条向深处收拢的镜廊 + 中央镜门。"""
from PIL import Image, ImageDraw, ImageFilter

S = 1024
cx = S // 2
FLOOR = 852

# ---- 背景：深蓝径向 + 地面反光 ----
img = Image.new("RGB", (S, S), "#05060f")
d = ImageDraw.Draw(img)
for r in range(S, 0, -4):
    t = r / S
    d.ellipse([cx - r, S/2 - r, cx + r, S/2 + r],
              fill=(int(5 + 32 * (1 - t) ** 1.7),
                    int(6 + 36 * (1 - t) ** 1.7),
                    int(16 + 76 * (1 - t) ** 1.7)))

def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))

warm = (255, 168, 110)
gold = (255, 217, 138)
cool = (150, 220, 255)

# ---- 拱门（层层向内收）----
layers = 6
for i in range(layers):
    t = i / (layers - 1)
    w = int(392 - i * 52)
    spring = int(742 - i * 30)          # 起拱线
    lw = max(7, 20 - i * 3)
    color = lerp(warm, cool, t) + (int(70 + 175 * t),)
    d.arc([cx - w, spring - w, cx + w, spring + w], 180, 360, fill=color, width=lw)
    d.line([cx - w, spring, cx - w, FLOOR], fill=color, width=lw)
    d.line([cx + w, spring, cx + w, FLOOR], fill=color, width=lw)

# 地面
d.line([cx - 430, FLOOR, cx + 430, FLOOR], fill=(196, 206, 255, 90), width=6)

img = img.convert("RGBA")
# 光晕
img = Image.alpha_composite(img.filter(ImageFilter.GaussianBlur(16)), img)

# ---- 中央镜门 ----
door = Image.new("RGBA", (S, S), (0, 0, 0, 0))
dd = ImageDraw.Draw(door)
dw, dtop, dbot = 108, 330, 800
for k in range(28):                      # 从外到内的柔光
    a = int(6 + k * 3)
    dd.rounded_rectangle([cx - dw - 26 + k, dtop - 26 + k, cx + dw + 26 - k, dbot + 26 - k],
                         radius=90, outline=(190, 226, 255, a), width=2)
dd.rounded_rectangle([cx - dw, dtop, cx + dw, dbot], radius=86, fill=(226, 240, 255, 240))
dd.rounded_rectangle([cx - dw, dtop, cx + dw, dbot], radius=86, outline=(255, 255, 255, 255), width=7)
door = door.filter(ImageFilter.GaussianBlur(3))
img = Image.alpha_composite(img, door)
img = Image.alpha_composite(img.filter(ImageFilter.GaussianBlur(14)), img)

# 镜中之影：一个人形剪影
d = ImageDraw.Draw(img)
d.ellipse([cx - 36, 470, cx + 36, 542], fill=(40, 44, 92, 255))
d.rounded_rectangle([cx - 50, 546, cx + 50, 740], radius=44, fill=(40, 44, 92, 255))
d.ellipse([cx - 22, 400, cx + 22, 444], fill=(255, 217, 138, 120))   # 头顶微光

# ---- 记忆碎片 ----
def shard(px, py, r, color):
    d.polygon([(px, py - r), (px + r * 0.78, py), (px, py + r), (px - r * 0.78, py)], fill=color)

shard(214, 470, 32, (255, 217, 138, 225))
shard(806, 560, 26, (255, 217, 138, 205))
shard(268, 726, 20, (150, 220, 255, 190))
shard(768, 748, 24, (150, 220, 255, 180))

# ---- 暗角 ----
vig = Image.new("L", (S, S), 0)
ImageDraw.Draw(vig).ellipse([-S * 0.10, -S * 0.10, S * 1.10, S * 1.10], fill=255)
vig = vig.filter(ImageFilter.GaussianBlur(80))
img = Image.composite(img, Image.alpha_composite(img, Image.new("RGBA", (S, S), (3, 4, 12, 255))), vig)

out = "/home/user/Doubao/chats/38454337479053314/corridor/Corridor/Assets.xcassets/AppIcon.appiconset/icon1024.png"
img.convert("RGB").save(out, "PNG")
img.convert("RGB").resize((256, 256)).save("/tmp/icon_preview.png")
print("saved", out)
