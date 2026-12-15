"""Cắt bỏ dải đen/viền thừa ở mép ảnh thẻ (do cắt ảnh gốc bị lệch). Bản gốc lưu ở archive/cards_orig."""
import os, sys
import numpy as np
from PIL import Image

DIR = os.path.join(os.path.dirname(__file__), "..", "client", "assets", "03_Cards_And_UI")
for name in sys.argv[1:]:
    p = os.path.join(DIR, name + ".png")
    a = np.array(Image.open(p).convert("RGBA")).astype(int)
    lum = a[..., :3].mean(-1)
    dark = (lum < 45) | (a[..., 3] < 20)
    cols = dark.mean(0) > 0.6
    rows = dark.mean(1) > 0.6
    x0 = 0
    while x0 < len(cols) and cols[x0]: x0 += 1
    x1 = len(cols)
    while x1 > x0 and cols[x1 - 1]: x1 -= 1
    y0 = 0
    while y0 < len(rows) and rows[y0]: y0 += 1
    y1 = len(rows)
    while y1 > y0 and rows[y1 - 1]: y1 -= 1
    Image.open(p).crop((x0, y0, x1, y1)).save(p)
    print(name, (x0, y0, x1, y1), "từ", a.shape[1], "x", a.shape[0])
