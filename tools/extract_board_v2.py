"""Tách lớp trang trí từ bộ ảnh bàn cờ v2 (2000x1125, các lớp khớp từng điểm ảnh).

  layer_4.png : bàn cờ trống        layer_5.png : bàn cờ đầy đủ
  layer_1.png : logo, 2 bộ thẻ, xúc xắc, tiền (nền trong suốt)

Cách làm: mặt nạ = chỗ layer_5 khác layer_4. Mỗi cụm điểm ảnh liền nhau được gán về ô có
chân đế (điểm thấp nhất) của nó; cụm nằm trong lòng bàn cờ thuộc lớp trung tâm.
Kết quả: client/assets/06_Board_V2/*.png + manifest.json (vị trí theo tọa độ ảnh gốc).

Chạy: python tools/extract_board_v2.py archive/board_v2_source
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

sys.path.insert(0, str(Path(__file__).resolve().parent))
from board_v2_geom import C, L, N, P, R, T, tile_rect  # noqa: E402

DIFF_THRESHOLD = 28
MIN_AREA = 120


def to_st(x, y):
    """Đổi tọa độ ảnh -> (s, t) trên mặt bàn."""
    a = np.array([[(R[0] - T[0]) / N, (L[0] - T[0]) / N], [(R[1] - T[1]) / N, (L[1] - T[1]) / N]])
    s, t = np.linalg.solve(a, np.array([x - T[0], y - T[1]]))
    return s, t


def tile_of(s, t):
    for i in range(40):
        s0, s1, t0, t1 = tile_rect(i)
        if s0 - 0.05 <= s <= s1 + 0.05 and t0 - 0.05 <= t <= t1 + 0.05:
            return i
    return None


def save_crop(rgb, mask, path):
    ys, xs = np.nonzero(mask)
    if len(xs) == 0:
        return None
    x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
    rgba = np.dstack([rgb[y0:y1, x0:x1], (mask[y0:y1, x0:x1] * 255).astype(np.uint8)])
    Image.fromarray(rgba, "RGBA").save(path)
    return {"x": int(x0), "y": int(y0), "w": int(x1 - x0), "h": int(y1 - y0)}


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    src = Path(sys.argv[1])
    out = Path(__file__).resolve().parent.parent / "client" / "assets" / "06_Board_V2"
    out.mkdir(parents=True, exist_ok=True)
    b4 = np.asarray(Image.open(src / "layer_4.png").convert("RGB")).astype(np.int16)
    b5u8 = np.asarray(Image.open(src / "layer_5.png").convert("RGB"))
    b5 = b5u8.astype(np.int16)
    l1 = np.asarray(Image.open(src / "layer_1.png").convert("RGBA"))

    diff = np.abs(b5 - b4).max(axis=2) > DIFF_THRESHOLD
    diff = ndimage.binary_closing(diff, iterations=2)
    diff = ndimage.binary_fill_holes(diff)
    # bỏ dấu sao (watermark) ở góc dưới phải
    diff[990:, 1840:] = False

    H, Wd = diff.shape

    def poly_mask(points):
        img = Image.new("L", (Wd, H), 0)
        ImageDraw.Draw(img).polygon([tuple(p) for p in points], fill=1)
        return np.asarray(img).astype(bool)

    inner = poly_mask([P(C, C), P(N - C, C), P(N - C, N - C), P(C, N - C)])
    manifest = {"tiles": {}, "corners": {}, "center": None, "props": {}}
    l1_alpha = l1[:, :, 3] > 10
    l1_alpha[990:, 1840:] = False

    # ---- Lớp trung tâm: toàn bộ lòng bàn cờ của ảnh 5; chỗ logo/thẻ/xúc xắc/tiền lấy nền ảnh 4
    holes = ndimage.binary_dilation(l1_alpha, iterations=8) & inner
    center_rgb = b5u8.copy()
    center_rgb[holes] = b4.astype(np.uint8)[holes]
    manifest["center"] = save_crop(center_rgb, inner, out / "center_decor.png")

    # ---- Làm sạch: bỏ chữ/đường kẻ (nét mảnh), màu nền ô, dải màu cụm
    r, g, bch = b5[:, :, 0], b5[:, :, 1], b5[:, :, 2]
    mint = (g > r + 6) & (g > 195) & (bch > 185)
    cream = (r > 225) & (g > 215) & (bch > 190)
    bands = np.zeros_like(diff)
    tile_polys = {}
    for i in range(40):
        s0, s1, t0, t1 = tile_rect(i)
        tile_polys[i] = poly_mask([P(s0, t0), P(s1, t0), P(s1, t1), P(s0, t1)])
        if i % 10 == 0:
            continue
        side = i // 10
        bw = 0.5
        if side == 0: q = [P(s0, N - C), P(s1, N - C), P(s1, N - C + bw), P(s0, N - C + bw)]
        elif side == 1: q = [P(C - bw, t0), P(C, t0), P(C, t1), P(C - bw, t1)]
        elif side == 2: q = [P(s0, C - bw), P(s1, C - bw), P(s1, C), P(s0, C)]
        else: q = [P(N - C, t0), P(N - C + bw, t0), P(N - C + bw, t1), P(N - C, t1)]
        bands |= poly_mask(q)
    raw = diff & ~mint & ~cream & ~bands
    hsv = np.asarray(Image.fromarray(b5u8).convert("HSV")).astype(np.float32) / 255.0

    def keep_colorful(m, min_area=250, gray_ok=False, clean_lines=True):
        """Giữ các cụm có màu (biểu tượng, công trình); bỏ cụm xám tối (chữ, đường kẻ) và cụm nhỏ."""
        lab, _ = ndimage.label(m, structure=np.ones((3, 3)))
        out_m = np.zeros_like(m)
        for k, sl in enumerate(ndimage.find_objects(lab), start=1):
            comp = lab[sl] == k
            area = comp.sum()
            if area < min_area:
                continue
            sat = hsv[sl][:, :, 1][comp].mean()
            val = hsv[sl][:, :, 2][comp].mean()
            if not gray_ok and sat < 0.2 and val < 0.6:
                continue
            out_m[sl] |= comp
        if not clean_lines:
            return out_m
        # bỏ vệt đường kẻ: điểm xám tối nằm xa phần có màu quá 3px
        dark = (hsv[:, :, 2] < 0.45) & (hsv[:, :, 1] < 0.3)
        colorful = out_m & ~dark
        out_m &= ~dark | ndimage.binary_dilation(colorful, iterations=3)
        return out_m

    def extrude(poly_pts, h):
        img = Image.new("L", (Wd, H), 0)
        dr = ImageDraw.Draw(img)
        up = [(x, y - h) for (x, y) in poly_pts]
        for a in range(4):
            dr.polygon([poly_pts[a], poly_pts[(a + 1) % 4], up[(a + 1) % 4], up[a]], fill=1)
        dr.polygon(poly_pts, fill=1)
        return np.asarray(img).astype(bool)

    def others(i):
        m = np.zeros_like(diff)
        for j, pm in tile_polys.items():
            if j != i:
                m |= pm
        return m

    # ---- Công trình 4 góc
    for k in (0, 10, 20, 30):
        s0, s1, t0, t1 = tile_rect(k)
        pts = [P(s0, t0), P(s1, t0), P(s1, t1), P(s0, t1)]
        region = extrude(pts, 230) & ~others(k)
        m = raw & region & ~inner
        if k == 0:
            arch = np.zeros_like(diff)
            arch[855:1000, 930:1072] = True
            beige = (r > 205) & (g > 190) & (g < 232) & (bch > 150) & (bch < 210)
            wall = (hsv[:, :, 1] < 0.18) & (hsv[:, :, 2] > 0.35) & (hsv[:, :, 2] < 0.8)
            m |= diff & arch & ~mint & ~bands & ~beige & ~wall
        m = keep_colorful(m, min_area=60 if k == 0 else 300, gray_ok=True, clean_lines=False)
        manifest["corners"][str(k)] = save_crop(b5u8, m, out / f"corner_{k}.png")

    # ---- Biểu tượng trên từng ô (vùng ô kéo lên 120px, không lấn ô khác / lòng bàn)
    for i in range(40):
        if i % 10 == 0:
            continue
        s0, s1, t0, t1 = tile_rect(i)
        pts = [P(s0, t0), P(s1, t0), P(s1, t1), P(s0, t1)]
        m = keep_colorful(raw & extrude(pts, 120) & ~inner & ~others(i))
        if m.sum() >= MIN_AREA:
            info = save_crop(b5u8, m, out / f"tile_{i}.png")
            if info:
                manifest["tiles"][str(i)] = info

    # Đồ vật của layer_1 (mỗi cụm một file)
    l1_labels, _ = ndimage.label(ndimage.binary_dilation(l1_alpha, iterations=3))
    names = {(1000, 350): "deck_co_hoi", (1000, 550): "logo", (1000, 785): "deck_khi_tuong", (1015, 678): "dice", (1180, 730): "money"}
    for k, sl in enumerate(ndimage.find_objects(l1_labels), start=1):
        m = (l1_labels == k) & l1_alpha
        ys, xs = np.nonzero(m)
        if len(xs) < 200:
            continue
        cx, cy = xs.mean(), ys.mean()
        name = min(names.items(), key=lambda kv: (kv[0][0] - cx) ** 2 + (kv[0][1] - cy) ** 2)[1]
        x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
        Image.fromarray(l1[y0:y1, x0:x1], "RGBA").save(out / f"{name}.png")
        manifest["props"][name] = {"x": int(x0), "y": int(y0), "w": int(x1 - x0), "h": int(y1 - y0)}

    (out / "manifest.json").write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    print("tiles:", sorted(int(k) for k in manifest["tiles"]), "corners:", manifest["corners"], "props:", list(manifest["props"]), "center:", manifest["center"])


if __name__ == "__main__":
    main()
