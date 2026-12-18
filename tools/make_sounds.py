"""Tổng hợp toàn bộ âm thanh của game bằng code (tự soạn, không dùng mẫu có sẵn).
Chạy: python tools/make_sounds.py → client/assets/09_Audio/*.ogg"""
import os
import numpy as np
import soundfile as sf
from scipy.signal import lfilter, butter, sosfilt, fftconvolve
SR = 44100
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'client', 'assets', '09_Audio'); os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(81)
N = lambda s: int(s * SR)
T = lambda s: np.arange(N(s)) / SR
hz = lambda m: 440.0 * 2 ** ((m - 69) / 12)

def env(n, a=.004, r=.05):
    e = np.ones(n); k, q = min(n, N(a)), min(n, N(r)); e[:k] *= np.linspace(0, 1, k); e[n - q:] *= np.linspace(1, 0, q); return e
def filt(x, kind, f, order=2): return sosfilt(butter(order, f, kind, fs=SR, output='sos'), x)
def noise(s): return rng.standard_normal(N(s))
def mix(length, *parts):
    """parts: (thời điểm, tín hiệu, âm lượng)"""
    o = np.zeros(N(length))
    for t, x, g in parts:
        i = N(t); m = min(len(x), len(o) - i)
        if m > 0: o[i:i + m] += x[:m] * g
    return o
def bell(f, s=.8, d=6.0, partials=((1, 1), (2.76, .45), (5.4, .2))):
    t = T(s); return sum(a * np.sin(2 * np.pi * f * k * t) * np.exp(-d * k ** .6 * t) for k, a in partials) * env(len(t), .002)
def pluck(f, s=1.6, bright=.6, damp=.996):
    """Dây gảy (Karplus–Strong)"""
    p = SR / f; k = int(p - .5); fr = p - .5 - k; n = N(s); x = np.zeros(n); b = rng.uniform(-1, 1, k)
    x[:k] = lfilter([bright], [1, bright - 1], b)
    a = np.zeros(k + 3); a[0] = 1; a[k] -= damp * .5 * (1 - fr); a[k + 1] -= damp * .5; a[k + 2] -= damp * .5 * fr
    return lfilter([1], a, x) * env(n, .001, .12)
def sweep(f0, f1, s, shape=1.0):
    t = T(s); f = f0 + (f1 - f0) * (t / s) ** shape; return np.sin(2 * np.pi * np.cumsum(f) / SR)
def knock(f, s=.07, d=70, n=.35):
    t = T(s); return (np.sin(2 * np.pi * f * t) + .5 * np.sin(2 * np.pi * f * 2.3 * t) + n * filt(noise(s), 'high', 1500)) * np.exp(-d * t) * env(len(t), .0005, .01)
def brass(f, s):
    t = T(s); vib = 1 + .004 * np.sin(2 * np.pi * 5.5 * t) * np.minimum(1, t / .25); ph = 2 * np.pi * np.cumsum(f * vib) / SR
    return filt(sum(np.sin(k * ph) / k for k in range(1, 9)), 'low', min(f * 5, 6000)) * env(len(t), .025, .09)
def room(x, s=.35, g=.16):
    ir = noise(s) * np.exp(-9 / s * .7 * T(s)); ir /= np.sqrt((ir ** 2).sum()); return np.concatenate([x, np.zeros(N(s))]) + g * fftconvolve(np.concatenate([x, np.zeros(N(s))]), ir)[:len(x) + N(s)]
def save(name, x, peak=.7, q=.35):
    x = x - x.mean(axis=0); x = x * (peak / np.abs(x).max())
    x = x.astype(np.float32)
    with sf.SoundFile(os.path.join(OUT, name + '.ogg'), 'w', SR, 1 if x.ndim == 1 else 2, format='OGG', subtype='VORBIS', compression_level=1 - q) as f:
        for i in range(0, len(x), 4096): f.write(x[i:i + 4096])   # ghi từng khúc: libsndfile tràn bộ nhớ khi ghi Vorbis dài một lần

def make_sfx():
    save('click', mix(.09, (0, knock(920, .06, 95, .2), 1), (.012, knock(1400, .04, 120, .1), .5)), .42)
    # xúc xắc: lắc trong bát rồi rơi đúng lúc hình chạm bàn (~0.82s)
    p = [(t, knock(rng.uniform(1500, 2700), .05, 110, .7), rng.uniform(.25, .5)) for t in np.sort(rng.uniform(0, .52, 15))]
    for t, g in ((.74, 1), (.79, .8), (.87, .6), (.93, .42), (1.0, .28), (1.05, .18)): p += [(t, knock(rng.uniform(900, 1300), .09, 60, .5), g), (t, knock(210, .1, 45, .1), g * .6)]
    save('dice', room(mix(1.2, *p), .18, .12), .75)
    t = T(.13); save('hop', sweep(330, 620, .13, .6) * np.exp(-16 * t) * env(len(t), .003, .03) + .5 * mix(.13, (0, knock(240, .06, 70, .2), 1)), .45)
    save('gain', room(mix(.7, *[(i * .07, bell(hz(m), .5, 9), .8) for i, m in enumerate((84, 88, 91, 96))]), .25), .5)
    save('loss', room(mix(.6, (0, bell(hz(76), .35, 11), .8), (.1, bell(hz(71), .35, 10), .8), (.2, bell(hz(66), .4, 9), .9)), .2), .48)
    save('buy', room(mix(.95, (0, knock(180, .12, 35, .6), 1), (.03, filt(noise(.06), 'high', 3000) * env(N(.06)), .25), (.14, bell(hz(88), .7, 5), .7), (.2, bell(hz(93), .7, 5), .7)), .3), .6)
    save('build', room(mix(.85, *[(x, knock(f, .12, 42, .9), g) for x, f, g in ((0, 420, .8), (.16, 440, .9), (.32, 470, 1))], (.46, pluck(hz(72), .4), .7), (.52, pluck(hz(79), .4), .8)), .22), .62)
    sw = filt(noise(.28), 'band', (900, 5200)) * np.sin(np.pi * T(.28) / .28) ** 2; save('card', mix(.42, (0, sw, 1), (.24, knock(700, .08, 70, .5), 1.1)), .45)
    save('chance', room(mix(.9, *[(i * .055, bell(hz(m), .6, 6), .7) for i, m in enumerate((79, 81, 84, 86, 89, 91))]), .35, .22), .5)
    th = filt(noise(1.9), 'low', 170, 3) * np.exp(-2.1 * T(1.9)) * (1 + .6 * np.sin(2 * np.pi * 3.1 * T(1.9))) * env(N(1.9), .01, .4); cr = filt(noise(.22), 'band', (600, 5000)) * np.exp(-22 * T(.22))
    save('thunder', mix(1.9, (0, cr / np.abs(cr).max(), .55), (.04, th / np.abs(th).max(), 1)), .7)
    sl = sum(np.sin(2 * np.pi * f * T(.9)) * np.exp(-d * T(.9)) for f, d in ((311, 7), (487, 8), (829, 10), (1370, 13), (2210, 18)))
    save('jail', room(mix(1.5, (0, sl + 1.5 * np.pad(knock(120, .15, 25, .8), (0, len(sl) - N(.15))), 1), (.3, sl, .55), (.62, knock(95, .2, 18, .3), 1.6)), .4, .25), .68)
    save('bankrupt', room(mix(2.0, *[(x, brass(hz(m), s) * g, .5) for x, m, s, g in ((0, 67, .34, 1), (.36, 66, .34, 1), (.72, 65, .34, 1), (1.08, 64, .85, 1), (1.08, 52, .85, .8))]), .35, .2), .6)
    save('takeover', room(mix(1.1, (0, sweep(180, 900, .24, 1.6) * env(N(.24), .01, .03), .35), (.22, knock(110, .25, 16, .7), 1.4), *[(.26, brass(hz(m), .6), .3) for m in (60, 63, 67, 72)]), .3, .2), .65)
    fan = [(0, 67, .14), (.15, 67, .14), (.3, 67, .14), (.45, 72, .4), (.87, 69, .14), (1.02, 72, .14), (1.17, 76, .85)]
    save('landmark', room(mix(2.3, *[(x, brass(hz(m), s), .5) for x, m, s in fan], *[(1.17, brass(hz(m), .85), .24) for m in (60, 64, 67)], *[(x, knock(85, .25, 16, .2), .9) for x in (0, .45, 1.17)], (1.17, filt(noise(.9), 'high', 5000) * np.exp(-5 * T(.9)), .1)), .4, .2), .7)
    drum = lambda f, g=1: knock(f, .22, 20, .25) * g
    save('festival', room(mix(1.8, *[(x, drum(f), g) for x, f, g in ((0, 130, 1), (.18, 190, .6), (.27, 190, .6), (.36, 130, 1), (.54, 190, .7), (.72, 130, 1), (.81, 190, .6), (.9, 190, .6), (1.08, 130, 1.1))], *[(i * .18, pluck(hz(m), .5), .6) for i, m in enumerate((72, 74, 77, 79, 81, 84, 86))]), .35, .2), .66)
    tt = T(1.5); save('plane', filt(noise(1.5), 'band', (250, 2600)) * np.sin(np.pi * tt / 1.5) ** 1.6 + .25 * sweep(160, 420, 1.5) * np.sin(np.pi * tt / 1.5) ** 2, .5)
    save('turn', room(mix(.75, (0, pluck(hz(77), .6), .9), (.11, pluck(hz(84), .6), 1)), .3, .2), .55)
    b = sum(np.sin(2 * np.pi * 155 * k * T(.12)) / k for k in (1, 3, 5)) * env(N(.12), .005, .03); save('error', mix(.3, (0, b, 1), (.15, b, 1)), .34)
    win = [(0, 65, .18), (.2, 69, .18), (.4, 72, .18), (.6, 77, .5), (1.15, 74, .18), (1.35, 77, .18), (1.55, 81, 1.3)]
    save('win', room(mix(3.4, *[(x, brass(hz(m), s), .5) for x, m, s in win], *[(1.55, brass(hz(m), 1.3), .22) for m in (57, 60, 65, 69)], *[(1.6 + i * .09, bell(hz(m), .9, 4), .3) for i, m in enumerate((77, 81, 84, 89, 93, 96, 101))], *[(x, knock(85, .3, 14, .2), .9) for x in (0, .6, 1.55)]), .5, .22), .7)

def fold(x, n):
    """Gập phần đuôi vang vào đầu để lặp liền mạch"""
    o = x[:n].copy(); tail = x[n:]; o[:len(tail)] += tail; return o

def make_rain():
    n, f = N(7), N(1); x = noise(8); x = filt(x, 'band', (500, 9000)) * .5 + filt(noise(8), 'low', 400) * .25
    for k in rng.integers(0, N(7.9), 260): d = knock(rng.uniform(1800, 4200), .025, 190, .4) * rng.uniform(.4, 1.6); x[k:k + len(d)] += d
    w = np.linspace(0, 1, f); o = x[:n].copy(); o[:f] = x[:f] * np.sqrt(w) + x[n:n + f] * np.sqrt(1 - w); save('rain', o, .5, .2)

def make_music():
    """Giai điệu tự soạn, thang ngũ cung Fa (F G A C D), 84 nhịp/phút, 16 ô nhịp, lặp liền mạch"""
    e = 60 / 84 / 2; G4, A4, C5, D5, F5, F4, D4 = 67, 69, 72, 74, 77, 65, 62
    mel = [[(G4, 2), (A4, 1), (C5, 1), (D5, 2), (C5, 2)], [(A4, 3), (G4, 1), (F4, 2), (G4, 2)], [(D4, 2), (F4, 1), (G4, 1), (A4, 2), (G4, 1), (F4, 1)], [(G4, 6), (0, 2)],
           [(C5, 2), (D5, 1), (F5, 1), (D5, 2), (C5, 1), (A4, 1)], [(G4, 2), (A4, 2), (C5, 3), (A4, 1)], [(F4, 2), (G4, 1), (A4, 1), (G4, 1), (F4, 1), (D4, 2)], [(F4, 6), (0, 2)],
           [(A4, 1), (C5, 1), (D5, 2), (F5, 2), (D5, 2)], [(C5, 3), (D5, 1), (C5, 1), (A4, 1), (G4, 2)], [(A4, 2), (G4, 1), (F4, 1), (D4, 2), (F4, 2)], [(G4, 4), (A4, 2), (C5, 2)],
           [(D5, 2), (C5, 1), (A4, 1), (C5, 2), (G4, 2)], [(A4, 3), (G4, 1), (F4, 1), (G4, 1), (A4, 2)], [(G4, 1), (F4, 1), (D4, 2), (F4, 1), (G4, 1), (A4, 1), (G4, 1)], [(F4, 6), (0, 2)]]
    root = [41, 41, 38, 36, 41, 36, 38, 41, 38, 41, 38, 36, 38, 41, 36, 41]
    n = N(len(mel) * 8 * e); L = np.zeros(n + N(4)); R = L.copy()
    def put(t, x, g, pan=0.0):
        i = N(t); L[i:i + len(x)] += x * g * np.sqrt((1 - pan) / 2); R[i:i + len(x)] += x * g * np.sqrt((1 + pan) / 2)
    for b, bar in enumerate(mel):
        t = b * 8 * e
        for m, d in bar:
            if m:
                put(t, pluck(hz(m), min(2.2, d * e + 1.1), .55, .9965), .62, .08)
                if d >= 3: put(t + e * 1.0, pluck(hz(m + 12), .8, .4, .992), .13, .3)   # láy quãng tám
            t += d * e
        t = b * 8 * e; r = root[b]; bt = T(1.5)
        put(t, (np.sin(2 * np.pi * hz(r) * bt) + .25 * np.sin(4 * np.pi * hz(r) * bt)) * np.exp(-2 * bt) * env(len(bt), .012, .2), .34)
        put(t + 5 * e, (np.sin(2 * np.pi * hz(r + 7) * bt)) * np.exp(-2.8 * bt) * env(len(bt), .012, .2), .2)
        for k, iv in enumerate((12, 19, 24, 19, 12, 19, 24, 19)): put(t + k * e, pluck(hz(r + iv), .9, .3, .99), .15 if k else .19, -.45 if k % 2 else .45)
        for k in (2, 6): put(t + k * e, knock(780, .07, 80, .1), .07, .2)
        for k in range(8): put(t + k * e, filt(noise(.05), 'high', 6500) * np.exp(-75 * T(.05)), .012 if k % 2 else .006, -.2)
    out = []
    for ch in (L, R):
        ir = noise(1.1) * np.exp(-5.5 * T(1.1)); ir = filt(ir, 'low', 4200); ir /= np.sqrt((ir ** 2).sum()); out.append(fold(ch + .2 * fftconvolve(ch, ir)[:len(ch)], n))
    save('music', np.stack(out, 1), .62, .25)

if __name__ == '__main__':
    make_sfx(); make_rain(); make_music()
    for f in sorted(os.listdir(OUT)):
        if f.endswith('.ogg'):
            x, sr = sf.read(os.path.join(OUT, f)); m = x if x.ndim == 1 else x.mean(1); seam = abs(m[0] - m[-1])
            print('%-14s %5.2fs dinh %.2f rms %.3f moi noi %.3f %4dKB' % (f, len(m) / sr, np.abs(x).max(), np.sqrt((m ** 2).mean()), seam, os.path.getsize(os.path.join(OUT, f)) // 1024))
