#!/usr/bin/env python3
"""Desenha o ícone do Drive Lab (1024×1024, RGB sem transparência)."""
import math
import sys
from PIL import Image, ImageDraw, ImageFilter

S = 1024
out = sys.argv[1] if len(sys.argv) > 1 else "Sources/App/Assets.xcassets/AppIcon.appiconset/Icon.png"

# Fundo: azul profundo com leve gradiente diagonal.
img = Image.new("RGB", (S, S))
top, bottom = (16, 44, 96), (6, 18, 44)
px = img.load()
for y in range(S):
    for x in range(S):
        t = (x * 0.35 + y * 0.65) / S
        px[x, y] = tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(3))

# Brilho difuso em azul elétrico no alto.
glow = Image.new("RGB", (S, S), (0, 0, 0))
ImageDraw.Draw(glow).ellipse((560, -180, 1180, 440), fill=(47, 123, 255))
img = Image.blend(img, Image.composite(glow, img, glow.convert("L").point(lambda v: 90 if v else 0)).filter(ImageFilter.GaussianBlur(120)), 0.55)

d = ImageDraw.Draw(img)
cx, cy, r = S // 2, 560, 300
# Trilha do mostrador.
d.arc((cx - r, cy - r, cx + r, cy + r), start=150, end=390, fill=(40, 64, 110), width=34)
# Arco ativo em azul elétrico.
d.arc((cx - r, cy - r, cx + r, cy + r), start=150, end=300, fill=(47, 123, 255), width=34)
# Marcas finas.
for i in range(13):
    a = math.radians(150 + i * 20)
    r1, r2 = r - 70, r - (100 if i % 3 == 0 else 86)
    d.line((cx + r1 * math.cos(a), cy + r1 * math.sin(a), cx + r2 * math.cos(a), cy + r2 * math.sin(a)),
           fill=(200, 214, 240), width=8 if i % 3 == 0 else 5)
# Ponteiro e cubo.
a = math.radians(300)
d.line((cx, cy, cx + (r - 120) * math.cos(a), cy + (r - 120) * math.sin(a)), fill=(255, 255, 255), width=22)
d.ellipse((cx - 34, cy - 34, cx + 34, cy + 34), fill=(255, 255, 255))
d.ellipse((cx - 14, cy - 14, cx + 14, cy + 14), fill=(47, 123, 255))
# Linha de estrada estilizada na base.
d.rounded_rectangle((cx - 150, 830, cx + 150, 846), radius=8, fill=(47, 123, 255))

img.save(out, optimize=True)
print("OK", out, img.size, img.mode)
