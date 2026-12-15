"""Cắt sprite từ 2 ảnh tổng hợp → client/assets/<thư mục>/*.png (nền tối được xóa thành trong suốt).

Chạy:  python tools/slice_assets.py "D:/Download/ảnh chi tiết tổng hợp"
Tọa độ (x0, y0, x1, y1) tính theo ảnh gốc 1376x768. Sửa bảng SLICES nếu muốn cắt lại.
"""
import json
import sys
from collections import deque
from pathlib import Path

from PIL import Image

SHEET_A = "Gemini_Generated_Image.png"      # Nhân vật, bàn cờ, thẻ, UI, vật phẩm nhỏ, môi trường
SHEET_B = "Gemini_Generated_Image (1).png"  # Vật phẩm lớn, thẻ đặc biệt, tiền polymer, thời tiết, xe

# name: (sheet, folder, rect, remove_bg)
SLICES = {
    # ---- 01_Characters
    "char_anh_nam": ("A", "01_Characters", (32, 70, 114, 252), True),
    "char_tho_nu": ("A", "01_Characters", (128, 70, 206, 252), True),
    "char_grab": ("A", "01_Characters", (220, 70, 304, 252), True),
    "char_van_phong": ("A", "01_Characters", (318, 70, 400, 244), True),
    "pose_jail": ("A", "01_Characters", (620, 168, 690, 252), True),
    "pose_hooray": ("A", "01_Characters", (515, 70, 577, 160), True),
    "pose_sad": ("A", "01_Characters", (576, 70, 624, 160), True),
    # ---- 02_Dice_And_Board
    "tile_go": ("A", "02_Dice_And_Board", (853, 68, 937, 134), True),
    "tile_jail": ("A", "02_Dice_And_Board", (936, 68, 1020, 134), True),
    "tile_co_hoi": ("A", "02_Dice_And_Board", (1019, 68, 1103, 134), True),
    "tile_khi_tuong": ("A", "02_Dice_And_Board", (1102, 68, 1186, 134), True),
    "tile_san_bay": ("A", "02_Dice_And_Board", (1185, 68, 1269, 134), True),
    "tile_ben_xe": ("A", "02_Dice_And_Board", (1268, 68, 1352, 134), True),
    "tile_cho_ben_thanh": ("A", "02_Dice_And_Board", (853, 140, 937, 208), True),
    "tile_ho_guom": ("A", "02_Dice_And_Board", (936, 140, 1020, 208), True),
    "tile_lang_bac": ("A", "02_Dice_And_Board", (1019, 140, 1103, 208), True),
    "tile_cau_rong": ("A", "02_Dice_And_Board", (1102, 140, 1186, 208), True),
    "tile_ha_long": ("A", "02_Dice_And_Board", (1185, 140, 1269, 208), True),
    "tile_plain": ("A", "02_Dice_And_Board", (1268, 140, 1352, 208), True),
    "tile_red": ("A", "02_Dice_And_Board", (853, 204, 937, 266), True),
    "tile_blue": ("A", "02_Dice_And_Board", (853, 260, 937, 324), True),
    "tile_green": ("A", "02_Dice_And_Board", (936, 260, 1020, 324), True),
    "house_1": ("A", "02_Dice_And_Board", (1022, 255, 1108, 334), True),
    "house_2": ("A", "02_Dice_And_Board", (1108, 236, 1186, 334), True),
    "house_3": ("A", "02_Dice_And_Board", (1188, 218, 1268, 334), True),
    "house_tower": ("A", "02_Dice_And_Board", (1268, 205, 1350, 334), True),
    "dice_3d": ("A", "02_Dice_And_Board", (785, 66, 845, 128), True),
    "tornado": ("A", "02_Dice_And_Board", (788, 260, 856, 330), True),
    # ---- 03_Cards_And_UI
    "card_co_hoi": ("A", "03_Cards_And_UI", (26, 348, 94, 437), False),
    "card_khi_tuong": ("A", "03_Cards_And_UI", (100, 348, 168, 437), False),
    "card_ket_xe": ("A", "03_Cards_And_UI", (173, 348, 241, 437), False),
    "card_bun_cha": ("A", "03_Cards_And_UI", (246, 348, 314, 437), False),
    "card_csgt": ("B", "03_Cards_And_UI", (22, 275, 181, 481), False),
    "card_giai_toa": ("B", "03_Cards_And_UI", (190, 275, 348, 481), False),
    "card_do_xe": ("B", "03_Cards_And_UI", (359, 275, 518, 481), False),
    "card_hop_cho": ("B", "03_Cards_And_UI", (527, 275, 687, 481), False),
    "btn_roll": ("A", "03_Cards_And_UI", (343, 355, 447, 389), True),
    "btn_buy": ("A", "03_Cards_And_UI", (343, 391, 447, 423), True),
    "btn_build": ("A", "03_Cards_And_UI", (343, 425, 447, 457), True),
    "btn_skip": ("A", "03_Cards_And_UI", (343, 459, 447, 491), True),
    "btn_next": ("A", "03_Cards_And_UI", (343, 493, 447, 525), True),
    "frame_rust": ("A", "03_Cards_And_UI", (466, 458, 577, 527), True),
    "frame_bamboo": ("A", "03_Cards_And_UI", (581, 458, 690, 527), True),
    # ---- 04_Items_And_Currency
    "item_lo_cot": ("B", "04_Items_And_Currency", (35, 62, 140, 165), True),
    "item_mu_bao_hiem": ("B", "04_Items_And_Currency", (168, 60, 255, 162), True),
    "item_ve_xe_om": ("B", "04_Items_And_Currency", (290, 90, 390, 135), True),
    "item_tra_da": ("B", "04_Items_And_Currency", (396, 62, 465, 162), True),
    "item_quat_nan": ("B", "04_Items_And_Currency", (480, 66, 570, 158), True),
    "item_chia_khoa": ("B", "04_Items_And_Currency", (600, 68, 695, 152), True),
    "money_10k": ("B", "04_Items_And_Currency", (20, 558, 188, 642), True),
    "money_20k": ("B", "04_Items_And_Currency", (195, 558, 363, 642), True),
    "money_50k": ("B", "04_Items_And_Currency", (370, 558, 543, 642), True),
    "money_100k": ("B", "04_Items_And_Currency", (20, 648, 188, 732), True),
    "money_200k": ("B", "04_Items_And_Currency", (195, 648, 363, 732), True),
    "money_500k": ("B", "04_Items_And_Currency", (370, 648, 543, 732), True),
    "atm_card": ("B", "04_Items_And_Currency", (554, 596, 664, 660), True),
    # ---- 05_Environment_And_VFX
    "vfx_flood": ("B", "05_Environment_And_VFX", (738, 56, 1032, 268), False),
    "vfx_traffic": ("B", "05_Environment_And_VFX", (1043, 56, 1354, 268), False),
    "veh_cub": ("B", "05_Environment_And_VFX", (760, 330, 865, 440), True),
    "veh_dream": ("B", "05_Environment_And_VFX", (895, 335, 1005, 440), True),
    "veh_bus": ("B", "05_Environment_And_VFX", (1025, 305, 1205, 445), True),
    "veh_grab": ("B", "05_Environment_And_VFX", (1205, 325, 1355, 445), True),
    "deco_pole": ("B", "05_Environment_And_VFX", (735, 475, 835, 745), True),
    "deco_banh_mi": ("B", "05_Environment_And_VFX", (825, 570, 965, 725), True),
    "deco_chairs": ("B", "05_Environment_And_VFX", (985, 590, 1160, 730), True),
    "deco_sign": ("B", "05_Environment_And_VFX", (1165, 555, 1275, 720), True),
}


def close_to(c, bg, tol):
    return abs(c[0] - bg[0]) <= tol and abs(c[1] - bg[1]) <= tol and abs(c[2] - bg[2]) <= tol


def remove_bg(img: Image.Image, tol=12) -> Image.Image:
    """Flood-fill từ viền ảnh: điểm gần màu nền → trong suốt. Viền đen của sprite được giữ."""
    img = img.convert("RGBA")
    w, h = img.size
    px = img.load()
    seen = bytearray(w * h)
    q = deque()
    for x in range(w):
        q.append((x, 0)); q.append((x, h - 1))
    for y in range(h):
        q.append((0, y)); q.append((w - 1, y))
    while q:
        x, y = q.popleft()
        if x < 0 or y < 0 or x >= w or y >= h or seen[y * w + x]:
            continue
        seen[y * w + x] = 1
        c = px[x, y]
        # nền là màu xám đậm ~ (24..35); dùng màu chính điểm đó làm mốc cục bộ
        if not (c[0] < 48 and c[1] < 48 and c[2] < 52 and close_to(c, (c[0], c[0] + 2, c[0] + 4), tol) and c[0] > 14):
            continue
        px[x, y] = (0, 0, 0, 0)
        q.extend(((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)))
    return img.crop(img.getbbox()) if img.getbbox() else img


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    src = Path(sys.argv[1] if len(sys.argv) > 1 else "D:/Download/ảnh chi tiết tổng hợp")
    out = Path(__file__).resolve().parent.parent / "client" / "assets"
    sheets = {"A": Image.open(src / SHEET_A).convert("RGB"), "B": Image.open(src / SHEET_B).convert("RGB")}
    manifest = {}
    for name, (sheet, folder, rect, rb) in SLICES.items():
        im = sheets[sheet].crop(rect)
        im = remove_bg(im) if rb else im.convert("RGBA")
        d = out / folder
        d.mkdir(parents=True, exist_ok=True)
        im.save(d / f"{name}.png")
        manifest[name] = {"folder": folder, "sheet": sheet, "x": rect[0], "y": rect[1], "w": rect[2] - rect[0], "h": rect[3] - rect[1], "size": im.size}
    (out / "manifest.json").write_text(json.dumps(manifest, indent=2, ensure_ascii=False), encoding="utf-8")
    print(f"Đã cắt {len(manifest)} sprite vào {out}")


if __name__ == "__main__":
    main()
