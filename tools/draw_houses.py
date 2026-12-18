"""Vẽ nhà 4 cấp, mỗi cấp một kiểu kiến trúc, theo màu người chơi (phối cảnh iso của bàn cờ).
Chạy: python tools/draw_houses.py → client/assets/02_Dice_And_Board/house_*.png và owned/<tên>_<màu>.png"""
import os
from PIL import Image, ImageDraw
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "client", "assets", "02_Dice_And_Board")
COLORS = ["f59e0b", "3b82f6", "22c55e", "e11d74", "8b5cf6", "ef4444"]
OUTPUT = 1.25   # px ảnh trên 1 đơn vị bàn (board.gd thu lại 0.8)
SS = 8          # vẽ lớn rồi thu nhỏ cho mịn
INK = (38, 34, 44)

def rgb(h): return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))
def mix(a, b, t): return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(3))
def lit(c, t): return mix(c, (255, 255, 255), t)
def dim(c, t): return mix(c, (18, 16, 34), t)

class Art:
    def __init__(s, h):
        s.W, s.H = 76, h
        s.im = Image.new("RGBA", (s.W * SS, s.H * SS)); s.d = ImageDraw.Draw(s.im)
    def p(s, x, y, z=0):
        """x: sang phải-xuống, y: sang trái-xuống, z: lên; gốc = góc sau của nền 32x32"""
        return ((s.W / 2 + x - y) * SS, (s.H - 36 + (x + y) * .514 - z) * SS)
    def poly(s, pts, c, w=1.0, ink=INK):
        q = [s.p(*a) for a in pts]; s.d.polygon(q, fill=c)
        if w: s.d.line(q + [q[0], q[1]], fill=ink, width=round(w * SS), joint="curve")
    def line(s, a, b, c, w=1.0): s.d.line([s.p(*a), s.p(*b)], fill=c, width=round(w * SS))
    def box(s, x0, y0, x1, y1, z0, z1, left, right=None, top=None, w=1.0):
        right = right or dim(left, .2); top = top or lit(left, .3)
        s.poly([(x0, y1, z0), (x1, y1, z0), (x1, y1, z1), (x0, y1, z1)], left, w)
        s.poly([(x1, y0, z0), (x1, y1, z0), (x1, y1, z1), (x1, y0, z1)], right, w)
        s.poly([(x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)], top, w)
    def winL(s, x0, x1, y, z0, z1, c=(120, 190, 235), w=.7): s.poly([(x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1)], c, w)
    def winR(s, x, y0, y1, z0, z1, c=(88, 150, 205), w=.7): s.poly([(x, y0, z0), (x, y1, z0), (x, y1, z1), (x, y0, z1)], c, w)
    def blob(s, at, r, c):
        x, y = s.p(*at); r *= SS; s.d.ellipse([x - r, y - r, x + r, y + r], fill=c, outline=INK, width=round(.9 * SS))
    def tree(s, x, y, r=4.2):
        s.line((x, y, 0), (x, y, 6), (104, 70, 42), 1.8); s.blob((x, y, 6 + r * .8), r, (70, 158, 72)); 
        a, b = s.p(x, y, 7 + r * 1.2); s.d.ellipse([a - r * .6 * SS, b - r * .5 * SS, a + r * .1 * SS, b + r * .2 * SS], fill=(124, 200, 108))
    def pad(s, c=(176, 180, 186)): s.box(0, 0, 32, 32, 0, 2, dim(c, .18), dim(c, .32), c)
    def out(s): return s.im.resize((round(s.W * OUTPUT), round(s.H * OUTPUT)), Image.LANCZOS)

def lv1(c):
    """Nhà cấp 4: một tầng, thấp và rộng, mái ngói dốc, có sân và hàng rào"""
    a = Art(60); a.pad((150, 190, 120)); wall = (250, 232, 198)
    a.box(3, 4, 27, 23, 2, 14, wall)
    a.winL(6, 12, 23, 5, 11); a.winL(19, 24, 23, 5, 11); a.winL(14, 18, 23, 2, 11, (122, 78, 46)); a.winR(27, 8, 13, 5, 11); a.winR(27, 15, 20, 5, 11)
    a.poly([(27, 4, 14), (27, 23, 14), (27, 13.5, 25)], dim(wall, .2))
    a.poly([(1, 2, 13), (29, 2, 13), (29, 13.5, 26), (1, 13.5, 26)], dim(c, .3))
    a.poly([(1, 25, 13), (29, 25, 13), (29, 13.5, 26), (1, 13.5, 26)], c)
    for k in (1, 2, 3): a.line((1, 25 - k * 2.9, 13 + k * 3.25), (29, 25 - k * 2.9, 13 + k * 3.25), dim(c, .28), .8)
    for x in range(1, 32, 5):
        if not 13 < x < 20: a.line((x, 31, 2), (x, 31, 7), (255, 255, 255), 1.6)
    a.line((1, 31, 5.5), (12, 31, 5.5), (255, 255, 255), 1.3); a.line((20, 31, 5.5), (31, 31, 5.5), (255, 255, 255), 1.3)
    a.tree(29.5, 27, 3.6); return a.out()

def lv2(c):
    """Nhà ống: hẹp, 3 tầng mái bằng, mặt tiền ban công, tum và bồn nước"""
    a = Art(94); a.pad(); wall = (247, 240, 226)
    a.box(8, 3, 24, 27, 2, 50, c, wall, (206, 200, 190))
    a.winL(10, 22, 27, 2, 13, (92, 98, 110))
    for z in (5, 8, 11): a.line((10, 27, z), (22, 27, z), (150, 156, 168), .7)
    for k, z in enumerate((18, 34)):
        a.winL(10, 15, 27, z + 1, z + 12); a.winL(17, 22, 27, z + 1, z + 12)
        a.box(7, 27, 25, 31, z - 2, z, (236, 232, 224))
        for x in range(7, 26, 3): a.line((x, 31, z), (x, 31, z + 5), INK, .8)
        a.line((7, 31, z + 5), (25, 31, z + 5), INK, 1.3); a.line((25, 27, z + 5), (25, 31, z + 5), INK, 1.3)
        a.blob((9.5, 30, z + 5), 2.1, (84, 172, 80)); a.blob((22.5, 30, z + 5), 2.1, (84, 172, 80))
    for z in (20, 36):
        for y in (7, 16): a.winR(24, y, y + 5, z, z + 9)
    for z in (17, 33): a.line((24, 3, z), (24, 27, z), dim(wall, .35), .9)
    a.box(7, 2, 25, 28, 50, 53, lit(c, .35), dim(wall, .2), (222, 216, 206))
    a.box(10, 5, 20, 14, 53, 62, wall, None, c)
    x, y = a.p(18, 22, 60); r = SS
    a.d.rounded_rectangle([x - 6 * r, y - 3 * r, x + 6 * r, y + 4 * r], 3 * r, fill=(206, 216, 226), outline=INK, width=r)
    a.line((15, 24, 53), (15, 24, 57), INK, 1.2); a.line((21, 20, 53), (21, 20, 57), INK, 1.2)
    a.tree(29, 28, 3.6); return a.out()

def lv3(c):
    """Chung cư: hai khối rộng so le, lưới ban công, sảnh kính và vườn mái"""
    a = Art(106); a.pad(); w = (244, 244, 240)
    def block(x0, y0, x1, y1, top):
        a.box(x0, y0, x1, y1, 2, top, w, dim(w, .16), (198, 204, 210))
        z = 14
        while z + 8 < top:
            a.poly([(x0, y1, z - 1.5), (x1, y1, z - 1.5), (x1, y1, z + 1.8), (x0, y1, z + 1.8)], c, .6)
            a.poly([(x1, y0, z - 1.5), (x1, y1, z - 1.5), (x1, y1, z + 1.8), (x1, y0, z + 1.8)], dim(c, .25), .6)
            n = max(2, round((x1 - x0) / 6)); s = (x1 - x0) / n
            for k in range(n): a.winL(x0 + k * s + 1, x0 + (k + 1) * s - 1, y1, z + 2.6, z + 7.6, w=.5)
            n = max(2, round((y1 - y0) / 6)); s = (y1 - y0) / n
            for k in range(n): a.winR(x1, y0 + k * s + 1, y0 + (k + 1) * s - 1, z + 2.6, z + 7.6, w=.5)
            z += 10
        a.box(x0 - .8, y0 - .8, x1 + .8, y1 + .8, top, top + 2.5, c, None, (176, 200, 158))
    block(2, 2, 17, 24, 66)
    a.box(5, 8, 12, 14, 68.5, 74, (214, 218, 224)); a.blob((13, 20, 70), 2.4, (84, 172, 80))
    block(17, 5, 30, 28, 46)
    a.blob((21, 11, 51), 2.6, (84, 172, 80)); a.blob((26, 22, 50.5), 2.4, (84, 172, 80)); a.blob((21, 23, 50.5), 2, (110, 190, 96))
    a.winL(18, 29, 28, 2, 10, (150, 214, 244)); a.winR(30, 8, 25, 2, 10, (110, 176, 220))
    a.poly([(17, 28, 11), (30, 28, 11), (30, 32, 9), (17, 32, 9)], c)
    a.winL(4, 15, 24, 2, 10, (150, 214, 244)); a.tree(6, 30, 4); return a.out()

def tower(c):
    """Landmark: tháp kính vát tầng, sống nổi màu chủ, vương miện vàng và chóp nhọn có sao"""
    a = Art(160); a.pad((206, 210, 218)); gold = (250, 200, 62)
    a.box(2, 2, 30, 30, 2, 11, (238, 240, 244), None, (214, 218, 226))
    a.winL(4, 28, 30, 3.5, 9, (255, 226, 140)); a.winR(30, 4, 28, 3.5, 9, (236, 196, 110))
    gl, gr = mix((128, 204, 240), c, .34), mix((66, 124, 178), c, .34)
    for m, z0, z1 in ((5, 11, 52), (8, 52, 82), (11, 82, 104)):
        n = 32 - m; a.box(m, m, n, n, z0, z1, gl, gr, lit(c, .4))
        z = z0 + 4
        while z < z1 - 1:
            a.line((m, n, z), (n, n, z), lit(gl, .5), .7); a.line((n, n, z), (n, m, z), dim(gr, .3), .7); z += 4
        s = (n - m) / 4
        for k in (0, 2, 4):
            a.line((m + k * s, n, z0), (m + k * s, n, z1), c if k != 4 else lit(c, .25), 2.2)
            a.line((n, m + k * s, z0), (n, m + k * s, z1), dim(c, .25), 2.0)
        a.box(m - .8, m - .8, n + .8, n + .8, z1 - 1, z1 + 1.5, gold, dim(gold, .25), lit(gold, .35), .8)
    a.box(13.5, 13.5, 18.5, 18.5, 105.5, 113, c)
    a.poly([(13.5, 18.5, 113), (18.5, 18.5, 113), (16, 16, 124)], gold); a.poly([(18.5, 13.5, 113), (18.5, 18.5, 113), (16, 16, 124)], dim(gold, .25))
    a.line((16, 16, 122), (16, 16, 132), INK, 1.6)
    import math
    x, y = a.p(16, 16, 131); st = []
    for k in range(10):
        r = (5.2 if k % 2 == 0 else 2.2) * SS; t = -math.pi / 2 + k * math.pi / 5; st.append((x + math.cos(t) * r, y + math.sin(t) * r))
    a.d.polygon(st, fill=(255, 224, 72), outline=INK, width=round(.8 * SS))
    a.tree(3, 31, 3); a.tree(31, 3, 3); return a.out()

os.makedirs(os.path.join(ROOT, "owned"), exist_ok=True)
for name, fn in {"house_lv1": lv1, "house_lv2": lv2, "house_lv3": lv3, "house_tower": tower}.items():
    fn(rgb("c8553d")).save(os.path.join(ROOT, name + ".png"))
    for col in COLORS: fn(rgb(col)).save(os.path.join(ROOT, "owned", f"{name}_{col}.png"))
