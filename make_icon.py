#!/usr/bin/env python3
"""程序绘制 AppScheduler 图标：蓝色渐变底 + 白色时钟(9:00) + 圆角透明蒙版。
遵循项目既有规则：用 rounded_rectangle 直接 putalpha，中心不透明、四角透明。
"""
from PIL import Image, ImageDraw
import os

S = 1024
img = Image.new("RGBA", (S, S), (0, 0, 0, 0))

top = (44, 120, 230)
bot = (20, 70, 180)
for y in range(S):
    t = y / (S - 1)
    r = int(top[0] + (bot[0] - top[0]) * t)
    g = int(top[1] + (bot[1] - top[1]) * t)
    b = int(top[2] + (bot[2] - top[2]) * t)
    ImageDraw.Draw(img).line([(0, y), (S, y)], fill=(r, g, b, 255))

cx, cy = S // 2, S // 2
R = int(S * 0.30)
d = ImageDraw.Draw(img)
d.ellipse([cx - R, cy - R, cx + R, cy + R], fill=(255, 255, 255, 255))
d.ellipse([cx - R, cy - R, cx + R, cy + R], outline=(0, 0, 0, 40), width=6)

# 9:00 -> 分针朝上、时针朝左
mw = 14
d.rounded_rectangle([cx - mw // 2, cy - int(R * 0.78), cx + mw // 2, cy],
                    radius=mw // 2, fill=(20, 70, 180, 255))
hw = 16
d.rounded_rectangle([cx - int(R * 0.55), cy - hw // 2, cx, cy + hw // 2],
                    radius=hw // 2, fill=(20, 70, 180, 255))
d.ellipse([cx - 18, cy - 18, cx + 18, cy + 18], fill=(20, 70, 180, 255))

# 圆角透明蒙版（center opaque, corners transparent）
mask = Image.new("L", (S, S), 0)
ImageDraw.Draw(mask).rounded_rectangle([0, 0, S, S], radius=int(S * 0.225), fill=255)
img.putalpha(mask)
img.save("AppIcon.png")

os.makedirs("AppIcon.iconset", exist_ok=True)
sizes = [16, 32, 64, 128, 256, 512]
for s in sizes:
    im = img.resize((s, s), Image.LANCZOS)
    im.save(f"AppIcon.iconset/icon_{s}x{s}.png")
im.save("AppIcon.iconset/icon_16x16@2x.png")
img.resize((64, 64)).save("AppIcon.iconset/icon_32x32@2x.png")
img.resize((256, 256)).save("AppIcon.iconset/icon_128x128@2x.png")
img.resize((512, 512)).save("AppIcon.iconset/icon_256x256@2x.png")
img.resize((1024, 1024)).save("AppIcon.iconset/icon_512x512@2x.png")
print("icon done")
