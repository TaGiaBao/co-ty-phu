"""Nhập các ảnh dùng được từ bộ VN_Monopoly_80_Assets_TachRoi vào client/assets.

Chạy:  python tools/import_vn80.py "<thư mục đã giải nén>"
Chỉ lấy những file cắt đúng; các file bị cắt lỗi (dính mảnh, sai nội dung) bị bỏ qua — xem README.
"""
import sys
from pathlib import Path

from PIL import Image

# nguồn -> (thư mục đích, tên mới, cắt bỏ mảnh thừa phía dưới?)
PICK = {
    "02_Dice_And_Board/house_lv1_cap4.png": ("02_Dice_And_Board", "house_lv1", False),
    "02_Dice_And_Board/house_lv2_nha_ong.png": ("02_Dice_And_Board", "house_lv2", False),
    "02_Dice_And_Board/house_lv3_chung_cu_mini.png": ("02_Dice_And_Board", "house_lv3", False),
    "03_Cards_And_UI/card_back_co_hoi.png": ("03_Cards_And_UI", "card_back_co_hoi", False),
    "03_Cards_And_UI/card_back_khi_tuong.png": ("03_Cards_And_UI", "card_back_khi_tuong", False),
    "03_Cards_And_UI/art_card_khong_tu.png": ("03_Cards_And_UI", "card_khong_tu", False),
    "03_Cards_And_UI/art_card_vietlott.png": ("03_Cards_And_UI", "card_vietlott", False),
    "03_Cards_And_UI/art_card_bun_cha.png": ("03_Cards_And_UI", "card_bun_cha_v2", False),
    "03_Cards_And_UI/banner_text_co_hoi.png": ("03_Cards_And_UI", "banner_co_hoi", True),
    "03_Cards_And_UI/banner_text_khi_tuong.png": ("03_Cards_And_UI", "banner_khi_tuong", True),
}


def cut_bottom_fragments(im: Image.Image) -> Image.Image:
    """Giữ dải hàng dày đặc dài nhất (phần chữ chính), bỏ mảnh của hình bên cạnh dính trên/dưới."""
    a = im.getchannel("A")
    w, h = im.size
    dense = [sum(1 for x in range(w) if a.getpixel((x, y)) > 20) > w * 0.25 for y in range(h)]
    best, cur, best_range = 0, 0, (0, h)
    for y in range(h + 1):
        if y < h and dense[y]:
            cur += 1
        else:
            if cur > best:
                best, best_range = cur, (y - cur, y)
            cur = 0
    out = im.crop((0, best_range[0], w, best_range[1]))
    return out.crop(out.getbbox()) if out.getbbox() else out


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    src = Path(sys.argv[1])
    dst = Path(__file__).resolve().parent.parent / "client" / "assets"
    for rel, (folder, name, cut) in PICK.items():
        im = Image.open(src / rel).convert("RGBA")
        if cut:
            im = cut_bottom_fragments(im)
        (dst / folder).mkdir(parents=True, exist_ok=True)
        im.save(dst / folder / f"{name}.png")
        print(f"{rel} -> {folder}/{name}.png {im.size}")


if __name__ == "__main__":
    main()
