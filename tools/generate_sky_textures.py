#!/usr/bin/env python3
"""Génère les textures de ciel et d'horizon lointain pour Chapter 1.

- assets/sky_panorama.png      : panorama équirectangulaire (ciel + soleil + nuages)
- assets/distant_forest.png    : silhouettes de collines/forêt, transparent en haut

Relancer seulement si tu veux régénérer ces images (PIL requis).
"""

from PIL import Image, ImageChops, ImageDraw, ImageFilter
import math
import random

W, H = 2048, 1024
U_SUN, V_SUN = 0.18, 0.36  # position du soleil dans le panorama

random.seed(7)


def lerp(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))


def clamp(v, lo=0, hi=255):
    return max(lo, min(hi, int(v)))


# ---------------------------------------------------------------------------
# 1. Ciel : dégradé + soleil + nuages
# ---------------------------------------------------------------------------
sky_top = (16, 44, 92)
sky_mid = (76, 140, 198)
sky_horizon = (236, 198, 152)
ground_haze = (126, 122, 96)
ground_dark = (38, 42, 33)

pixels = []
for y in range(H):
    v = y / (H - 1)
    if v < 0.5:
        t = v / 0.5
        color = lerp(sky_top, sky_mid, t / 0.58) if t < 0.58 else lerp(sky_mid, sky_horizon, (t - 0.58) / 0.42)
    else:
        t = (v - 0.5) / 0.5
        color = lerp(ground_haze, ground_dark, t)
    pixels.extend([color] * W)

sky = Image.new("RGB", (W, H))
sky.putdata(pixels)

# Nuages : plusieurs octaves de bruit PIL, combinées puis seuillées
octaves = []
for size, sigma, weight in [((64, 32), 90, 0.45), ((128, 64), 70, 0.35), ((256, 128), 55, 0.20)]:
    n = Image.effect_noise(size, sigma).resize((W, H), Image.BICUBIC)
    octaves.append((n, weight))

noise = Image.new("L", (W, H), 0)
for n, weight in octaves:
    scaled = n.point(lambda p, w=weight: clamp(p * w))
    noise = ImageChops.add(noise, scaled)

# Masse nuageuse uniquement dans le haut du ciel
mask = noise.point(lambda p: clamp((p - 118) * 2.3))
band = Image.new("L", (1, H))
band_data = []
for y in range(H):
    v = y / (H - 1)
    if 0.06 < v < 0.50:
        t = (v - 0.06) / 0.44
        band_data.append(int(255 * math.sin(math.pi * t) ** 0.7))
    else:
        band_data.append(0)
band.putdata(band_data)
band = band.resize((W, H), Image.BICUBIC)
mask = ImageChops.multiply(mask, band)

# Adoucit et rend le panorama continu (pas de couture au dos)
mask = mask.filter(ImageFilter.GaussianBlur(6))
edge = 140
left = mask.crop((0, 0, edge, H))
right = mask.crop((W - edge, 0, W, H))
mask.paste(Image.blend(right, left, 0.5), (W - edge, 0))

cloud_color = Image.new("RGB", (W, H))
cp = []
for y in range(H):
    v = y / (H - 1)
    c = lerp((244, 246, 242), (255, 224, 188), min(1.0, max(0.0, (v - 0.28) / 0.22)))
    cp.extend([c] * W)
cloud_color.putdata(cp)
sky.paste(cloud_color, (0, 0), mask)

# Soleil : halo équirectangulaire + disque
sx, sy = int(U_SUN * W), int(V_SUN * H)
glow = Image.new("RGBA", (640, 320), (0, 0, 0, 0))
gp = []
for yy in range(320):
    dy = (yy - 160) / 42.0
    for xx in range(640):
        dx = (xx - 320) / 105.0
        d = dx * dx + dy * dy
        a = clamp(255 * math.exp(-d * 1.4)) if d < 12 else 0
        gp.append((255, 226, 178, a))
glow.putdata(gp)
sky.paste(glow, (sx - 320, sy - 160), glow)
ImageDraw.Draw(sky).ellipse(
    (sx - 9, sy - 7, sx + 9, sy + 7), fill=(255, 250, 232)
)

sky.save("assets/sky_panorama.png", optimize=True)
print("sky_panorama.png", sky.size)

# ---------------------------------------------------------------------------
# 2. Horizon lointain : trois couches de silhouettes
# ---------------------------------------------------------------------------
FW, FH = 2048, 512
far = Image.new("RGBA", (FW, FH), (0, 0, 0, 0))
draw = ImageDraw.Draw(far)


def silhouette(base_y, amp, color, step=26, seed=0):
    rnd = random.Random(seed)
    pts = []
    x = 0
    phase = rnd.uniform(0, math.tau)
    while x <= FW:
        wave = 0.5 + 0.5 * math.sin(x / 170.0 + phase)
        y = base_y - amp * (0.45 + 0.55 * wave) - rnd.uniform(0, amp * 0.18)
        pts.append((x, int(y)))
        x += step
    pts[-1] = (FW, pts[0][1])  # couture parfaite
    draw.polygon(pts + [(FW, FH), (0, FH)], fill=color)


silhouette(430, 120, (118, 138, 138, 205), seed=1)   # collines lointaines
silhouette(470, 92, (74, 102, 82, 235), seed=2)      # forêt moyenne
silhouette(505, 62, (38, 62, 46, 255), seed=3)       # canopée proche

# Quelques arbres hauts détachés pour casser la ligne
rnd = random.Random(11)
for _ in range(26):
    x = rnd.randrange(20, FW - 20)
    h = rnd.randrange(24, 70)
    w = rnd.randrange(8, 18)
    draw.polygon([(x - w, FH), (x, FH - h), (x + w, FH)], fill=(34, 56, 42, 255))

far.save("assets/distant_forest.png", optimize=True)
print("distant_forest.png", far.size)
