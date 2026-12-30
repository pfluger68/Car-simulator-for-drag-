"""Carrocerías originales, a partir de las proporciones de data/cars.json y un estilo por modelo.

La chapa es una banda que rodea al auto (trompa, laterales y cola) más una tapa
superior. Las dos son superficies suaves, y los paneles, ópticas, parrilla y
pasarruedas se recortan sobre ellas con bordes exactos. Frente = +Z, izquierda = +X.
"""
import numpy as np
from scipy.interpolate import PchipInterpolator, CubicSpline
from malla import *

GAP = 0.0042
E_ = 0.055  # ancho de la franja entre el hombro y capot, baúl o cabina
G = 0.045   # paso de la grilla

STYLE = {  # moderno: ópticas y paragolpes integrados. clasico: cromados y faros redondos
    'tero':      dict(kind='clasico', front='redondo', llanta='chapa', rc=.13, crease=.8),
    'nandu':     dict(kind='clasico', front='doble', llanta='chapa', rc=.10, crease=1.0),
    'carancho':  dict(kind='moderno', front='musculo', llanta='multi', rc=.30, crease=1.0, flare=1.3, cola='barras', splitter=1, aleron=1, domo=1),
    'churrinche':dict(kind='clasico', front='doble', llanta='chapa', rc=.12, crease=.9, pickup=1),
    'benteveo':  dict(kind='clasico', front='redondo', llanta='chapa', rc=.12, crease=.6),
    'aguilucho': dict(kind='clasico', front='doble', llanta='estrella', rc=.14, crease=1.2, flare=1.1, domo=1),
    'condor':    dict(kind='clasico', front='redondo', llanta='rayos', rc=.26, crease=.3, flare=1.5),
    'ciervo':    dict(kind='clasico', front='doble', llanta='plato', rc=.10, crease=1.1),
    'huemul':    dict(kind='moderno', front='fino', llanta='doble', rc=.34, crease=.7, flare=1.4, cola='tira', splitter=1),
    'picaflor':  dict(kind='moderno', front='compacto', llanta='chapa', rc=.30, crease=.7, cola='alta'),
    'hornero':   dict(kind='clasico', front='redondo', llanta='chapa', rc=.12, crease=.4, furgon=1),
    'calandria': dict(kind='moderno', front='compacto', llanta='multi', rc=.30, crease=1.1, cola='envolvente'),
    'zorzal':    dict(kind='clasico', front='doble', llanta='estrella', rc=.15, crease=1.0, flare=1.0),
    'bagual':    dict(kind='clasico', front='doble', llanta='estrella', rc=.12, crease=1.3, flare=1.0, domo=1),
    'yaguarete': dict(kind='clasico', front='redondo', llanta='rayos', rc=.28, crease=.3, flare=1.6),
    'puma':      dict(kind='moderno', front='fino', llanta='doble', rc=.34, crease=1.0, flare=1.6, cola='tira', splitter=1, aleron=1),
    # --- Inspirados en Asia ---
    'chimango':  dict(kind='clasico', era=80, cola='banda', front='escamoteable', llanta='estrella', rc=.10, crease=1.3, flare=.6),
    'tordo':     dict(kind='clasico', era=80, cola='banda', front='escamoteable', llanta='estrella', rc=.10, crease=1.3, flare=.5, toma=1, lama=1, aleron=1),
    'cardenal':  dict(kind='clasico', era=80, front='rect', llanta='chapa', rc=.09, crease=1.1, flare=1.0, techo=1),
    'halcon':    dict(kind='clasico', era=80, cola='banda', front='rect', llanta='multi', rc=.09, crease=1.4, flare=1.5, aleron=2),
    'martineta': dict(kind='moderno', front='oval', llanta='multi', rc=.30, crease=.8, flare=1.3, cola='envolvente', aleron=2, domo=1),
    'gavilan':   dict(kind='moderno', front='oval', llanta='doble', rc=.40, crease=.3, flare=1.9, cola='alta', aleron=2),
    'golondrina':dict(kind='moderno', front='oval', llanta='rayos', rc=.38, crease=.2, flare=1.1, cola='envolvente'),
    'quirquincho':dict(kind='moderno', front='led', llanta='doble', rc=.32, crease=1.5, flare=1.9, cola='barras', splitter=1, aleron=1),
    # --- Inspirados en Europa ---
    'cascarudo': dict(kind='clasico', front='redondo', llanta='plato', rc=.42, crease=0, flare=2.4, panza=1),
    'tatu':      dict(kind='clasico', front='redondo', llanta='chapa', rc=.07, crease=.5, flare=.5, alto=.17, vestido=1, recto=1, cuadrado=1, negro=1),
    'ratona':    dict(kind='clasico', front='redondo', llanta='plato', rc=.30, crease=.1, flare=1.0, panza=.6),
    'garza':     dict(kind='clasico', front='redondo', llanta='rayos', rc=.30, crease=.2, flare=2.0, domo=1),
    'lobizon':   dict(kind='clasico', era=80, cola='banda', front='escamoteable', llanta='doble', rc=.14, crease=1.0, flare=1.7, toma=1, lama=1, aleron=2),
    'huron':     dict(kind='clasico', era=80, front='rect', llanta='multi', rc=.12, crease=1.0, flare=1.1, techo=1),
    'coipo':     dict(kind='moderno', front='led', llanta='multi', rc=.32, crease=1.2, flare=1.2, cola='tira', alto=.09, vestido=1, techo=1),
    'aguara':    dict(kind='moderno', front='led', llanta='doble', rc=.36, crease=1.6, flare=2.0, cola='tira', splitter=1, toma=1, lama=1, aleron=1),
    # --- Inspirados en Norteamérica ---
    'potrillo':  dict(kind='clasico', front='redondo', llanta='estrella', rc=.10, crease=1.3, flare=1.0, domo=1, toma=.6),
    'chaja':     dict(kind='clasico', front='doble', llanta='plato', rc=.12, crease=1.2, flare=.6, aletas=1),
    'nacurutu':  dict(kind='moderno', front='musculo', llanta='multi', rc=.24, crease=1.5, flare=1.9, cola='tira', splitter=1, domo=1, aleron=1),
    'tobiano':   dict(kind='moderno', front='musculo', llanta='multi', rc=.18, crease=1.0, flare=1.2, cola='alta', alto=.14, pickup=1, vestido=1),
}

import json as _j, os as _o
_f = _o.path.join(_o.path.dirname(_o.path.abspath(__file__)), 'flota.json')
if _o.path.exists(_f): STYLE.update(_j.load(open(_f)))  # segunda tanda, ver flota.py
from rasgos import RASGOS
for _k, _v in RASGOS.items(): STYLE[_k].update({a: b for a, b in _v.items() if not a.startswith('b.')})  # lo que distingue a cada uno

sm = lambda x, a, b: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
bump = lambda x, c, w: np.exp(-((x - c) / w) ** 2)

class Body:
    def __init__(s, id, c):
        s.id, s.c, s.st = id, c, STYLE[id]; b = s.b = c['body']; s.mod = s.st['kind'] == 'moderno'
        s.L, s.W, s.R = b['length'], b['width'] / 2, c['wheel_r']; s.fz = s.L / 2 - b['front_axle']; s.rz = s.fz - c['wheelbase']
        s.up = s.st.get('alto', 0); s.Ra = s.R + (.034 if s.mod else .046) + s.up * .22; s.Rf = c.get('wheel_f', s.R); s.Raf = s.Ra - (s.R - s.Rf); s.flare = s.st.get('flare', .7); s.cr = s.st['crease']
        s.Z = lambda u: s.L / 2 - u * s.L
        s.outline(); s.top(); s.band(); s.cabin(); s.grids()

    # --- Planta ---
    def outline(s):
        L, W, rc = s.L, s.W, s.st['rc']; bowf, bowr = (.13, .10) if s.mod else (.05, .04)
        wf, wr = (.93, .945) if s.mod else (.95, .955)
        cp = [(-.3, L/2 + .012), (0, L/2), (W*.55, L/2 - bowf*.32), (W*wf - rc, L/2 - bowf), (W*wf, L/2 - bowf - rc*1.05), (W*.985, L/2 - bowf - rc - .30), (W, .25*L), (W, 0), (W*.995, -.25*L),
              (W*.975, -L/2 + bowr + rc + .25), (W*wr, -L/2 + bowr + rc*1.05), (W*wr - rc, -L/2 + bowr), (W*.55, -L/2 + bowr*.32), (0, -L/2), (-.3, -L/2 - .012)]
        if s.mod or rc > .2:  # esquinas amplias: un solo punto de control
            k = 1.0 if s.mod else .7
            cp[3:6] = [(W*.80, L/2 - bowf*1.0), (W*wf, L/2 - bowf - .24*k), (W*.988, L/2 - bowf - .24*k - .42)]
            cp[9:12] = [(W*.98, -L/2 + bowr + .62), (W*(wr+.012), -L/2 + bowr + .22*k), (W*.80, -L/2 + bowr*.95)]
        p = np.array(cp)
        for _ in range(5):  # Chaikin: curva suave
            q = np.empty((2 * len(p) - 2, 2)); q[0::2] = p[:-1] * .75 + p[1:] * .25; q[1::2] = p[:-1] * .25 + p[1:] * .75; p = q
        i0 = np.argmax(p[:, 0] >= 0); p = p[p[:, 0] >= 0]; p = np.vstack([[0, p[0, 1]], p, [0, p[-1, 1]]])
        p = p[np.r_[True, np.linalg.norm(np.diff(p, axis=0), axis=1) > 1e-6]]
        d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]; s.S = d[-1]
        # espejo en los extremos para que la tangente sea horizontal en el centro
        pe = np.vstack([p[1:12][::-1] * [-1, 1], p, p[-12:-1][::-1] * [-1, 1]]); de = np.r_[-d[1:12][::-1], d, 2 * d[-1] - d[-12:-1][::-1]]
        s.cx, s.cz = CubicSpline(de, pe[:, 0]), CubicSpline(de, pe[:, 1])
        s.sg = np.linspace(0, s.S, int(s.S / G) + 1); fine = np.linspace(0, s.S, 4000); zz = s.cz(fine); a = zz.argmax(); 
        k = (fine > .4) & (fine < s.S - .4); s.s_of_z = lambda z: np.interp(-np.asarray(z, float), -zz[k], fine[k])
    def plan(s, u):
        x, z = s.cx(u), s.cz(u); tx, tz = s.cx(u, 1), s.cz(u, 1); l = np.hypot(tx, tz); return x, z, -tz / l, tx / l  # normal hacia afuera
    # --- Altura de la tapa ---
    def top(s):
        b = s.b; L = s.L; Z = s.Z; nd = .10 if s.mod else .035; td = .02
        pts = [(-L/2 - .3, b['tail'] - .10), (-L/2, b['tail'] - td), (Z(.95), b['tail'] + .008), (Z(b['deck']), b['belt'] + .008), (Z((b['hood'] + b['deck']) / 2), b['belt']), (Z(b['hood']), b['belt'] - .004),
               (Z(b['hood'] * .55), b['nose'] + (b['belt'] - b['nose']) * (.62 if s.mod else .56)), (Z(b['hood'] * .2), b['nose'] + (b['belt'] - b['nose']) * (.18 if s.mod else .2) - nd * .1), (L/2, b['nose'] - nd), (L/2 + .3, b['nose'] - nd * 3)]
        if b['deck'] > .94: pts = [q for i, q in enumerate(pts) if i != 2]
        pts = sorted(pts); s.yc = PchipInterpolator([q[0] for q in pts], [q[1] for q in pts])
        if s.st.get('panza'):  # lomo redondo adelante y atrás
            k = s.st['panza']; y0 = s.yc; s.yc = lambda z: y0(z) + k * (.060 * bump(z, (Z(b['hood']) + L/2) / 2 + .02, .34) + .035 * bump(z, (Z(b['deck']) - L/2) / 2, .3))
        s.zc = Z(b['hood']); s.dome = s.st.get('domo', 0)
    def Y(s, x, z):
        w = s.W; r = np.abs(x) / w; hood = sm(z, s.zc - .1, s.zc + .15); front = 1 - sm(z, s.L/2 - .80, s.L/2 - .30)
        y = s.yc(z) - .034 * r ** 2.4
        y = y + .014 * bump(z, s.rz, .55) * sm(r, .55, .95) * s.flare + .012 * bump(z, s.fz, .45) * sm(r, .6, .95) * s.flare
        crease = .5 * (np.tanh((.60 - r) / .035) + 1)
        y = y + (.013 if s.mod else .008) * crease * hood * front
        if s.st.get('aletas'): y = y + .125 * sm(r, .70, .93) * (1 - sm(z, -s.L/2 + .05, -.05 * s.L)) ** 1.3
        if s.dome: y = y + .024 * (.5 * (np.tanh((.30 - r) / .04) + 1)) * hood * front * sm(z, s.zc - .1, s.zc + .5)
        if s.st.get('nervio'): y = y + .030 * bump(r, 0, .16) * hood * front * sm(z, s.zc - .1, s.zc + .4)  # lomo fino al medio del capot
        return y
    # --- Banda ---
    def Dtop(s, u):
        _, z, nx, nz = s.plan(u); f, r = np.clip(nz, 0, 1) ** 1.5, np.clip(-nz, 0, 1) ** 1.5
        return -(.022 * (1 - f - r) + (.085 if s.mod else .02) * f + (.035 if s.mod else .018) * r)
    def band(s):
        s.rh, s.rv = (.085, .06) if s.mod else (.06, .045)
        u = s.sg; s.rim_t = CubicSpline(u, s._ye(u)); s.Lf = .5 * np.pi * (s.rh + s.rv) / 2
    def rim(s, u, q=0.0):
        x, z, nx, nz = s.plan(u); d = s.Dtop(u) - s.rh - q; return x + nx * d, z + nz * d
    def _ye(s, u): x, z = s.rim(u); return s.Y(x, z) - s.rv
    def T(s, u): return s.rim_t(np.clip(u, 0, s.S)) + s.Lf
    def bot(s, u):
        _, z, nx, nz = s.plan(np.clip(u, 0, s.S)); base = (.20 if s.mod else .235) + s.up
        return base + (.02 if s.mod else .05) * np.clip(-nz, 0, 1) + (-.02 if s.mod else .05) * np.clip(nz, 0, 1)
    def D(s, u, y):
        _, z, nx, nz = s.plan(u); f, r = np.clip(nz, 0, 1) ** 1.5, np.clip(-nz, 0, 1) ** 1.5; sd = 1 - f - r
        ye = s.rim_t(np.clip(u, 0, s.S)); h = np.clip((y - .2) / (ye - .2), -.2, 1); hh = np.clip(h, 0, 1)
        # lateral: panza suave, filo de cintura y zócalo metido
        side = -.050 * (1 - hh) ** 3.2 - .022 * hh ** 5 
        k = .74; side = side - s.cr * (.010 * (np.sqrt((h - k) ** 2 + .0012) - .035)) * 2.4
        mid = sm(z, s.rz + s.Ra * .7, s.rz + s.Ra + .3) * (1 - sm(z, s.fz - s.Raf - .25, s.fz - s.Raf * .7))
        if s.mod: 
            side = side - .024 * bump(h, .40, .17) * mid * (1 - .45 * sm(z, s.rz + s.Ra, s.fz - s.Raf)) - .006 * mid
            side = side + .010 * (np.tanh((.20 - h) / .03) + 1) * .5 * mid
        for zc, R, Ra in ((s.fz, s.Rf, s.Raf), (s.rz, s.R, s.Ra)):
            rr = np.hypot(z - zc, y - R); side = side + s.flare * (.020 * bump(rr, Ra, .13) * (y > -1) + .010 * bump(z, zc, .5) * sm(h, .45, .85))
        if s.mod:
            fr = np.interp(h, [-.2, 0, .10, .30, .48, .62, .80, 1], [-.10, -.055, -.012, 0, -.006, -.026, -.058, -.085])
            rr_ = np.interp(h, [-.2, 0, .15, .42, .55, .64, .80, 1], [-.12, -.10, -.045, -.004, 0, -.030, -.045, -.035])
        else:
            fr = np.interp(h, [-.2, 0, .25, .5, .8, 1], [-.10, -.075, -.03, -.006, -.001, -.02]); rr_ = np.interp(h, [-.2, 0, .3, .6, .85, 1], [-.13, -.10, -.035, -.004, 0, -.018])
        return side * sd + fr * f + rr_ * r
    def B(s, P):
        """Punto de la banda: P = (s, t) con t = altura hasta el hombro y largo de curva después."""
        u, t = P[:, 0], P[:, 1]; ye = s.rim_t(np.clip(u, 0, s.S)); x, z, nx, nz = s.plan(u)
        y = np.minimum(t, ye); a = np.clip((t - ye) / s.Lf, 0, 1.2) * np.pi / 2
        dl = s.D(u, y); top = s.Dtop(u); w = sm(y, ye - .10, ye); dl = dl * (1 - w) + top * w
        d = dl - s.rh * (1 - np.cos(a)); return np.c_[x + nx * d, y + s.rv * np.sin(a), z + nz * d]
    def K(s, P):
        """Franja de la tapa: P = (s, q) desde el hombro hacia adentro."""
        x, z = s.rim(P[:, 0], P[:, 1]); return np.c_[x, s.Y(x, z), z]
    def C(s, P): return np.c_[P[:, 0], s.Y(P[:, 0], P[:, 1]), P[:, 1]]
    # --- Cabina ---
    def cabin(s):
        b, W = s.b, s.W; Z = s.Z; zf, zr = Z(b['hood']), Z(b['deck']); rf, rr = Z(b['roof_a']), Z(b['roof_b']); H = b['height']
        wr = W * s.st.get('techo_w', .80 if s.st.get('furgon') else .84 if s.st.get('cuadrado') else .70 if s.mod else .735)
        s.H = H; s.wr = wr; s.rf, s.rr_ = rf, rr
        def side_x(z): u = s.s_of_z(z); return s.rim(u, E_ - .004)[0]
        s.sweep = (.17 if s.mod else .10), (.10 if zr > -s.L/2 + .45 else .05)
        N = [16, 10, 40, 10, 16]
        def loop(z0, sw0, z1, sw1, xf, rc0, rc1):
            xc0 = xf(z0 - sw0); xc1 = xf(z1 + sw1); o = []
            fz = lambda x: z0 - sw0 * (np.abs(x) / xc0) ** 2.3; gz = lambda x: z1 + sw1 * (np.abs(x) / xc1) ** 2.3
            x = np.linspace(0, xc0 - rc0, N[0] + 1); o.append(np.c_[x, fz(x)][:-1])
            A = np.array([xc0 - rc0, fz(xc0 - rc0)]); Cn = np.array([xc0, z0 - sw0]); zb = z0 - sw0 - rc0; Bp = np.array([xf(zb), zb]); t = np.linspace(0, 1, N[1] + 1)[:, None]
            o.append(((1-t)**2 * A + 2*t*(1-t) * Cn + t*t * Bp)[:-1]); zz = np.linspace(zb, z1 + sw1 + rc1, N[2] + 1); o.append(np.c_[[xf(q) for q in zz], zz][:-1])
            A = np.array([xf(zz[-1]), zz[-1]]); Cn = np.array([xc1, z1 + sw1]); Bp = np.array([xc1 - rc1, gz(xc1 - rc1)]); t = np.linspace(0, 1, N[3] + 1)[:, None]
            o.append(((1-t)**2 * A + 2*t*(1-t) * Cn + t*t * Bp)[:-1]); x = np.linspace(xc1 - rc1, 0, N[4] + 1); o.append(np.c_[x, gz(x)]); return np.vstack(o)
        base = loop(zf, s.sweep[0], zr, s.sweep[1], side_x, .10, .10)
        wx = lambda z: wr * (1 - .05 * sm(z, rf - .5, rf) - .06 * (1 - sm(z, rr, rr + .6)))
        roof = loop(rf, s.sweep[0] * .55, rr, s.sweep[1] * .6, wx, .10, .10)
        m = (base + roof) / 2; phi = np.r_[0, np.cumsum(np.linalg.norm(np.diff(m, axis=0), axis=1))]
        # el centro de las curvas se espeja, así el parabrisas no tiene pico
        ext = lambda a: np.vstack([a[1:6][::-1] * [-1, 1], a, a[-6:-1][::-1] * [-1, 1]]); pe = np.r_[-phi[1:6][::-1], phi, 2 * phi[-1] - phi[-6:-1][::-1]]
        s.cb, s.ct = PchipInterpolator(pe, ext(base)), PchipInterpolator(pe, ext(roof)); s.PH = phi[-1]; s.pg = phi
        c = np.cumsum(N); s.ph = [phi[c[0]], phi[c[1]], phi[c[2]], phi[c[3]], phi[-1]]; s.base_loop, s.roof_loop = base, roof
        s.tb = .52 if H - b['belt'] > .3 else .4; s.kap = .11
    def Yr(s, x, z):
        zm = (s.rf + s.rr_) / 2; l = max(.2, (s.rf - s.rr_) / 2 + .25); return s.H + (.030 * bump(np.abs(x) / s.wr, .47, .27) if s.st.get('burbuja') else 0) - .040 * (np.abs(x) / s.wr) ** 2.2 - .040 * np.clip((z - zm) / l, -1.6, 1.6) ** 2
    def Q(s, P):
        """Cabina: P = (recorrido, altura); altura de 0 (cintura) a tb (techo), con canto redondeado."""
        a, t = P[:, 0], P[:, 1] / s.tb; b0, b1 = s.cb(a), s.ct(a); y0 = s.Y(b0[:, 0], b0[:, 1]) - .006; y1 = s.Yr(b1[:, 0], b1[:, 1])
        A = np.c_[b0[:, 0], y0, b0[:, 1]]; Cn = np.c_[b1[:, 0], y1, b1[:, 1]]
        d = np.c_[s.cb(a, 1)]; nr = np.c_[-d[:, 1], np.zeros(len(a)), d[:, 0]]; nr /= np.linalg.norm(nr, axis=1, keepdims=True) + 1e-9
        k = 1 - s.kap; tt = np.minimum(t, k)[:, None]; bul = .030 * np.sin(np.pi * np.minimum(t, 1))[:, None]
        flat = A + (Cn - A) * tt + nr * .030 * np.sin(np.pi * tt)
        # canto: curva de Bezier hasta el techo
        e = np.clip((t - k) / s.kap, 0, 1)[:, None]; rin = .075; xi = b1 - nr[:, [0, 2]] * rin; En = np.c_[xi[:, 0], s.Yr(xi[:, 0], xi[:, 1]), xi[:, 1]]
        A2 = A + (Cn - A) * k + nr * .030 * np.sin(np.pi * k); Cc = Cn + nr * .004
        arc = (1-e)**2 * A2 + 2*e*(1-e) * Cc + e*e * En
        return np.where((t > k)[:, None], arc, flat)
    def RC(s, P): return np.c_[P[:, 0], s.Yr(P[:, 0], P[:, 1]), P[:, 1]]
    def roof_edge(s, a): return s.Q(np.c_[a, np.full(len(a), s.tb)])

class Surf:
    """Superficie con su grilla de puntos. down: la normal natural apunta hacia abajo."""
    def __init__(s, f, grid=None, down=False): 
        s.f, s.down = f, down
        if grid is not None: s.grid = grid
    def __call__(s, P): return s.f(P)

def lattice(a, b): x, y = np.meshgrid(a, b); return np.c_[x.ravel(), y.ravel()]

def _grids(s):
    u = np.arange(0, s.S, .042); h = np.r_[np.linspace(0, .16, 5), .18, .20, .22, .25, np.linspace(.30, .62, 9), .66, .70, .72, .74, .76, .78, .82, .87, .92, .97]
    U, Hh = np.meshgrid(u, h); ye = s.rim_t(U); t = .2 + Hh * (ye - .2); al = np.array([.0, .2, .4, .6, .8]); U2, A = np.meshgrid(u, al); T2 = s.rim_t(U2) + A * s.Lf; lo = lattice(u, [.17, .185])
    s.B = Surf(s.B, np.vstack([np.c_[U.ravel(), t.ravel()], np.c_[U2.ravel(), T2.ravel()], lo]))
    r = np.array([.05, .12, .19, .235, .265, .285, .30, .315, .335, .36, .42, .49, .54, .565, .585, .60, .615, .635, .66, .72, .79, .86, .93]) * s.W
    s.C = Surf(s.C, lattice(r, np.arange(-s.L/2, s.L/2, .05)), True); s.RC = Surf(s.RC, lattice(np.arange(.05, 1, .06), np.arange(-s.L/2, s.L/2, .06)), True)
    k = 1 - s.kap; s.Q = Surf(s.Q, lattice(np.arange(.03, s.PH, .045), s.tb * np.r_[np.linspace(.04, k, 13), k + s.kap * np.array([.25, .5, .75])]))
Body.grids = _grids

def poly_x0(p):  # recorta a x >= 0
    return p.intersection(box(0, -9, 9, 9))
