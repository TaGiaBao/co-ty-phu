"""Tạo biến thể nhà theo màu người chơi: tô lại mái/tường, giữ nguyên bóng đổ pixel.
Chạy: python tools/recolor_houses.py  → client/assets/02_Dice_And_Board/owned/<tên>_<màu>.png"""
import colorsys, os
import numpy as np
from PIL import Image

ROOT = os.path.join(os.path.dirname(__file__), "..", "client", "assets", "02_Dice_And_Board")
OUT = os.path.join(ROOT, "owned")
COLORS = ["f59e0b", "3b82f6", "22c55e", "e11d74", "8b5cf6", "ef4444"]

def hsv_arrays(a):
    rgb = a[..., :3] / 255.0
    mx, mn = rgb.max(-1), rgb.min(-1)
    v = mx
    s = np.where(mx > 0, (mx - mn) / np.maximum(mx, 1e-6), 0)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    d = np.maximum(mx - mn, 1e-6)
    h = np.where(mx == r, ((g - b) / d) % 6, np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)) / 6
    return h, s, v

# Vùng được tô lại theo từng sprite
def mask_for(name, h, s, v, alpha):
    on = alpha > 20
    red = ((h < 0.055) | (h > 0.94)) & (s > 0.35) & (v > 0.2)
    if name in ("house_lv1", "house_lv2"):
        return on & red
    H, W = alpha.shape
    yy, xx = np.mgrid[0:H, 0:W]
    if name == "house_lv3":
        tree = (yy > H * 0.55) & (xx > W * 0.6)   # cây xanh góc phải dưới giữ nguyên
        return on & (((h > 0.12) & (h < 0.36) & (s > 0.2) & (v > 0.2)) | red) & ~tree
    # tòa tháp / Landmark: tô tường xám nhạt (cửa kính xanh giữ nguyên), bỏ phần mái phía trên
    walls = (s < 0.16) & (v > 0.42) & (yy > H * 0.3) & (yy < H * 0.8)
    return on & walls

def recolor(name, hexcol):
    im = np.array(Image.open(os.path.join(ROOT, name + ".png")).convert("RGBA")).astype(float)
    h, s, v = hsv_arrays(im)
    m = mask_for(name, h, s, v, im[..., 3])
    pr, pg, pb = (int(hexcol[i:i + 2], 16) / 255 for i in (0, 2, 4))
    ph, ps, pv = colorsys.rgb_to_hsv(pr, pg, pb)
    out = im.copy()
    sat = 0.55 if name == "house_tower" else 0.95
    if m.any():
        mean_v = v[m].mean()
        ys, xs = np.nonzero(m)
        for y, x in zip(ys, xs):
            nv = v[y, x] if name == "house_tower" else min(1.0, v[y, x] * pv / mean_v * 0.95)
            r, g, b = colorsys.hsv_to_rgb(ph, min(1.0, ps * sat), nv)
            out[y, x, :3] = (r * 255, g * 255, b * 255)
    return Image.fromarray(out.astype(np.uint8), "RGBA"), int(m.sum())

os.makedirs(OUT, exist_ok=True)
for name in ["house_lv1", "house_lv2", "house_lv3", "house_tower"]:
    for c in COLORS:
        img, n = recolor(name, c)
        img.save(os.path.join(OUT, f"{name}_{c}.png"))
    print(name, "pixels recolored:", n)
