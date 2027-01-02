"""Detalles que distinguen a cada auto: tomas, escapes, guardabarros, techo, cola y trompa.
Cada auto elige los suyos en rasgos.py. Se agregan a la chapa donde van montados, así
se abren con el capot, se abollan y se pintan con ella."""
from malla import *

def grid(m, mat, P, ref):
    """Superficie por filas de puntos (n, k, 3). ref: punto adentro o vector hacia afuera."""
    P = np.asarray(P, float); n, k = P.shape[:2]; N = np.cross(np.gradient(P, axis=0), np.gradient(P, axis=1)); N /= np.linalg.norm(N, axis=2, keepdims=True) + 1e-12
    out = P - ref if np.ndim(ref) == 1 and len(ref) == 3 and not isinstance(ref, tuple) else np.broadcast_to(np.array(ref, float), P.shape)
    w = (N * out).sum(2); N = N * (1 if w.sum() >= 0 else -1)
    i, j = np.meshgrid(np.arange(n - 1), np.arange(k - 1), indexing='ij'); q = (i * k + j).ravel(); F = np.vstack([np.c_[q, q + 1, q + k + 1], np.c_[q, q + k + 1, q + k]])
    V, N = P.reshape(-1, 3), N.reshape(-1, 3); g = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); b = (g * N[F].mean(1)).sum(1) < 0; F[b] = F[b][:, ::-1]; m.add(mat, V, N, F[np.linalg.norm(g, axis=1) > 1e-12])

def tubo(m, mat, pts, r, n=14, suave=True):
    p = np.array(pts, float)
    if suave and len(p) > 2:
        from scipy.interpolate import PchipInterpolator
        d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]; p = PchipInterpolator(d, p)(np.linspace(0, d[-1], 8 * len(p)))
    sweep(m, mat, p, circ(r, n), up=(0, 1, 0) if abs(p[-1, 1] - p[0, 1]) < .8 * np.linalg.norm(p[-1] - p[0]) else (0, 0, 1))

def punta(m, pos, r, d=(0, 0, -1), largo=.12, mat='chrome'):
    q = Mesh(); lathe(q, mat, [(r - .005, -largo), (r - .005, .09), (r, .094), (r + .003, .088), (r + .003, -largo)], 28); lathe(q, 'liner', [(1e-4, .02), (r - .005, .02)], 20); m.join(q.moved(aim(d), pos))

def atr(p): return [(-a, b) for a, b in p][::-1]  # perfil con + hacia adelante, para barrer de lado a lado

def faro(m, pos, r=.075, col='headlight', caja='chrome', d=(0, 0, 1)):
    q = Mesh(); lathe(q, caja, [(1e-4, -.075), (r * .45, -.07), (r * .85, -.035), (r + .006, 0), (r + .006, .014), (r - .004, .018)], 28); lathe(q, 'lensrib' if col == 'headlight' else col, [(r - .003, .012), (r * .7, .024), (1e-4, .030)], 28); lathe(q, 'headlight', [(1e-4, .010), (r - .006, .008)], 24) if col == 'headlight' else None; m.join(q.moved(aim(d), pos))

def toma(m, s, x0, w, z0, z1, H, mat='paint', atras=False, n=22):
    """Joroba sobre el capot con la boca abierta en z1 (adelante) o en z0 si es atrás."""
    z = np.linspace(z0, z1, n); x = np.linspace(-1, 1, 21); t = (z - z0) / (z1 - z0); t = 1 - t if atras else t
    k = np.sin(np.clip(t / .75, 0, 1) * np.pi / 2) ** 1.3; px = 1 - np.abs(x) ** 5
    X = x0 + x[None] * w; X = np.repeat(X, n, 0); Z = np.repeat(z[:, None], 21, 1); base = s.Y(X, Z); Yt = base + H * k[:, None] * px[None] - .003
    grid(m, mat, np.stack([X, Yt, Z], 2), (0, 1, 0)); e = 0 if atras else -1; dz = .014 if atras else -.014
    b = np.c_[X[e], base[e] - .004, Z[e]]; a = np.c_[X[e], Yt[e], Z[e]]; o = (0, 0, -1) if atras else (0, 0, 1)
    c = (a + b) / 2; ins = np.stack([b, b * [1, 1, 1] + [0, .008, 0]]); grid(m, mat, ins, o)
    grid(m, 'liner', np.stack([b + [0, 0, dz], a + [0, -.004, dz]]), o); grid(m, mat, np.stack([a, a - [0, .010, 0]]), o); grid(m, mat, np.stack([a - [0, .010, 0], a - [0, .010, 0] + [0, 0, dz * 2]]), (0, -1, 0))

def lomo(m, s, x0, w, z0, z1, H, mat='paint', n=26):
    """Bulto cerrado, suave en las dos puntas."""
    z = np.linspace(z0, z1, n); x = np.linspace(-1, 1, 19); t = np.linspace(0, 1, n); k = np.sin(np.pi * np.clip(t, 0, 1)) ** .6; px = (1 - np.abs(x) ** 3)
    X = np.repeat(x0 + x[None] * w, n, 0); Z = np.repeat(z[:, None], 19, 1); grid(m, mat, np.stack([X, s.Y(X, Z) + H * k[:, None] * px[None] - .003, Z], 2), (0, 1, 0))

def pend(s, x, z): return np.degrees(np.arctan((float(s.Y(x, z + .1)) - float(s.Y(x, z - .1))) / .2))

def sello(m, mat, s, x0, x1, z0, z1, alto=.0015, r=.02):
    """Calco o rejilla apoyada en el capot, de los dos lados."""
    g = box(x0, z0, x1, z1).buffer(-r).buffer(r, 5) if x0 > .003 else box(x0, z0, x1, z1)
    k = Mesh(); patch(k, mat, s.C, g, .045, .004, lambda p: p[0] < .002, depth=-alto); m.join(k); m.join(k.mirror())

# --- Capot ---
def capot(s, M, tipo, L):
    m = M('hood') if not s.c.get('mid') else M('trunk'); za = s.zc + .02; zb = s.L / 2 - .34; l = zb - za; W = s.W
    if s.c.get('mid'): za, zb = -s.L / 2 + .16, s.Z(s.b['deck']) - .10; l = zb - za
    zm = za + l * .5
    if tipo == 'toma': toma(m, s, 0, W * .30, za + l * .10, za + l * .62, .062)
    elif tipo == 'toma_ancha': toma(m, s, 0, W * .46, za + l * .06, za + l * .70, .055); 
    elif tipo == 'toma_negra': toma(m, s, 0, W * .34, za + l * .08, za + l * .60, .070, 'trim')
    elif tipo == 'dobles': [toma(m, s, x * W * .34, W * .13, za + l * .18, za + l * .72, .048) for x in (-1, 1)]
    elif tipo == 'dobles_negras': [toma(m, s, x * W * .30, W * .12, za + l * .25, za + l * .70, .050, 'trim') for x in (-1, 1)]
    elif tipo == 'invertida': toma(m, s, 0, W * .40, za + .02, za + l * .78, .060, atras=True)
    elif tipo == 'costado': toma(m, s, -W * .36, W * .17, za + l * .15, za + l * .62, .055)  # una sola, corrida
    elif tipo == 'naso': # entrada fina en la punta
        toma(m, s, 0, W * .26, zb - .20, zb + .06, .030)
    elif tipo in ('persianas', 'persianas_negras'):
        for x in (-1, 1):
            X = .30 if s.c.get('mid') else .40  # con motor atrás la tapa es más angosta
            for i in range(9):
                z = za + l * (.18 + .07 * i); rbox(m, 'paint' if tipo == 'persianas' else 'trim', (x * W * X, float(s.Y(W * X, z)) + .006, z), (W * (.26 if X == .4 else .20), .016, .030), .007, 2, rot('x', -pend(s, W * .4, z) + 12))
    elif tipo == 'rejillas':
        sello(m, 'trim', s, W * .26, W * .52, za + l * .30, za + l * .50)
        for x in (-1, 1):
            for i in range(4): z = za + l * (.325 + .05 * i); rbox(m, 'trimgloss', (x * W * .39, float(s.Y(W * .39, z)) + .005, z), (W * .24, .008, .014), .003, 1)
    elif tipo == 'negro': sello(m, 'trim', s, 0, W * .52, za + .03, zb + .02)
    elif tipo == 'carbono': sello(m, 'carbon', s, 0, W * .62, za + .02, zb + .04)
    elif tipo == 'lomos': [lomo(m, s, x * W * .36, W * .15, za + .03, zb, .036) for x in (-1, 1)]
    elif tipo == 'lomo': lomo(m, s, 0, W * .24, za + .03, zb + .02, .050)
    elif tipo == 'lomo_costado': lomo(m, s, W * .28, W * .18, za + .03, za + l * .85, .055)
    elif tipo == 'filo':  # moldura cromada y adorno en la punta
        z = np.linspace(za + .03, zb + .16, 24); sweep(m, 'chrome', np.c_[0 * z, s.Y(0 * z, z) + .004, z], rrect(.016, .012, .004, 3)); z = zb + .10; y = float(s.Y(0., z))
        sweep(m, 'chrome', [(0, y + .012, z + .05), (0, y + .040, z), (0, y + .046, z - .08), (0, y + .030, z - .18)], [(-.010, -.008), (.010, -.008), (.004, .010), (-.004, .010)])
        for x in (-1, 1): sweep(m, 'chrome', [(0, y + .040, z), (x * .05, y + .044, z - .08), (x * .07, y + .036, z - .15)], rrect(.03, .006, .002, 2))
    elif tipo == 'shaker':  # filtro del motor que asoma y tiembla con él
        z = za + l * .40; y = float(s.Y(0., z)); a = -pend(s, 0, z); R_ = rot('x', a); sello(m, 'trimgloss', s, 0, W * .30, z - .21, z + .23, .002)
        rbox(m, 'trim', (0, y + .030, z), (W * .48, .085, .36), .035, 5, R_); rbox(m, 'liner', (0, y + .045, z + .176), (W * .40, .040, .02), .008, 2, R_); rbox(m, 'chrome', (0, y + .074, z - .03), (W * .20, .010, .13), .004, 2, R_)
    elif tipo == 'soplador':  # compresor con mariposas
        z = za + l * .36; y = float(s.Y(0., z)); sello(m, 'liner', s, 0, W * .24, z - .22, z + .24, .002); rbox(m, 'alucast', (0, y + .045, z), (.24, .13, .38), .035, 4)
        for i in range(9): rbox(m, 'alucast', (0, y + .055, z - .16 + i * .04), (.262, .115, .012), .005, 2)
        rbox(m, 'chrome', (0, y + .125, z + .01), (.20, .045, .24), .010, 3); rbox(m, 'trim', (0, y + .175, z + .02), (.27, .075, .20), .022, 4)
        for x in (-.08, 0, .08): q = Mesh(); lathe(q, 'liner', [(.032, 0), (1e-4, .001)], 20); lathe(q, 'chrome', [(.032, -.004), (.034, .006), (.038, .004), (.038, -.006)], 20); m.join(q.moved(aim((0, 0, 1)), (x, y + .175, z + .121)))
        q = Mesh(); lathe(q, 'chrome', [(1e-4, -.03), (.060, -.03), (.064, 0), (.060, .03), (1e-4, .032)], 24); m.join(q.moved(aim((0, 0, 1)), (0, y + .05, z + .225))); rbox(m, 'rubber', (0, y - .01, z + .225), (.115, .12, .045), .012, 2)
    elif tipo == 'trompetas':  # ocho bocas de admisión
        z = za + l * .36; y = float(s.Y(0., z)); sello(m, 'liner', s, 0, W * .22, z - .22, z + .22, .002)
        for x in (-1, 1):
            for i in range(4): q = Mesh(); lathe(q, 'chrome', [(.022, -.05), (.022, .035), (.028, .062), (.038, .076), (.036, .080), (.024, .062), (.018, .03)], 24); lathe(q, 'liner', [(1e-4, .03), (.019, .03)], 16); m.join(q.moved(rot('z', -x * 10), (x * .070, y + .035, z - .15 + i * .10)))
    elif tipo == 'correas':
        for x in (-1, 1): z = np.linspace(za + l * .45, zb + .20, 16); sweep(m, 'bolso', np.c_[0 * z + x * W * .42, s.Y(0 * z + W * .42, z) + .005, z], rrect(.045, .006, .002, 2)); rbox(m, 'chrome', (x * W * .42, float(s.Y(W * .42, z[5])) + .010, z[5]), (.062, .008, .045), .003, 2)
    elif tipo == 'trabas':
        for x in (-1, 1): z = zb - .02; lathe(q := Mesh(), 'chrome', [(.034, 0), (.034, .004), (.010, .006), (.010, .030), (1e-4, .032)], 20); m.join(q.moved(np.eye(3), (x * W * .56, float(s.Y(W * .56, z)) + .001, z)))
    elif tipo == 'rueda':  # auxilio sobre el capot
        z = za + l * .48; y = float(s.Y(0., z)); a = -pend(s, 0, z); q = Mesh(); lathe(q, 'tire', [(.17, .0), (.20, -.01), (.27, -.02), (.315, .0), (.33, .04), (.33, .10), (.315, .14), (.27, .155), (.20, .145), (.17, .135)], 48); lathe(q, 'rimsteel', [(.18, .135), (.165, .12), (.15, .08), (.06, .09), (1e-4, .09)], 40); m.join(q.moved(rot('x', a), (0, y + .012, z)))

# --- Escapes ---
def escape(s, M, tipo, L):
    m = M('frame'); W = s.W; z = -s.L / 2 + (.03 if s.mod else .02); y = (.285 if s.mod else .225) + s.up; q = Mesh()
    if tipo == 'doble': [punta(q, (sx * W * .54 + e * .042, y, z), .034) for sx in (-1, 1) for e in (-1, 1)]
    elif tipo == 'doble_lado': [punta(q, (-W * .54 + e * .036, y, z), .029) for e in (-1, 1)]
    elif tipo == 'gordo': punta(q, (-W * .56, y + .01, z), .056)
    elif tipo == 'gordos': [punta(q, (sx * W * .56, y + .005, z), .052) for sx in (-1, 1)]
    elif tipo == 'central': [punta(q, (e * .052, y + .01, z - .005), .040) for e in (-1, 1)]
    elif tipo == 'uno_central': punta(q, (0, y + .015, z - .005), .060)
    elif tipo == 'tres': [punta(q, (e * .088, y + .01 + (.02 if e == 0 else 0), z - .005), .036) for e in (-1, 0, 1)]
    elif tipo == 'cuatro_central': [punta(q, (e * .078, y + .01, z - .005), .032) for e in (-1.5, -.5, .5, 1.5)]
    elif tipo == 'ovalados': [rbox(q, 'chrome', (sx * W * .56, y + .01, z), (.17, .065, .16), .030, 5) or rbox(q, 'liner', (sx * W * .56, y + .01, z - .076), (.145, .044, .012), .005, 3) for sx in (-1, 1)]
    elif tipo == 'alto': [punta(q, (e * .05, .43 + s.up * .5, z - .02), .040) for e in (-1, 1)]
    elif tipo == 'costado_atras':  # salen delante de la rueda trasera
        for sx in (-1, 1):
            for e in (0, 1): punta(q, (sx * (W + .002), .205 + s.up, s.rz + s.Ra + .10 + e * .085), .030, (sx * 1, -.12, -.5))
    elif tipo == 'lateral' or tipo == 'lateral_negro':  # caños a lo largo del zócalo
        mt = 'chrome' if tipo == 'lateral' else 'trim'; z0, z1 = s.fz - s.Raf - .05, s.rz + s.Ra + .07; yy = .215 + s.up
        for sx in (-1, 1):
            x = sx * (W + .012); tubo(q, mt, [(sx * (W - .16), yy + .06, z0 + .02), (sx * (W - .05), yy + .02, z0 - .02), (x, yy, z0 - .10), (x, yy, (z0 + z1) / 2), (x, yy, z1 + .10), (x + sx * .012, yy, z1)], .040, 18)
            rbox(q, 'trimgloss' if mt == 'chrome' else 'trim', (x + sx * .012, yy + .010, (z0 + z1) / 2 - .02), (.066, .066, (z0 - z1) * .55), .022, 4)
            for i in range(9): rbox(q, 'chrome', (x + sx * .046, yy + .012, z1 + (z0 - z1) * (.27 + .053 * i)), (.006, .034, .020), .002, 1)
            punta(q, (x + sx * .015, yy, z1 - .01), .043, (sx * .35, 0, -1), .04)
    elif tipo == 'cortos':  # cuatro caños cortos detrás de la rueda delantera
        for sx in (-1, 1):
            for i in range(4): zz = s.fz - s.Raf - .06 - i * .070; punta(q, (sx * (W + .010), .30 + s.up, zz), .028, (sx * 1, .25, -.55), .09)
    elif tipo == 'chimeneas':  # detrás de la cabina
        z0 = s.Z(s.b['deck']) - .10
        for sx in (-1, 1): x = sx * (W - .22); tubo(q, 'chrome', [(x, .55, z0), (x, 1.0, z0), (x, s.H + .10, z0), (x, s.H + .20, z0 - .05)], .042, 18); punta(q, (x, s.H + .20, z0 - .05), .044, (0, .75, -.6), .03); rbox(q, 'trimgloss', (x, s.b['belt'] + .25, z0), (.105, .34, .105), .03, 3)
    elif tipo == 'nada': return
    for mt, bb in q.d.items(): k = Mesh(); k.d[mt] = bb; (M('sill') if tipo in ('lateral', 'lateral_negro', 'cortos', 'costado_atras') else M('trunk') if tipo == 'chimeneas' and not s.st.get('pickup') else m if mt != 'liner' else M('bumper_r')).join(k)

# --- Costados (van en el lado izquierdo y después se espejan) ---
def lado(s, M, tipo, L):
    Zs = s.s_of_z; zf = s.fz - s.Raf - .07; f = M('fender_l'); RT = L['RT']; ejes = L['ejes']; sdf = L['sdf']; W = s.W; u0 = Zs(zf); lib = sdf - .02 - u0
    if tipo == 'agallas':
        for i in range(3): u = u0 + .015 + min(.050, lib / 3.2) * i; g = PG_([(u, .62), (u + .020, .62), (u + .045, .46), (u + .025, .46)]); patch(f, 'liner', s.B, g, .03, 0, depth=-.0025); patch(f, 'chrome' if not s.mod else 'trimgloss', s.B, g.difference(g.buffer(-.004)), .03, .003, depth=-.005)
    elif tipo in ('branquia', 'branquia_negra'):
        w = max(.10, min(.20, lib)); g = PG_([(u0, .66), (u0 + w, .66), (u0 + w - .03, .54), (u0 + .01, .54)]).buffer(-.012).buffer(.012, 5); patch(f, 'liner', s.B, g, .03, 0, depth=-.003); patch(f, 'chrome' if tipo == 'branquia' else 'trimgloss', s.B, g.difference(g.buffer(-.008)), .03, .005, depth=-.008)
        for i in (1, 2): patch(f, 'chrome' if tipo == 'branquia' else 'trimgloss', s.B, box(0, .54 + .04 * i - .004, 9, .54 + .04 * i + .004).intersection(g), .03, .003, depth=-.006)
    elif tipo in ('ensanches', 'ensanches_negros', 'ensanches_abulonados'):
        mat = 'paint' if tipo == 'ensanches' else 'trim'; out = s.c.get('out', 0) + .016
        for k, (zc, r, ra) in enumerate(ejes):
            m = f if k == 0 else M('quarter_l'); a = np.linspace(-.16, np.pi + .16, 44); rad = np.array([.092, .080, .055, .028, .004, -.004, -.004]); of = np.array([.0, .010, .75 * out + .006, out + .008, out + .010, out + .004, -.03]); P = np.zeros((44, 7, 3)); fin = np.minimum(1, (a - a[0]) / .25) * np.minimum(1, (a[-1] - a) / .25); fin = .55 + .45 * fin
            for j in range(7): rr = ra + rad[j]; zz = zc + np.cos(a) * rr; yy = np.maximum(r + np.sin(a) * rr, .19 + s.up); b = s.B(np.c_[Zs(zz), np.minimum(yy, s.rim_t(Zs(zz)) + .01)]); P[:, j] = np.c_[np.maximum(b[:, 0], W - .035 if j > 1 else 0) * 1.0 + np.where(of[j] > 0, of[j] * fin, of[j]), yy, zz]
            grid(m, mat, P, np.array([W - .45, r, zc]))
            if tipo == 'ensanches_abulonados':
                for t in np.linspace(.15, np.pi - .15, 9): rr = ra + .070; zz = zc + np.cos(t) * rr; yy = r + np.sin(t) * rr; p = s.B(np.array([[Zs(zz), min(yy, float(s.rim_t(Zs(zz))))]]))[0]; q = Mesh(); lathe(q, 'steel', [(.009, 0), (.009, .006), (1e-4, .008)], 6, 20); m.join(q.moved(aim((1, 0, 0)), (max(p[0], W - .035) + .010, yy, zz)))
    elif tipo == 'polleras':  # tapan media rueda trasera
        zc, r, ra = ejes[1]; g = Point(Zs(zc), r).buffer(ra + .012, 48).intersection(box(0, r + .075, 99, 9)); k = Mesh(); patch(k, 'paint', s.B, g, .045, .016, depth=-.010); patch(k, 'chrome', s.B, box(0, r + .078, 99, r + .094).intersection(g.buffer(-.004)), .05, .004, depth=-.014); M('quarter_l').join(k)
    elif tipo in ('estribo', 'estribo_cromado'):
        z0, z1 = s.fz - s.Raf - .06, s.rz + s.Ra + .06; mt = 'chrome' if 'cromado' in tipo else 'trim'
        for sx in (-1, 1):
            tubo(M('sill'), mt, [(sx * (W - .06), .24 + s.up, z0), (sx * (W + .055), .225 + s.up, z0 - .10), (sx * (W + .06), .225 + s.up, (z0 + z1) / 2), (sx * (W + .055), .225 + s.up, z1 + .10), (sx * (W - .06), .24 + s.up, z1)], .030, 14)
            for zz in (z0 - .42, z1 + .42): rbox(M('sill'), 'trim', (sx * (W + .055), .245 + s.up, zz), (.07, .022, .26), .008, 2)
    elif tipo in ('pollerin', 'pollerin_negro'):  # faldón bajo entre ruedas
        z = np.linspace(s.fz - s.Raf - .02, s.rz + s.Ra + .02, 30); p = s.B(np.c_[Zs(z), np.full(30, .27 + s.up)]); prof = [(-.030, .06), (-.004, .055), (.020, .0), (.022, -.05), (.012, -.062), (-.03, -.05)]
        for sx in (-1, 1): sweep(M('sill'), 'paint' if tipo == 'pollerin' else 'trim', np.c_[sx * p[:, 0], np.full(30, .225 + s.up), z], [(a * -sx, b) for a, b in prof])
    elif tipo == 'lanza':  # moldura cromada que baja hacia la cola
        for a, z, n in L['tramos']:
            u = np.linspace(a, z, 14); ua, uz = Zs(s.fz + s.Raf * .5), Zs(-s.L / 2 + .25); y = .66 - .14 * np.sin(np.clip((u - ua) / (uz - ua), 0, 1) * np.pi) ** 2 + .04; y = np.minimum(y, s.rim_t(u) - .03); pt = np.c_[u, y]; sweep(M(n), 'chrome', s.B(pt) + normals(s.B, pt) * .004, rrect(.016, .030, .006, 3))
    elif tipo == 'madera':
        for a, z, n in L['tramos']: g = box(a, .46, z, .70); g = g.intersection(box(0, 0, 99, float(s.rim_t((a + z) / 2)) - .03)); patch(M(n), 'wood', s.B, g, .05, .004, depth=-.003); patch(M(n), 'lona', s.B, g.difference(g.buffer(-.016)), .05, .006, depth=-.008)
    elif tipo == 'franja_negra':  # banda baja de plástico ancha
        for a, z, n in L['tramos']: patch(M(n), 'trim', s.B, box(a, .34 + s.up, z, .50 + s.up * .7), .05, .008, depth=-.008)
PG_ = Polygon

# --- Techo ---
def techo(s, M, tipo, L):
    m = M('roof'); y = lambda x, z: float(s.Yr(np.array([x]), np.array([z]))[0]); zf, zr = s.rf, s.rr_; wr = s.wr; W = s.W; q = Mesh(); medio = Mesh()
    if tipo in ('vinilo', 'lona', 'negro'):
        mat = dict(negro='trimgloss').get(tipo, tipo); patch(medio, mat, s.RC, L['rc'], .07, 0, depth=-.009); z = L['full'].difference(L['allw'].buffer(.012)); z = z.intersection(unary_union([box(0, s.tb * .895, 99, s.tb), box(L['f1'] - (.02 if tipo != 'negro' else -9), .02, 99, s.tb)])); patch(medio, mat, s.Q, z, .05, .004, L['cskip'], depth=-.007)
        if tipo == 'lona':
            for t in (.2, .5, .8): zz = zf + (zr - zf) * t; x = np.linspace(0, wr * .86, 14); sweep(medio, mat, np.c_[x, s.Yr(x, 0 * x + zz) + .004, 0 * x + zz], rrect(.05, .014, .006, 3))
    elif tipo == 'corredizo': patch(medio, 'trimgloss', s.RC, box(0, zf - .62, wr * .50, zf - .16).intersection(L['rc']), .07, .004, lambda p: p[0] < .002, depth=-.004)
    elif tipo == 'vidrio': patch(medio, 'trimgloss', s.RC, L['rc'].buffer(-.05).union(L['rc'].buffer(-.05).intersection(box(0, -9, .06, 9))).intersection(box(0, -9, 9, 9)), .07, .003, lambda p: p[0] < .06, depth=-.004)
    elif tipo in ('portaequipaje', 'portaequipaje_carga', 'canasto'):
        z0, z1 = zr + .12, zf - .18
        for sx in (-1, 1): x = sx * wr * .74; tubo(q, 'chrome' if not s.mod else 'trim', [(x, y(x, z1) - .0, z1 + .05), (x, y(x, z1) + .065, z1 - .02), (x, y(x, (z0 + z1) / 2) + .065, (z0 + z1) / 2), (x, y(x, z0) + .065, z0 + .02), (x, y(x, z0), z0 - .05)], .014, 10)
        for zz in np.linspace(z0 + .08, z1 - .08, 5 if tipo != 'canasto' else 9): sweep(q, 'chrome' if not s.mod else 'trim', [(-wr * .74, y(wr * .74, zz) + .065, zz), (0, y(wr * .74, zz) + .068, zz), (wr * .74, y(wr * .74, zz) + .065, zz)], circ(.011, 8), up=(0, 0, 1))
        if tipo == 'canasto':
            yy = y(wr * .74, (z0 + z1) / 2) + .17
            pts = [(wr * .78, yy, z0), (wr * .78, yy, z1), (-wr * .78, yy, z1), (-wr * .78, yy, z0), (wr * .78, yy, z0)]
            for a, b in zip(pts[:-1], pts[1:]): tubo(q, 'trim', [a, b], .014, 10, False)
            for x in (-1, 1): [tubo(q, 'trim', [(x * wr * .74, yy - .11, zz), (x * wr * .78, yy, zz)], .010, 8, False) for zz in np.linspace(z0, z1, 5)]
        if tipo == 'portaequipaje_carga': yy = y(wr * .74, z0 + .42) + .055; rbox(q, 'bolso', (wr * .24, yy + .10, z0 + .42), (wr * .80, .20, .50), .03, 4); rbox(q, 'wood', (-wr * .36, yy + .08, z0 + .36), (wr * .48, .16, .40), .02, 3); [rbox(q, 'trim', (wr * .24 + e, yy + .10, z0 + .42), (.03, .206, .506), .02, 3) for e in (-.14, .14)]
    elif tipo in ('luces', 'luces_ambar'):
        z = zf - .20; x = wr * .80; yy = y(0, z) + .055; tubo(q, 'trim', [(-x, y(x, z) - .01, z), (-x * .94, yy, z), (0, yy + .005, z), (x * .94, yy, z), (x, y(x, z) - .01, z)], .018, 10)
        for i in range(5 if tipo == 'luces_ambar' else 4): n = 5 if tipo == 'luces_ambar' else 4; X = (i - (n - 1) / 2) * 1.45 * x / n; faro(q, (X, yy + .075, z), .062, 'amber' if tipo == 'luces_ambar' else 'headlight', 'trim')
    elif tipo == 'boca':  # toma sobre el parabrisas
        z = np.linspace(zf - .62, zf - .10, 18); t = np.linspace(0, 1, 18); x = np.linspace(-1, 1, 15); X = np.repeat(x[None] * .17, 18, 0); Z = np.repeat(z[:, None], 15, 1); Y0 = s.Yr(X, Z); Yt = Y0 + .085 * np.sin(np.clip(t / .7, 0, 1) * np.pi / 2)[:, None] * (1 - np.abs(x) ** 5)[None] - .003; grid(q, 'paint', np.stack([X, Yt, Z], 2), (0, 1, 0)); a = np.c_[X[-1], Yt[-1], Z[-1]]; b = np.c_[X[-1], Y0[-1], Z[-1]]; grid(q, 'liner', np.stack([b - [0, 0, .01], a - [0, .003, .01]]), (0, 0, 1)); grid(q, 'paint', np.stack([a, a - [0, .010, 0]]), (0, 0, 1))
    elif tipo == 'visera':  # visera sobre el parabrisas, de los 50
        x = np.linspace(-wr * .92, wr * .92, 24); z = zf + .10 - s.sweep[0] * .5 * (np.abs(x) / wr) ** 2.3; sweep(q, 'paint', np.c_[x, s.Yr(np.abs(x), 0 * x + zf) + .012, z], atr([(-.10, .010), (.03, .006), (.115, -.034), (.112, -.040), (.02, -.006), (-.10, .002)]))
    elif tipo == 'antena': z = zr + .10; tubo(q, 'trim', [(0, y(0, z), z), (0, y(0, z) + .30, z - .16)], .004, 6, False); rbox(q, 'trim', (0, y(0, z) + .008, z), (.04, .025, .06), .01, 2)
    elif tipo == 'aleta': z = zr + .10; sweep(q, 'paint', [(0, y(0, z) + .0, z + .09), (0, y(0, z) + .020, z), (0, y(0, z) + .055, z - .07)], rrect(.030, .02, .008, 3))
    m.join(q); m.join(medio); m.join(medio.mirror())

# --- Cola ---
def cola(s, M, tipo, L):
    b = s.b; W = s.W * (.93 if not s.mod else .90); zt = -s.L / 2; yt = b['tail']; m = M('trunk' if not s.c.get('mid') else 'roof' if tipo[:5] in ('techo', 'persi') else 'bumper_r'); q = Mesh(); x = np.linspace(-1, 1, 31); hatch = b['roof_b'] > .8
    ala = [(-.10, .012), (-.05, .002), (0, -.004), (.07, .002), (.11, .012), (.07, .016), (0, .014), (-.05, .016)]
    if tipo in ('pato', 'pato_negro'):  # labio levantado de lado a lado
        w = W * .86; P = np.zeros((31, 7, 3)); alto = .085 * (1 - np.abs(x) ** 6 * .55); zz = zt + .055 + .10 * np.abs(x) ** 2.2 * (1 if s.mod else .4)
        for j, (dz, k) in enumerate(((.30, 0), (.20, .10), (.10, .45), (.02, .93), (.0, 1), (-.006, .93), (.015, 0))): P[:, j] = np.c_[x * w, s.Y(np.abs(x * w), np.maximum(zz + dz, zt + .02)) * (1 if j < 6 else 1) - .004 + alto * k, zz + dz]
        grid(q, 'paint' if tipo == 'pato' else 'trim', P, (0, .8, -.3)); 
    elif tipo in ('ballena', 'ballena_negra'):  # bandeja grande con borde de goma
        mt = 'paint' if tipo == 'ballena' else 'trim'; w = W * .80; y0 = yt + .135; sweep(q, mt, np.c_[x * w, y0 + .012 * np.abs(x) ** 3, zt + .07 + .10 * np.abs(x) ** 3], atr([(-.13, .030), (-.115, .040), (.02, .022), (.22, -.035), (.22, -.055), (.02, .0), (-.12, .012)])); sweep(q, 'trim', np.c_[x * w, y0 + .030 + .012 * np.abs(x) ** 3, zt - .055 + .10 * np.abs(x) ** 3], circ(.014, 8))
        rbox(q, mt, (0, yt + .055, zt + .20), (w * 1.1, .15, .13), .04, 4, rot('x', 18))
    elif tipo in ('alto', 'alto_carbono', 'biplano'):  # ala de competición con placas
        mt = 'carbon' if tipo == 'alto_carbono' else 'paint'; w = s.W * .90; y0 = yt + (.26 if not hatch else .16) ; z = zt + .10
        for k in ((0, 1) if tipo == 'biplano' else (0,)): sweep(q, mt, np.c_[x * w, 0 * x + y0 - k * .11, 0 * x + z + k * .05], [(a * -1.2, c * 1.2) for a, c in ala][::-1])
        for sx in (-1, 1): rbox(q, mt, (sx * w, y0 - (.05 if tipo == 'biplano' else .02), z + .01), (.012, .20 if tipo == 'biplano' else .13, .30), .005, 2); rbox(q, 'trimgloss', (sx * w * .52, (y0 + yt) / 2 - .02, z + .06), (.016, y0 - yt + .04, .12), .006, 2, rot('x', -14))
    elif tipo == 'puente':  # ala altísima sobre dos derivas
        y0 = yt + .46; w = s.W * .86; sweep(q, 'paint', np.c_[x * w, 0 * x + y0, 0 * x + zt + .10], [(a * -1.3, c * 1.3) for a, c in ala][::-1])
        for sx in (-1, 1): P = np.array([[(sx * w * 1.0, yt - .03, zt + .42), (sx * w, yt - .03, zt + .10)], [(sx * w, y0, zt + .20), (sx * w, y0, zt - .02)]], float); [grid(q, 'paint', P + [e * .014, 0, 0], (e, 0, 0)) for e in (-1, 1)]; grid(q, 'paint', np.stack([P[:, 0] + [-.014, 0, 0], P[:, 0] + [.014, 0, 0]]), (0, 0, 1)); grid(q, 'paint', np.stack([P[:, 1] + [-.014, 0, 0], P[:, 1] + [.014, 0, 0]]), (0, 0, -1))
    elif tipo in ('techo_largo', 'techo_negro'):  # alerón al final del techo
        mt = 'paint' if tipo == 'techo_largo' else 'trim'; z = float(s.roof_loop[-1, 1]); w = s.wr * .90; y0 = s.Yr(np.abs(x) * w, 0 * x + z + .08); sweep(q, mt, np.c_[x * w, y0 + .030, z - .10 + .06 * np.abs(x) ** 2], atr([(-.15, .030), (-.14, .042), (0, .030), (.17, -.022), (.16, -.036), (0, .004), (-.14, .022)]))
        for sx in (-1, 1): rbox(q, mt, (sx * w * .97, y0[0] + .010, z - .12), (.022, .10, .20), .008, 2)
    elif tipo in ('persiana', 'persiana_pintada'):  # sobre la luneta
        a = np.linspace(L['a4'] + .05, s.PH, 14); mt = 'trim' if tipo == 'persiana' else 'paint'; k = Mesh()
        for t in np.linspace(.06, s.tb * .86, 8): pt = np.c_[a, np.full(14, t)]; v = s.Q(pt) + normals(s.Q, pt) * .022; v[-1, 0] = 0; sweep(k, mt, v, [(-.030, -.012), (.030, .008), (.030, .014), (-.030, -.006)] if False else rrect(.012, .050, .004, 2), up=(0, .6, -1), caps=False)
        for ai in (L['a4'] + .05, s.PH - .25): t = np.linspace(.04, s.tb * .88, 12); pt = np.c_[0 * t + ai, t]; sweep(k, mt, s.Q(pt) + normals(s.Q, pt) * .014, rrect(.02, .02, .004, 2), up=(1, 0, 0))
        q.join(k); q.join(k.mirror())
    elif tipo in ('auxilio', 'auxilio_tapado', 'auxilio_alto'):  # rueda de auxilio colgada atrás
        r = min(s.R, .36) * (1 if tipo != 'auxilio' else .98); y0 = max(yt - .10, .62 + r * .55) if tipo != 'auxilio' else yt - .12; k = Mesh(); lathe(k, 'tire', [(r * .62, 0), (r * .75, .0), (r * .93, .0), (r, .035), (r, .14), (r * .93, .17), (r * .75, .175), (r * .62, .16)], 48)
        lathe(k, 'paint', [(r * .97, .165), (r * .90, .185), (r * .3, .195), (1e-4, .196)], 48) if tipo == 'auxilio_tapado' else lathe(k, 'rimsteel' if tipo == 'auxilio_alto' else 'chrome', [(r * .63, .165), (r * .58, .15), (r * .50, .11), (r * .2, .13), (1e-4, .135)], 40)
        if tipo == 'auxilio': lathe(k, 'paint', [(r * 1.0, .0), (r * 1.03, .01), (r * 1.03, .15), (r * 1.0, .16)], 48); rbox(q, 'chrome', (0, .47, zt - .16), (s.W * 1.7, .10, .10), .04, 4); rbox(q, 'paint', (0, .50, zt - .05), (s.W * 1.6, .05, .22), .02, 3)
        q.join(k.moved(aim((0, 0, -1)), (0 if tipo != 'auxilio_alto' else -.12, y0, zt - (.0 if tipo != 'auxilio' else .02)))); 
    elif tipo in ('difusor', 'difusor_grande'):
        n = 5 if tipo == 'difusor' else 7; hh = .10 if tipo == 'difusor' else .15; rbox(q, 'carbon', (0, .175 + s.up, zt + .10), (W * 1.15, .02, .26), .006, 2)
        for i in range(n): rbox(q, 'carbon', ((i - (n - 1) / 2) * W * 1.1 / (n - 1), .185 + s.up + hh / 2 - .03, zt + .07), (.012, hh, .24), .004, 1)
        M('bumper_r').join(q); return
    elif tipo == 'valija':  # portavalijas cromado sobre la tapa
        z0, z1 = zt + .12, min(s.Z(b['deck']) - .10, zt + .55); yy = lambda z_: float(s.Y(0., z_)) + .035
        for X in np.linspace(-W * .45, W * .45, 5): tubo(q, 'chrome', [(X, yy(z0) - .035, z0), (X, yy(z0 + .06), z0 + .04), (X, yy(z1 - .06), z1 - .04), (X, yy(z1) - .035, z1)], .008, 8)
        for zz in (z0 + .06, z1 - .06): tubo(q, 'chrome', [(-W * .5, yy(zz), zz), (W * .5, yy(zz), zz)], .010, 8, False)
    elif tipo == 'escalera':
        for X in (-.62, -.34): tubo(q, 'trim', [(X * s.W, .62 + s.up, zt - .05), (X * s.W, yt + .02, zt - .05), (X * s.W * .95, s.H - .06, float(s.roof_loop[-1, 1]) - .06)], .013, 8, False)
        for t in np.linspace(.68 + s.up, yt - .02, 4): tubo(q, 'trim', [(-.62 * s.W, t, zt - .05), (-.34 * s.W, t, zt - .05)], .011, 8, False)
    elif tipo == 'barra':  # barra antivuelco en la caja
        z = s.Z(b['deck']) - .16; xx = s.W - .24; y1 = s.H + .02; tubo(q, 'trim' if s.mod else 'chrome', [(-xx, .62, z), (-xx, y1 - .12, z), (-xx + .10, y1, z), (0, y1, z), (xx - .10, y1, z), (xx, y1 - .12, z), (xx, .62, z)], .030, 14, False); [tubo(q, 'trim' if s.mod else 'chrome', [(sx * xx, y1 - .10, z), (sx * xx, .66, z - .75)], .024, 12, False) for sx in (-1, 1)]
        for i in (-1, 1): faro(q, (i * .24, y1 + .085, z), .070, 'headlight', 'trim')
    elif tipo == 'cupula':  # tapa rígida sobre la caja
        z0, z1 = s.Z(b['deck']) - .06, zt + .10; h0, h1 = s.H - .06, s.H - .12; w = s.W - .10; t = np.linspace(0, 1, 21); sec = lambda h, z_: np.c_[-w * np.cos(np.pi * t) * (1 + 0 * t) * np.minimum(1, 1.0), b['belt'] - .01 + (h - b['belt']) * np.sin(np.pi * t) ** .38, 0 * t + z_]; P = np.stack([sec(h0 + (h1 - h0) * k, z0 + (z1 - z0) * k) for k in np.linspace(0, 1, 8)]); grid(q, 'paint', P, np.array([0, b['belt'], (z0 + z1) / 2]))
        for k, d in ((0, 1), (-1, -1)): c = np.array([0, b['belt'] - .01, P[k][0, 2]]); grid(q, 'trimgloss', np.stack([P[k], np.repeat(c[None], 21, 0)]), (0, 0, d))
    elif tipo == 'lonera':  # lona tensada sobre la caja
        rbox(q, 'trim', (0, b['belt'] + .004, (s.Z(b['deck']) - .06 + zt + .08) / 2), (2 * s.W - .26, .03, s.Z(b['deck']) - .14 - zt), .012, 3)
    m.join(q)

# --- Trompa ---
def trompa(s, M, tipo, L):
    m = M('bumper_f'); W = s.W; q = Mesh(); zf = lambda x, y_: s.B(np.array([[x, y_]]))[0, 2]; ny = s.b['nose']; u = s.up
    if tipo in ('auxiliares', 'auxiliares_ambar', 'cuatro_faros'):
        n = 4 if tipo == 'cuatro_faros' else 2; y0 = min(max(.60, ny - .16), .70) + u * .5
        for i in range(n): X = (i - (n - 1) / 2) * (.21 if n == 4 else .34); z = zf(abs(X), y0) + .085; faro(q, (X, y0, z), .080, 'amber' if 'ambar' in tipo else 'headlight', 'trimgloss' if s.mod or s.st.get('era') == 80 else 'chrome'); tubo(q, 'trim', [(X, y0 - .07, z - .03), (X, y0 - .13, z - .06)], .010, 8, False)
        X = .42 if n == 4 else .26; tubo(q, 'trim', [(-X, y0 - .11, zf(X, y0) + .055), (X, y0 - .11, zf(X, y0) + .055)], .011, 8, False)
    elif tipo in ('defensa', 'defensa_cromada'):
        mt = 'chrome' if 'cromada' in tipo else 'trim'; z = zf(.3, .60 + u) + .115; y0, y1 = .34 + u, ny + .02; X = .34
        for sx in (-1, 1): tubo(q, mt, [(sx * X, y0, z - .06), (sx * X, y0 + .10, z), (sx * X, y1 - .06, z), (sx * X * .92, y1, z - .015)], .026, 14)
        for yy in (y1 - .005, (y0 + y1) / 2 + .03): tubo(q, mt, [(-X * (.92 if yy > y1 - .05 else 1), yy, z - (.015 if yy > y1 - .05 else 0)), (X * (.92 if yy > y1 - .05 else 1), yy, z - (.015 if yy > y1 - .05 else 0))], .022, 12, False)
        for sx in (-1, 1): tubo(q, mt, [(sx * X, (y0 + y1) / 2 + .12, z), (sx * W * .86, (y0 + y1) / 2 + .10, z - .06), (sx * W * .90, (y0 + y1) / 2 - .06, z - .08), (sx * X, (y0 + y1) / 2 - .10, z)], .018, 10)
    elif tipo == 'malacate': z = zf(.2, .42 + u) + .10; rbox(q, 'trim', (0, .40 + u, z), (.78, .15, .16), .015, 3); l = Mesh(); lathe(l, 'steel', [(.05, -.22), (.05, .22)], 20); lathe(l, 'trim', [(1e-4, -.27), (.066, -.27), (.066, -.20), (.05, -.20)], 20); lathe(l, 'trim', [(.05, .20), (.066, .20), (.066, .27), (1e-4, .27)], 20); q.join(l.moved(rot('z', 90), (0, .50 + u, z))); [punta(q, (sx * .30, .40 + u, z + .085), .022, (0, 0, 1), .02, 'springred') for sx in (-1, 1)]
    elif tipo in ('faldon', 'faldon_negro', 'labio_carbono'):
        mt = {'faldon': 'paint', 'faldon_negro': 'trim', 'labio_carbono': 'carbon'}[tipo]; big = .02 if tipo != 'labio_carbono' else .055; U = np.linspace(0, L['s1'] + .02, 40); x, zz, nx, nz = s.plan(U); d = np.array([float(s.D(np.array([a]), np.array([.30 + u]))[0]) for a in U]); path = np.c_[x + nx * (d + big), np.full(40, .20 + u), zz + nz * (d + big)]
        k = Mesh(); sweep(k, mt, path, rrect(.022, .12, .008, 3) if tipo != 'labio_carbono' else rrect(.13, .016, .005, 3)); q.join(k); q.join(k.mirror())
    elif tipo == 'cuernos':
        for sx in (-1, 1):
            for n, y0, sg in (('bumper_f', .475, 1), ('bumper_r', .49, -1)): z = (zf(W * .40, y0) + .080) if sg > 0 else (s.B(np.array([[s.S - W * .40, y0]]))[0, 2] - .075); rbox(M(n), 'chrome', (sx * W * .40, y0 + .015, z), (.045, .19, .055), .020, 4)
    elif tipo == 'balas':  # dos puntas cromadas en el paragolpes
        for sx in (-1, 1): k = Mesh(); lathe(k, 'chrome', [(.062, -.03), (.060, .02), (.045, .07), (.020, .105), (1e-4, .115)], 28); q.join(k.moved(aim((0, 0, 1)), (sx * W * .42, .49, zf(W * .42, .49) + .07)))
    elif tipo == 'canards':
        for sx in (-1, 1):
            for y0 in (.30, .40): v = s.B(np.array([[a, y0 + u] for a in np.linspace(W * .80, W * .80 + .32, 8)])); sweep(q, 'carbon', np.c_[sx * (v[:, 0] + .025), v[:, 1] + np.linspace(0, .05, 8), v[:, 2] + .01], rrect(.075, .008, .003, 2))
    elif tipo == 'gancho': X = W * .5; k = Mesh(); lathe(k, 'springred', [(.030, -.006), (.045, -.006), (.045, .006), (.030, .006), (.030, -.006)], 24); q.join(k.moved(rot('z', 90), (X, .33 + u, zf(X, .33 + u) + .035)))
    elif tipo == 'antifaz':  # frente negro alrededor de faros y parrilla
        k = Mesh(); y0 = L['yh']; hh = max(L['hls'].bounds[3] - y0, y0 - L['hls'].bounds[1]) + .022; g = box(0, y0 - hh, min(L['s1'] - .02, L['hls'].bounds[2] + .05), y0 + hh).intersection(box(0, 0, 99, float(s.rim_t(0.1)))).difference(L['hls'].buffer(.004)).difference(unary_union(L['opens'])); patch(k, 'trim', s.B, g, .045, .003, lambda p: p[0] < .002, depth=-.003); q.join(k); q.join(k.mirror())
    m.join(q)

def aplicar(s, M, L):
    st = s.st; lista = lambda k: [t for t in str(st.get(k) or '').split('+') if t]
    for t in lista('capot'): capot(s, M, t, L)
    for t in lista('escape'): escape(s, M, t, L)
    for t in lista('lado'): lado(s, M, t, L)
    for t in lista('techo2'): techo(s, M, t, L)
    for t in lista('atras'): cola(s, M, t, L)
    for t in lista('frente2'): trompa(s, M, t, L)
