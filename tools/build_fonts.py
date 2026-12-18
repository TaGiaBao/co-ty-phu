"""Tạo phông đóng gói cho game (trình duyệt không có Bahnschrift / Segoe UI Emoji của Windows).
Nguồn (giấy phép OFL 1.1) đặt trong archive/fonts_dl:
  NotoColorEmoji.ttf          github.com/googlefonts/noto-emoji  2D/fonts/
  BarlowCondensed-Bold.ttf    github.com/google/fonts            ofl/barlowcondensed/
Chạy lại mỗi khi thêm biểu tượng mới: python -I -X utf8 tools/build_fonts.py"""
import glob, os, shutil
from fontTools import subset
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.ttLib import TTFont
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, 'archive', 'fonts_dl'); OUT = os.path.join(ROOT, 'client', 'assets', '08_Fonts')
os.makedirs(OUT, exist_ok=True)

text = ''.join(open(f, encoding='utf-8').read() for p in ('client/scripts/**/*.gd', 'server/src/**/*.ts') for f in glob.glob(os.path.join(ROOT, p), recursive=True))
used = {ord(c) for c in text if ord(c) >= 0x2000}
barlow = TTFont(os.path.join(SRC, 'BarlowCondensed-Bold.ttf')).getBestCmap().keys()

# --- biểu tượng màu: chỉ giữ hình game có dùng
font = TTFont(os.path.join(SRC, 'NotoColorEmoji.ttf'))
emoji = (used & font.getBestCmap().keys()) - barlow
opt = subset.Options(); opt.layout_features = ['*']; opt.notdef_outline = True
s = subset.Subsetter(opt); s.populate(unicodes=emoji | {0xFE0F}); s.subset(font)
font.save(os.path.join(OUT, 'emoji_subset.ttf'))

# --- ký hiệu không có trong hai phông trên: tự vẽ
def poly(*contours):
    pen = TTGlyphPen(None)
    for c in contours:
        pen.moveTo(c[0]); [pen.lineTo(p) for p in c[1:]]; pen.closePath()
    return pen.glyph()
rect = lambda x0, y0, x1, y1: [(x0, y0), (x0, y1), (x1, y1), (x1, y0)]
SYMBOLS = {
    0x2192: ('arrow', poly([(60, 300), (60, 400), (560, 400), (420, 540), (500, 610), (760, 350), (500, 90), (420, 160), (560, 300)]), 820),
    0x279C: ('heavyarrow', poly([(60, 260), (60, 440), (440, 440), (440, 620), (780, 350), (440, 80), (440, 260)]), 840),
    0x2630: ('menu', poly(rect(80, 90, 720, 190), rect(80, 300, 720, 400), rect(80, 510, 720, 610)), 800),
}
fb = FontBuilder(1000, isTTF=True)
fb.setupGlyphOrder(['.notdef'] + [v[0] for v in SYMBOLS.values()])
fb.setupCharacterMap({k: v[0] for k, v in SYMBOLS.items()})
fb.setupGlyf({'.notdef': poly(rect(80, 0, 420, 700)), **{v[0]: v[1] for v in SYMBOLS.values()}})
fb.setupHorizontalMetrics({'.notdef': (500, 80), **{v[0]: (v[2], 60) for v in SYMBOLS.values()}})
fb.setupHorizontalHeader(ascent=900, descent=-200); fb.setupOS2(sTypoAscender=900, sTypoDescender=-200, usWinAscent=900, usWinDescent=200)
fb.setupNameTable({'familyName': 'Co Ty Phu Symbols', 'styleName': 'Regular'}); fb.setupPost()
fb.save(os.path.join(OUT, 'symbols.ttf'))

shutil.copy(os.path.join(SRC, 'BarlowCondensed-Bold.ttf'), OUT)
for f in ('BarlowCondensed-OFL.txt', 'NotoColorEmoji-LICENSE.txt'): shutil.copy(os.path.join(SRC, f), OUT)
missing = used - emoji - barlow - SYMBOLS.keys() - {0xFE0F}
print('biểu tượng:', len(emoji), '| còn thiếu:', [hex(c) for c in missing])
assert not missing
