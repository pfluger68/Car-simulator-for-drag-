"""Texturas propias que repiten sin costura: color, normal y rugosidad.  python texturas.py"""
import os, numpy as np
from PIL import Image
from scipy.spatial import cKDTree
from scipy.ndimage import gaussian_filter, map_coordinates
N = 1024; OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'texturas'); R = np.random.default_rng(7)
fx = np.fft.fftfreq(N)[:, None] * N; fy = np.fft.fftfreq(N)[None] * N; FR = np.hypot(fx, fy)
def n01(a): a = a - a.min(); return a / a.max()
def fbm(lo, hi, p=1.0, ax=(1, 1)):
    f = np.hypot(fx * ax[0], fy * ax[1]); w = np.where((f >= lo) & (f <= hi), np.maximum(f, 1) ** -(p + 1), 0); a = np.fft.ifft2(np.fft.fft2(R.normal(size=(N, N))) * w).real; return a / a.std()
def st(a, lo, hi): t = np.clip((a - lo) / (hi - lo), 0, 1); return t * t * (3 - 2 * t)
Yg, Xg = np.mgrid[0:N, 0:N]
def cells(n, warp=0, seed_pts=None):
    p = R.uniform(0, N, (n, 2)) if seed_pts is None else seed_pts; q = np.c_[Yg.ravel(), Xg.ravel()].astype(float)
    if warp: q = (q + np.c_[fbm(4, 40, 1).ravel(), fbm(4, 40, 1).ravel()] * warp) % N
    d, i = cKDTree(p, boxsize=N).query(q, k=2, workers=-1); return d[:, 0].reshape(N, N), d[:, 1].reshape(N, N), i[:, 0].reshape(N, N)
def blur(a, s): return gaussian_filter(a, s, mode='wrap')
def mix(a, b, t): return a + (b - a) * t[..., None]
C = lambda h: np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)])
def save(name, col, h, rough, k):
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * k; gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * k; n = np.dstack([-gx, gy, np.ones_like(h)]); n /= np.linalg.norm(n, axis=2, keepdims=True)
    f = lambda a: Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype('u1'))
    f(col).save(f'{OUT}/{name}_c.webp', quality=92); f(n * .5 + .5).save(f'{OUT}/{name}_n.webp', quality=95); f(rough).save(f'{OUT}/{name}_r.webp', quality=90)

def hormigon():
    big, mid, fine = fbm(1, 8, 1.2), fbm(6, 60, .8), fbm(80, 500, .1); h = .3 * mid + .25 * fine; d, d2, _ = cells(9, 26); cr = (1 - st(d2 - d, .3, 2.0)) * st(big, .1, .9); pits = st(fbm(60, 300, .3), 2.3, 3.0)
    col = mix(np.full((N, N, 3), C('8d8a84')), C('6d6a64'), st(big, -1, 1.6) * .7); col *= (1 + .045 * mid + .035 * fine)[..., None]; oil = st(fbm(1, 14, 1.4), 1.0, 1.9); col = mix(col, C('2f2c29'), oil * .62); col = mix(col, C('35322e'), np.maximum(cr * .8, pits * .5))
    save('hormigon', col, h - 5 * cr - 3 * pits, .60 + .10 * st(mid, -1, 1.5) - .26 * oil + .05 * fine, .35)
def asfalto():
    d, d2, i = cells(9000); r = R.uniform(0, 1, 9000)[i]; dome = 1 - st(d, 0, 6); e = st(d2 - d, .4, 2.2); big = fbm(1, 10, 1.2); fine = fbm(100, 500, 0)
    col = np.full((N, N, 3), C('4a4a4a')) * (.62 + .62 * r * e + .06 * big + .07 * fine)[..., None]; col = mix(col, C('97938a'), (r > .93) * e * .7); col = mix(col, C('1f1f1f'), (1 - e) * .6); save('asfalto', col, 2.2 * dome * e + .3 * fine, .92 - .10 * e * r, .55)
def ripio():
    P = np.zeros((N, N)); col = np.full((N, N, 3), C('8d6f4c')); big = fbm(1, 9, 1.2); fine = fbm(60, 500, .3); col *= (1 + .10 * big + .09 * fine)[..., None]; H = .5 * fine + 1.2 * fbm(6, 60, 1)
    for n, rr, k in ((5000, 7, .75), (900, 17, .6)):
        d, d2, i = cells(n, 3); s = R.uniform(.35, 1, n)[i]; on = (R.uniform(0, 1, n) < k)[i]; m = st(s * rr - d, 0, 2.5) * on * st(d2 - d, 0, 2); hue = R.uniform(0, 1, n)[i]; c = mix(np.full((N, N, 3), C('a08a6c')), C('6d655c'), hue) * (.75 + .5 * R.uniform(0, 1, n)[i])[..., None]
        sh = blur(m, 3); col = col * (1 - .35 * (sh * (1 - m)))[..., None]; col = mix(col, 0, m * 0) * (1 - m)[..., None] + c * (1 + .08 * fine)[..., None] * m[..., None]; H = H * (1 - m) + m * (3 + rr * .35 * np.sqrt(np.clip(1 - (d / (rr + 1)) ** 2, 0, 1)))
    save('ripio', col, H, .93 - .06 * st(H, 2, 6), .42)
def oxido():
    a, b, c = fbm(2, 30, 1), fbm(20, 200, .6), fbm(120, 500, 0); d, d2, _ = cells(1500, 14); bl = 1 - st(d, 0, 14); col = mix(np.full((N, N, 3), C('6b3216')), C('a4551f'), st(a + .5 * b, -.6, 1.6)); col = mix(col, C('2f1a10'), st(b - .4 * a, .5, 1.9) * .85); col = mix(col, C('c87a35'), st(c + b, 1.5, 2.8) * .55); col *= (1 + .10 * c)[..., None]
    save('oxido', col, .9 * b + .5 * c + 1.6 * bl, .90 + .05 * c, .55)
    m = .52 * n01(fbm(2, 14, 1.0)) + .34 * n01(fbm(10, 90, .8)) + .14 * n01(fbm(80, 400, .3)); o = m.argsort(axis=None).argsort().reshape(N, N) / N ** 2  # parejo: el umbral es la superficie oxidada
    g = fbm(1, 7, 1.4); g = g.argsort(axis=None).argsort().reshape(N, N) / N ** 2; sc = np.zeros((N, N))
    for _ in range(260):  # rayones
        x, y, an, L_ = R.uniform(0, N), R.uniform(0, N), R.normal(.1, .35), R.uniform(30, 260); t = np.arange(0, L_, .5); w = R.uniform(.3, 1); xs = (x + np.cos(an) * t + 6 * np.sin(t / 50)) % N; ys = (y + np.sin(an) * t) % N; sc[ys.astype(int), xs.astype(int)] = w
    Image.fromarray((np.dstack([o, g, np.clip(blur(sc, .8) * 2.4, 0, 1)]) * 255).astype('u1')).save(f'{OUT}/mascara.webp', lossless=True)
def revoque():
    a, b = fbm(1, 10, 1.2), fbm(30, 400, .5); col = np.full((N, N, 3), .82) * (1 + .035 * a + .02 * b)[..., None]; st_ = st(fbm(1, 40, 1, (.25, 2)), 1.0, 2.6); col = mix(col, C('8a8272'), st_ * .25); save('revoque', col, .5 * b + .7 * a, .88 + .03 * b, .30)
def ladrillo():
    rows, cols = 16, 8; h, w = N / rows, N / cols; r = (Yg // h).astype(int); xo = (Xg + (r % 2) * w / 2) % N; c = (xo // w).astype(int); a, b = fbm(3, 40, .9), fbm(40, 500, .4); ex = np.minimum(xo % w, w - xo % w) + 1.3 * a; ey = np.minimum(Yg % h, h - Yg % h) + 1.3 * a; m = st(np.minimum(ex, ey), 2.5, 6); id_ = R.uniform(0, 1, (rows, cols)); v = id_[r, c]; v2 = R.uniform(0, 1, (rows, cols))[r, c]
    col = mix(np.full((N, N, 3), C('8f4630')), C('b06a48'), v) * (.80 + .35 * v2 + .07 * a + .08 * b)[..., None]; col = mix(np.full((N, N, 3), C('9b958a')) * (1 + .07 * b)[..., None], col, 0 * m) if False else np.full((N, N, 3), C('9b958a')) * (1 + .07 * b)[..., None] * (1 - m)[..., None] + col * m[..., None]; save('ladrillo', col, 6 * m + .6 * b, .92 - .05 * m, .30)
def madera():
    g = fbm(1, 300, .8, (1, .05)); f = fbm(20, 500, .2, (1, .04)); w = fbm(1, 6, 1.4, (1, .3)); ring = .5 + .5 * np.sin((Yg / N * 2 * np.pi * 9) + 2.2 * w); col = mix(np.full((N, N, 3), C('8a6440')), C('5a3b22'), st(.6 * ring + .25 * g, .1, 1.1)); col *= (1 + .08 * f)[..., None]; pl = np.minimum(Yg % 256, 256 - Yg % 256); m = st(pl, 1, 4); col *= (.35 + .65 * m)[..., None]; oil = st(fbm(1, 18, 1.2), 1.2, 2.2); col = mix(col, C('2a1d13'), oil * .6); save('madera', col, .5 * f + 3 * m, .74 - .15 * oil + .05 * g, .3)
def pasto():
    a, b, c = fbm(2, 16, 1), fbm(30, 200, .4), fbm(150, 512, -.2); col = mix(np.full((N, N, 3), C('5d6b34')), C('8b8248'), st(a + .4 * b, -.4, 1.8)); col = mix(col, C('3a4a22'), st(b, .3, 1.8) * .7); col *= (1 + .16 * c)[..., None]; save('pasto', col, 1.2 * c + 1.2 * b, .95 + 0 * a, .5)
def metal():
    f, g = fbm(8, 512, .0, (.03, 1)), fbm(1, 30, 1); save('metal', np.full((N, N, 3), .80) * (1 + .03 * f + .04 * g)[..., None], .3 * f, .34 + .05 * f + .07 * g, .15)
def goma():
    c, a = fbm(60, 512, .1), fbm(2, 30, 1); save('goma', np.full((N, N, 3), .085) * (1 + .15 * a + .12 * c)[..., None], .6 * c, .86 + .05 * a, .4)
def fundicion():  # piel de arena de las piezas coladas
    a, b, c = fbm(60, 300, .2), fbm(12, 90, .7), fbm(200, 512, -.2); d, d2, _ = cells(5200, 5); gr = 1 - st(d, 0, 8); pits = st(fbm(40, 200, .3), 2.0, 2.9); save('fundicion', np.full((N, N, 3), .5) * (1 + .10 * b + .10 * a)[..., None], .55 * a + .5 * b + 1.3 * gr + .35 * c - 2.2 * pits, .7 + .05 * a, .45)
def nubes():
    a = fbm(2, 400, 1.25); a = a.argsort(axis=None).argsort().reshape(N, N) / N ** 2; Image.fromarray((a * 255).astype('u1')).save(f'{OUT}/nubes.webp', quality=95)
def hojas():  # ramita con hojas, recortada por transparencia
    M = 512; img = np.zeros((M, M, 4)); yy, xx = np.mgrid[0:M, 0:M].astype(float); img[..., :3] = C('56652f')
    for k in range(430):
        t = k / 430; r = (1 - t) ** .75 * 212 * R.uniform(.55, 1.05); a = R.uniform(0, 2 * np.pi); cx, cy = M / 2 + r * np.cos(a), M / 2 + r * np.sin(a); th = a + R.normal(0, .7); L_, W_ = R.uniform(13, 24), R.uniform(5, 9)
        u = (xx - cx) * np.cos(th) + (yy - cy) * np.sin(th); v = -(xx - cx) * np.sin(th) + (yy - cy) * np.cos(th); q = np.abs(v) / W_ - np.clip(1 - (u / L_) ** 2, 0, 1); m = np.clip(.5 - q * 5, 0, 1) * (np.abs(u) < L_)
        c = np.array(C('6f7d3c')) * R.uniform(.55, 1.25) * np.array([R.uniform(.85, 1.2), 1, R.uniform(.7, 1.1)]); sh = 1 - .30 * np.exp(-(v / 1.2) ** 2) + .12 * np.sign(v)
        img[..., :3] = img[..., :3] * (1 - m[..., None]) + c * sh[..., None] * m[..., None]; img[..., 3] = np.maximum(img[..., 3], m)
    Image.fromarray((np.clip(img, 0, 1) * 255).astype('u1'), 'RGBA').save(f'{OUT}/hojas.webp', lossless=True, exact=True)
import sys
TODAS = (hormigon, asfalto, ripio, oxido, revoque, ladrillo, madera, pasto, metal, goma, fundicion, nubes, hojas)
for f in TODAS:
    if len(sys.argv) < 2 or f.__name__ in sys.argv: f(); print(f.__name__, flush=True)
