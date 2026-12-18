"""Tách công trình góc + biểu tượng ô từ ảnh mẫu v3 (archive/board_v3_ref.png, 1344x756).
Xuất PNG phóng 2x vào client/assets/07_Board_V3 + manifest.json (gốc/tỉ lệ theo px ảnh mẫu)."""
import json, os
import cv2, numpy as np
from PIL import Image, ImageDraw, ImageFont
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, 'client/assets/07_Board_V3'); os.makedirs(OUT, exist_ok=True)
REF = np.array(Image.open(os.path.join(ROOT, 'archive/board_v3_ref.png')).convert('RGB'))
MAN = {}

def poly_mask(shape, pts, k=8):
    h, w = shape[:2]
    im = Image.new('L', (w * k, h * k)); ImageDraw.Draw(im).polygon([(x * k, y * k) for x, y in pts], fill=255)
    return np.array(im.resize((w, h), Image.BOX))

def pavement_bg(rgb):
    """Nền vỉa hè: be ấm, hoặc viên xi măng sáng."""
    r, g, b = [rgb[..., i].astype(int) for i in range(3)]
    beige = (r > 150) & (r - b > 18) & (r - b < 75) & (r - g > 3) & (r - g < 36) & (g - b > 8)
    cement = (r > 185) & (abs(r - g) < 9) & (r - b > 2) & (r - b < 22)
    return beige | cement

def cut(rgb, pts, strip_bg=True, zones=None):
    m = poly_mask(rgb.shape, pts)
    if strip_bg:
        bg = pavement_bg(rgb).astype(np.uint8)
        if zones is not None:
            z = np.zeros(bg.shape, np.uint8)
            for x0, y0, x1, y1 in zones: z[y0:y1, x0:x1] = 1
            bg &= z
        # chỉ bỏ nền nối với bên ngoài đa giác
        walk = ((bg > 0) | (m < 8)).astype(np.uint8)
        n, lab = cv2.connectedComponents(walk, connectivity=4)
        out = np.zeros_like(walk)
        for i in np.unique(lab[(m < 8)]):
            if i: out |= (lab == i).astype(np.uint8)
        a = np.where(out > 0, 0, m).astype(np.uint8)
        n, lab, st, _ = cv2.connectedComponentsWithStats((a > 60).astype(np.uint8), connectivity=8)
        for i in range(1, n):
            if st[i, 4] < 12: a[lab == i] = 0
        return a
    return m

def up2(rgb, a):
    """Phóng 2x, lan màu ra ngoài biên để không viền be."""
    solid = (a > 127).astype(np.uint8)
    fill = cv2.inpaint(rgb, ((solid == 0) & (cv2.dilate(solid, np.ones((5, 5))) > 0)).astype(np.uint8), 3, cv2.INPAINT_TELEA)
    im = Image.fromarray(fill).resize((rgb.shape[1] * 2, rgb.shape[0] * 2), Image.LANCZOS)
    al = Image.fromarray(cv2.GaussianBlur(np.where(solid, a, 0).astype(np.uint8), (0, 0), .5)).resize(im.size, Image.BICUBIC)
    al = al.point(lambda v: max(0, min(255, int((v - 90) * 2.6))))
    im.putalpha(al); return im

def font(sz, wd=85):
    f = ImageFont.truetype('C:/Windows/Fonts/bahnschrift.ttf', sz); f.set_variation_by_axes([700, wd]); return f

def sign(im, quad, text, bg, fg, border, size=(600, 90), pad=26):
    """In biển chữ phẳng rồi bẻ phối cảnh vào tứ giác quad (toạ độ ảnh 2x: TL,TR,BR,BL)."""
    W, H = size; s = Image.new('RGBA', size); d = ImageDraw.Draw(s)
    d.rounded_rectangle([0, 0, W - 1, H - 1], 14, fill=bg, outline=border, width=8)
    lines = text.split('\n'); sz = H
    while True:
        f = font(sz); bb = [d.textbbox((0, 0), t, font=f) for t in lines]
        if max(b[2] - b[0] for b in bb) < W - 2 * pad and sz * 1.02 * len(lines) < H - 10: break
        sz -= 1
    for i, t in enumerate(lines):
        d.text((W / 2, H * (i + .5) / len(lines)), t, font=f, fill=fg, anchor='mm')
    M = cv2.getPerspectiveTransform(np.float32([[0, 0], [W, 0], [W, H], [0, H]]), np.float32(quad) * 4)
    big = cv2.warpPerspective(np.array(s.convert('RGBa')), M, (im.width * 4, im.height * 4), flags=cv2.INTER_AREA)
    lay = Image.frombytes('RGBa', (im.width * 4, im.height * 4), big.tobytes()).resize(im.size, Image.BOX).convert('RGBA')
    im.alpha_composite(lay)

def save(name, im, ox, oy, extra=None):
    bb = im.getchannel('A').getbbox(); im = im.crop(bb)
    im.save(os.path.join(OUT, name + '.png'))
    MAN[name] = {'x': ox + bb[0] / 2, 'y': oy + bb[1] / 2, 'w': im.width / 2, 'h': im.height / 2, **(extra or {})}

# ---------------- Nhà tù (nối góc trái bị cụt) ----------------
X0, Y0, E = 0, 205, 70
src = REF[Y0:485, 0:290].copy(); h, w = src.shape[:2]
can = np.full((h, w + E, 3), (208, 190, 160), np.uint8); can[:, E:] = src
K = .5
ys, xs = np.mgrid[0:h, 0:E]; gx = xs - E; gy = ys + Y0
can[:, :E] = (150, 148, 146)
u = gy + .5 * gx                              # tường sau (hướng t): lặp đoạn x∈[0,18]
for (yy, xx) in np.argwhere((u > 305) & (u < 372)):
    x = xx - E; n = int(np.ceil(-x / 18)); sx = x + 18 * n; sy = yy + Y0 - 9 * n
    can[yy, xx] = REF[min(max(sy, 0), 755), sx]
v = gy - K * gx                               # tường trước (hướng s): lặp theo bước trụ 43.5
for (yy, xx) in np.argwhere((v > 343) & (v < 440)):
    x = xx - E; sx = x + 87; sy = yy + Y0 + 45
    can[yy, xx] = REF[min(sy, 755), sx]
LX, LY = -44, 378                              # đỉnh trái của bệ (mặt trên)
pil = REF[410:454, 119:139]; pa = poly_mask(pil.shape, [(1, 5), (9, 0), (17, 4), (17, 39), (9, 43), (2, 39)])
py, px = LY - 41 - Y0, LX + 4 + E
reg = can[py:py + 44, px:px + 20]; reg[:] = (reg * (1 - pa[..., None] / 255.) + pil * (pa[..., None] / 255.)).astype(np.uint8)
pts = [(LX, LY), (LX, LY - 30), (LX + 6, LY - 36), (0, 331), (18, 321), (18, 302), (38, 288), (60, 301), (60, 299), (117, 270), (114, 259), (117, 244), (139, 233),
       (139, 215), (160, 218), (160, 233), (144, 233), (166, 246), (169, 258), (166, 270), (161, 279), (184, 291), (204, 280), (225, 293), (223, 321), (233, 327), (261, 345), (263, 341), (268, 337), (277, 345), (276, 385), (177, 438), (177, 452), (128, 476), (LX, LY + 15)]
a = cut(can, [(x + E, y - Y0) for x, y in pts], zones=[(0, 0, w + E, 120)])
im = up2(can, a)
q = lambda P: [((x + E) * 2, (y - Y0) * 2) for x, y in P]
sign(im, q([(157, 376), (234, 338), (234, 356), (157, 394)]), 'NHÀ TÙ / THĂM NUÔI', '#33313a', '#ffd95e', '#8d8b93')
sign(im, q([(83, 321), (121.5, 301), (121.5, 310), (83, 330)]), 'THĂM NUÔI', '#f2efe4', '#25324a', '#4a4a50', (420, 100), 20)
# cờ đỏ sao vàng
d = ImageDraw.Draw(im); cx, cy = q([(150, 225)])[0]
d.ellipse([cx - 7, cy - 7, cx + 7, cy + 7], fill='#cf2418')
d.polygon([(cx + (7 if k % 2 == 0 else 2.8) * np.sin(k * np.pi / 5), cy - (7 if k % 2 == 0 else 2.8) * np.cos(k * np.pi / 5)) for k in range(10)], fill='#ffde00')
save('jail', im, -E, Y0, {'ax': 128, 'ay': 460})

# ---------------- Sân bay (nối đường băng bên phải) ----------------
X0, Y0, E = 1060, 150, 150
src = REF[Y0:490, X0:].copy(); h, w = src.shape[:2]
can = np.zeros((h, w + E, 3), np.uint8); can[:, :w] = src
apron = np.median(REF[325:333, 1265:1290].reshape(-1, 3), 0).astype(np.uint8)
can[:, w:] = apron
K = .507
for xx in range(w, w + E):
    x = xx + X0
    for yy in range(h):
        y = yy + Y0; v = y - K * x; ww = y + K * x
        if -423 < v < -384:
            n = int((x - 1344) // 27) + 1; can[yy, xx] = REF[int(round(y - 27 * K * n)), x - 27 * n]
        if 1077 < ww < 1108:
            n = int((x - 1344) // 16) + 1; can[yy, xx] = REF[min(755, int(round(y + 16 * K * n))), x - 16 * n]
ci = Image.fromarray(can); d = ImageDraw.Draw(ci)                        # vạch vàng chạy tiếp
L = lambda P: [(x - X0, y - Y0) for x, y in P]
d.line(L([(1342, 337), (1400, 308)]), fill=(203, 170, 75), width=2)
can = np.array(ci)
RX, RY = 1479, 330
pts = [(1072, 388), (1141, 354), (1141, 322), (1136, 309), (1088, 285), (1085, 257), (1147, 226), (1172, 238), (1172, 208), (1162, 190), (1163, 177), (1167, 166), (1172, 156), (1182, 152), (1196, 152),
       (1200, 172), (1204, 182), (1200, 204), (1193, 212), (1193, 224), (1233, 203), (RX, RY), (RX, RY + 13), (1218, 476), (1218, 464)]
a = cut(can, L(pts), zones=[(0, 0, 1233 - X0, 80)])
im = up2(can, a)
q = lambda P: [((x - X0) * 2, (y - Y0) * 2) for x, y in P]
sign(im, q([(1153, 323), (1229, 359), (1229, 377), (1153, 341)]), 'SÂN BAY QUỐC TẾ', '#1d3a6e', '#ffffff', '#c9d6ea')
save('airport', im, X0, Y0, {'ax': 1218, 'ay': 463})

# ---------------- Sân vận động ----------------
X0, Y0 = 490, 15
can = REF[Y0:215, X0:860].copy()
L = lambda P: [(x - X0, y - Y0) for x, y in P]
ring = [(672 + 109.5 * np.cos(t), 99 + 48 * np.sin(t)) for t in np.linspace(np.pi, 2 * np.pi, 40)]
low = [(672 + 109 * np.cos(t), 131 + 52 * np.sin(t)) for t in np.linspace(0, np.pi, 40)]
m = poly_mask(can.shape, L(ring + low))
tops = [[(558, 60), (561, 57), (575, 48), (577, 51), (577, 62), (569, 72), (569, 92), (564, 92), (564, 74), (560, 75)], [(599, 38), (618, 30), (620, 32), (620, 45), (612, 50), (612, 64), (607, 64), (607, 51), (601, 53)],
        [(649, 26), (693, 26), (693, 50), (686, 50), (686, 57), (658, 57), (658, 50), (649, 50)], [(723, 31), (725, 30), (743, 37), (743, 53), (736, 50), (736, 64), (731, 64), (731, 49), (723, 45)],
        [(766, 49), (768, 48), (783, 58), (783, 75), (779, 73), (779, 92), (774, 92), (774, 70), (766, 61)], [(585, 55), (597, 55), (597, 63), (589, 63), (589, 75), (585, 75)], [(633, 40), (645, 40), (645, 49), (637, 49), (637, 60), (633, 60)],
        [(701, 40), (713, 40), (713, 50), (705, 50), (705, 60), (701, 60)], [(749, 54), (761, 54), (761, 64), (753, 64), (753, 76), (749, 76)]]
for p in tops:
    # đèn pha màu vàng nhạt giống nền → giữ nguyên đa giác; còn lại bỏ nền be
    m = np.maximum(m, cut(can, L(p), strip_bg=p[0][0] not in (558, 599, 723, 766)))
im = up2(can, m)
q = lambda P: [((x - X0) * 2, (y - Y0) * 2) for x, y in P]
sign(im, q([(615, 136), (729, 136), (729, 167), (615, 167)]), 'SÂN VẬN ĐỘNG\nTRỐNG ĐỒNG', '#5a1a12', '#ffe9a0', '#e8b84a', (684, 186), 24)
save('stadium', im, X0, Y0, {'ax': 672, 'ay': 125})

def obj(name, pts, zones=None, bgfn=None):
    xs = [p[0] for p in pts]; ys = [p[1] for p in pts]; x0, y0 = int(min(xs)) - 4, int(min(ys)) - 4
    c = REF[y0:int(max(ys)) + 5, x0:int(max(xs)) + 5].copy()
    global pavement_bg; old = pavement_bg
    if bgfn: pavement_bg = bgfn
    a = cut(c, [(x - x0, y - y0) for x, y in pts]); pavement_bg = old
    save(name, up2(c, a), x0, y0)

grey = lambda c: pb(c) | ((np.ptp(c.astype(int), axis=2) < 16) & (c.mean(2) > 140))
pb = pavement_bg
obj('red_gate', [(514, 112), (520, 98), (552, 84), (557, 94), (559, 104), (548, 110), (540, 108), (532, 116), (528, 134), (514, 132)], bgfn=grey)
obj('tree', [(534, 118), (540, 107), (552, 106), (560, 118), (559, 128), (552, 132), (554, 141), (543, 141), (544, 130), (535, 126)], bgfn=grey)
obj('bus', [(785, 130), (788, 125), (826, 107), (841, 114), (841, 134), (803, 154), (786, 146)])

# ---------------- Biểu tượng ô (nền mặt ô màu nhạt) ----------------
ICONS = {
 12: [[(253,319),(259,306),(275,301),(285,308),(290,309),(296,321),(300,325),(299,329),(285,336),(254,321)]],
 15: [[(388,238),(396,230),(414,238),(416,243),(422,241),(433,246),(433,259),(419,268),(414,267),(404,258),(388,252)]],
 17: [[(470,190),(522,190),(522,224),(470,224)]],
 25: [[(914,246),(940,233),(951,240),(950,249),(954,253),(931,264),(913,258)]],
 28: [[(1044,311),(1057,304),(1062,306),(1074,297),(1088,306),(1087,325),(1078,331),(1068,327),(1067,332),(1057,338),(1044,329)]],
 33: [[(1000,475),(1006,467),(1018,459),(1030,466),(1031,480),(1019,488)], [(1034,467),(1042,463),(1054,464),(1058,471),(1057,487),(1038,494),(1029,489),(1029,478),(1039,476)]],
 36: [[(879,536),(883,523),(887,535),(888,546),(890,543),(894,530),(899,540),(908,535),(914,538),(922,553),(920,557),(897,567),(889,564),(879,558)]],
 38: [[(780,588),(790,580),(798,575),(805,582),(804,590),(812,588),(816,601),(808,607),(798,601),(790,600),(780,597)], [(818,583),(823,580),(831,580),(834,586),(832,602),(822,604),(819,598)]],
 2: [[(518,574),(570,574),(570,607),(518,607)]],
 4: [[(428,552),(432,542),(446,539),(452,548),(454,555),(447,561),(435,562),(427,557)], [(451,543),(454,530),(466,526),(475,531),(480,543),(472,550),(459,551),(452,547)]],
 5: [[(383,530),(393,521),(392,515),(402,508),(411,510),(426,522),(424,530),(408,540),(396,543),(384,536)]],
 7: [[(287,479),(292,470),(300,464),(312,469),(313,480),(318,485),(317,490),(306,494),(286,486)], [(314,464),(322,458),(339,467),(340,479),(326,486),(312,480)]],
}
ICONS['du'] = [ICONS[7][0]]   # riêng cây dù + bãi cát, cho các ô bãi biển
for i, polys in ICONS.items():
    al = [p for q in polys for p in q]
    x0, y0, x1, y1 = min(p[0] for p in al) - 3, min(p[1] for p in al) - 3, max(p[0] for p in al) + 4, max(p[1] for p in al) + 4
    c = REF[y0:y1, x0:x1].copy()
    a = np.zeros(c.shape[:2], np.uint8)
    for p in polys: a = np.maximum(a, poly_mask(c.shape, [(x - x0, y - y0) for x, y in p]))
    if i in (2, 17):   # dấu ?: chỉ lấy màu đỏ + viền đậm
        hsv = cv2.cvtColor(c, cv2.COLOR_RGB2HSV)
        red = ((c[..., 0].astype(int) - c[..., 1] > 55)).astype(np.uint8)
        a = np.where(cv2.dilate(red, np.ones((3, 3))) > 0, a, 0).astype(np.uint8)
    save('icon_%s' % i, up2(c, a), x0, y0)
json.dump(MAN, open(os.path.join(OUT, 'manifest.json'), 'w'), indent=1)
# tờ kiểm tra
S = Image.new('RGB', (1500, 1500), '#7fb0d0'); y = 0; x = 0; rowh = 0
for n in MAN:
    im = Image.open(os.path.join(OUT, n + '.png'))
    if x + im.width > 1500: x, y, rowh = 0, y + rowh + 6, 0
    S.paste(im, (x, y), im); x += im.width + 8; rowh = max(rowh, im.height)
S.save(os.path.join(ROOT, 'archive/ref13/sheet.png'))
