"""Piezas propias de cada motor.  python motor.py [motor...]  ->  assets/motores/<motor>.glb
Cigüeñal = eje Z, frente = +Z. Las piezas de arriba se dibujan como banco derecho (escape hacia +X) con y = 0 en la base de la tapa."""
import time
from sdf import *
from scipy.interpolate import CubicSpline
from shapely.geometry import Polygon, Point, LineString, box as sbox
from shapely.ops import unary_union
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..'); ENG = json.load(open(ROOT + '/data/engines.json')); DIR = ROOT + '/assets/motores/'
THROWS = {4: [0, 180, 180, 0], 6: [0, 120, 240, 240, 120, 0], 8: [0, 90, 270, 180], 10: [0, 144, 216, 288, 72], 12: [0, 120, 240, 240, 120, 0]}
UPX = np.array([[0, -1., 0], [0, 0, 1], [-1, 0, 0]])  # texto acostado, se lee desde +X
SIDE = np.array([[0, 0, 1.], [0, 1, 0], [-1, 0, 0]])  # texto parado mirando a +X
ring = lambda g: np.array(g.exterior.coords)[:-1]
hull = lambda *c: unary_union([Point(x, y).buffer(r, 32) for x, y, r in c]).convex_hull

def hexa(r=.0065, h=.0055, mat='tornillo'):
    m = malla.Mesh(); malla.lathe(m, mat, [(1e-4, h + .0004), (r * .82, h), (r, h - .0009), (r, 0)], 6, 20); malla.lathe(m, mat, [(r * .9, .0016), (r * 1.4, .0011), (r * 1.4, -.0006)], 16, 30); return Out().join(m)
HEX = hexa()
def bolt(o, p, n=(0, 1, 0), k=1.0): return o.join(HEX.moved(aim(n) * k, p))
def lat(mat, prof, seg=36, M=None, t=(0, 0, 0), sharp=32): m = malla.Mesh(); malla.lathe(m, mat, prof, seg, sharp); return Out().join(m.moved(np.eye(3) if M is None else M, t))
ZX = rot('x', 90)  # Y -> Z
def flat(mat, poly, y0, y1, h=.03, side=None):
    """Chapa plana con agujeros en el plano XZ."""
    o = Out()
    for g in malla.polys(poly):
        P, T, R = malla.fill(g, h)
        for y, s in ((y1, 1), (y0, -1)):
            V = np.c_[P[:, 0], np.full(len(P), y), P[:, 1]]; a = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])[:, 1] * s; f = T.copy(); f[a < 0] = f[a < 0][:, ::-1]; o.put(mat, V, np.tile([0, s, 0], (len(V), 1)), f)
        for r in R:
            A, B = P[r], P[np.roll(r, -1)]; e = B - A; n = np.c_[e[:, 1], -e[:, 0]]; n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-9; md = (A + B) / 2 + n * 1e-4; s = np.array([-1. if g.contains(Point(q)) else 1. for q in md]); n *= s[:, None]; k = len(A); i = np.arange(k)
            V = np.vstack([np.c_[A[:, 0], np.full(k, y0), A[:, 1]], np.c_[B[:, 0], np.full(k, y0), B[:, 1]], np.c_[B[:, 0], np.full(k, y1), B[:, 1]], np.c_[A[:, 0], np.full(k, y1), A[:, 1]]]); N = np.tile(np.c_[n[:, 0], 0 * n[:, 0], n[:, 1]], (4, 1)); T2 = np.vstack([np.c_[i, i + k, i + 2 * k], np.c_[i, i + 2 * k, i + 3 * k]]); a = (np.cross(V[T2[:, 1]] - V[T2[:, 0]], V[T2[:, 2]] - V[T2[:, 0]]) * N[T2[:, 0]]).sum(1); T2[a < 0] = T2[a < 0][:, ::-1]; o.put(side or mat, V, N, T2)
    return o
_TX = {}
def letra(q, txt, size, depth, M, t):
    """Letras de fundición con bordes netos: van como malla aparte, no por el campo de distancias."""
    if (txt, size) not in _TX:
        from PIL import Image, ImageDraw, ImageFont
        from skimage.measure import find_contours
        ft = ImageFont.truetype(FONT, 220); b = ft.getbbox(txt); im = Image.new('L', (b[2] - b[0] + 20, b[3] - b[1] + 20)); ImageDraw.Draw(im).text((10 - b[0], 10 - b[1]), txt, font=ft, fill=255)
        a = np.asarray(im) / 255.; k = size / (b[3] - b[1]); g = Polygon()
        for c in find_contours(a, .5):
            if len(c) > 8: g = g.symmetric_difference(Polygon(np.c_[(c[:, 1] - a.shape[1] / 2) * k, (c[:, 0] - a.shape[0] / 2) * k]).buffer(0))
        _TX[txt, size] = g.simplify(size * .006).buffer(0)
    M = np.eye(3) if M is None else M; o = flat(q.mat, _TX[txt, size], -.0015, depth).moved(M @ ZX, t); q.extra = getattr(q, 'extra', []) + [o]
_mesh = Solid.mesh
def _con_letras(s, *a, **k):
    o = _mesh(s, *a, **k)
    for e in getattr(s, 'extra', []): o.join(e)
    return o
Solid.mesh = _con_letras
FONT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'assets', 'fonts', 'BarlowCondensed-Bold.ttf')
def coil(mat, r, wire, y0, y1, turns, t=(0, 0, 0), seg=14):
    n = int(turns * seg); a = np.linspace(0, 2 * np.pi * turns, n); u = np.linspace(0, 1, n); y = y0 + (y1 - y0) * np.clip((u - .06) / .88, 0, 1); m = malla.Mesh(); malla.sweep(m, mat, np.c_[np.cos(a) * r, y, np.sin(a) * r], circ(wire, 6)); return Out().join(m.moved(np.eye(3), t))
def gear(r, teeth, z0, z1, depth=.005, holes=0, hub=.018):
    a = []; 
    for i in range(teeth):
        for q, d in ((0, 0), (.22, 0), (.38, 1), (.62, 1), (.78, 0)): t = 2 * np.pi * (i + q) / teeth; a.append((np.cos(t) * (r - depth * .5 + depth * d), np.sin(t) * (r - depth * .5 + depth * d)))
    g = Polygon(a)
    for k in range(holes): t = 2 * np.pi * (k + .5) / holes; m = (r + hub) / 2; g = g.difference(Point(np.cos(t) * m, np.sin(t) * m).buffer((r - hub) * .27, 10))
    return flat('acero', g, z0, z1, .02).moved(np.array([[1., 0, 0], [0, 0, -1], [0, 1, 0]]) @ np.diag([1., 1, 1])).moved(np.diag([1., -1, 1]))
def chain(path, z, pitch=.0085):
    """Cadena de rodillos sobre un contorno cerrado."""
    l = LineString(list(path) + [path[0]]); n = int(round(l.length / pitch / 2)) * 2; o = Out(); Q = np.array([l.interpolate(k / n, normalized=True).coords[0] for k in range(n)])
    lk = Out(); m = malla.Mesh(); pl = unary_union([Point(-.00425, 0).buffer(.0034, 3), Point(.00425, 0).buffer(.0034, 3), sbox(-.004, -.0023, .004, .0023)]); W = np.array([[1., 0, 0], [0, 0, 1], [0, 1, 0]])
    for i in range(n):
        a, b = Q[i], Q[(i + 1) % n]; c = (a + b) / 2; t = np.arctan2(*(b - a)[::-1]); w = .0034 if i % 2 else .0024; R = rot('z', np.degrees(t))
        for s in (-1, 1): o.join(flat('cadena', pl, s * w - .0005, s * w + .0005, .05).moved(R @ W, (c[0], c[1], z)))
        m = malla.Mesh(); malla.lathe(m, 'cadena', [(.0021, -.0019), (.0021, .0019)], 6); o.join(m.moved(ZX, (a[0], a[1], z)))
    return o

class M_:
    def __init__(s, id):
        d = ENG[id]; s.id, s.d = id, d; s.bore, s.stroke, s.per, s.banks = d['bore'] / 1e3, d['stroke'] / 1e3, d['per_bank'], d['banks']; s.v = len(s.banks) > 1; s.sp = s.bore + .014; s.L = s.sp * s.per + .03; s.rod = s.stroke * 1.62; s.deck = s.stroke / 2 + s.rod + .034
        s.n = s.per * len(s.banks); s.hw = s.bore + .066; s.hl = s.L - .006; s.w = s.bore + .05; s.dohc = d.get('dohc', False); s.cz = [(s.per - 1) / 2 * s.sp - i * s.sp for i in range(s.per)]; s.mz = [(s.per / 2 - i) * s.sp for i in range(s.per + 1)]
        s.cam = (0, .128) if s.v else (-.083, .098) if s.bore > .09 else (-.08, .095); s.name = d['name'].split()[0].upper(); s.lit = d['name'].split()[1]; s.cols = s.per + 1
        s.cx = .034  # separación de los árboles de levas en la tapa
    def B(s, b): return rot('z', -s.banks[b])
    def top(s, o, b):  # de coordenadas de tapa a las del motor
        if s.v and b == 0: o = o.moved(np.diag([-1., 1, -1]))  # la misma tapa, dada vuelta
        R = s.B(b); return o.moved(R, R @ [0, s.deck + .0025, 0])
    def hb(s):  # tornillos de tapa
        return [(sd * (s.bore / 2 + .013), ((s.cols - 1) / 2 - j) * s.sp * s.per / (s.cols - 1) * .985) for j in range(s.cols) for sd in (-1, 1)]

    def block(s):
        d, L, w = s.deck, s.L, s.w; q = Solid('pintado'); cw = .27 if s.v else .235; hx = cw / 2 - .005; X = Out(); o_ = [-1, 1] if s.v else [1]
        q.add(ext([(-hx, -.045), (hx, -.045), (hx, .045), (.085 if not s.v else .10, .125), (-.085 if not s.v else -.10, .125), (-hx, .045)], -L / 2, L / 2, .006))
        for b in range(len(s.banks)):
            R = s.B(b); o = o_[b]; A = lambda p: p.at(R)
            q.add(A(box((0, (d + .05) / 2, 0), (s.bore + .020, d - .05, L - .006), .008)), .012)
            for z in s.cz: q.add(A(cyl((0, .05, z), (0, d - .008, z), s.bore / 2 + .0215, .004)), .010)
            q.add(A(box((0, d - .009, 0), (w + .012, .018, L), .003)), .007)
            for i in range(s.per - 1): q.add(A(box((o * (s.bore / 2 + .010), d * .62, s.cz[i] - s.sp / 2), (.018, d * .50, .007), .003)), .006)
            q.add(A(tube([(o * (s.bore / 2 + .020), d * .36, L / 2 - .015), (o * (s.bore / 2 + .020), d * .36, -L / 2 + .015)], .0085)), .007)
            yp = d * (.60 if s.v else .75)
            for z in s.cz: q.add(A(cyl((o * .02, yp, z), (o * (s.bore / 2 + .026), yp, z), .0255, .002)), .005); q.cut(A(cyl((o * (s.bore / 2 + .019), yp, z), (o * (s.bore / 2 + .05), yp, z), .0195)), .001, 'mec'); X.join(lat('laton', [(1e-4, .003), (.0155, .003), (.0185, .0055), (.0192, .0012)], 26, R @ aim((o, 0, 0)), R @ [o * (s.bore / 2 + .0185), yp, z]))
            for x, z in s.hb(): q.cut(A(cyl((x, d - .035, z), (x, d + .02, z), .0058)), .001)
            for z in s.cz:
                for x, dz in ((.40, .43), (-.40, .43), (.40, -.43), (-.40, -.43)): q.cut(A(cyl((x * (s.bore + .017), d - .03, z + dz * s.sp * .93), (x * (s.bore + .017), d + .02, z + dz * s.sp * .93), .0042)), .001)
        q.add(box((0, -.0405, 0), (cw + .024, .009, L + .002), .002), .004)
        for sx in (-1, 1):
            if s.v or sx > 0: q.add(tube([(sx * (hx - .004), .005, L / 2 - .02), (sx * (hx - .004), .005, -L / 2 + .02)], .007), .006)
            q.add(box((sx * (hx + .004), .022, L * .10), (.030, .058, .086), .005), .007)
            for y, z in ((.040, .028), (.040, -.028), (.005, 0)): q.cut(cyl((sx * (hx + .002), y, L * .10 + z), (sx * (hx + .05), y, L * .10 + z), .0052), .0008)
            q.cut(box((sx * (hx + .037), .022, L * .10), (.040, .09, .12)), .001, 'mec')
            for z in np.linspace(-L / 2 + .02, L / 2 - .02, s.per + 2): bolt(X, (sx * (cw / 2 + .003), -.0345, z), (0, 1, 0), .8)
        # Campana
        q.add(cyl((0, .03, -L / 2 - .018), (0, .03, -L / 2 + .004), .155, .003), .012)
        for k in range(8):
            a = np.radians(-14 + 208 / 7 * k); c = np.array([np.cos(a) * .156, np.sin(a) * .156 + .03]); q.add(cyl((*c, -L / 2 - .018), (*c, -L / 2 + .008), .0145, .003), .010); q.cut(cyl((*c, -L / 2 - .05), (*c, -L / 2 + .05), .0062), .001)
        q.cut(box((0, .03, -L / 2 - .058), (.6, .6, .08)), .001, 'mec')
        q.cut(cyl((0, 0, -L / 2 - .05), (0, 0, -L / 2 + .002), .10), .003, 'interior')
        if s.v:
            q.add(box((0, .085, 0), (.13, .15, L), .01), .014); yv = min(d * .72, .17); V = d * np.cos(np.radians(s.banks[1])) - .004; gx = max((d - .02) * np.sin(np.radians(s.banks[1])) - (w / 2) * np.cos(np.radians(s.banks[1])), .02)
            for sz in (-1, 1): q.add(box((0, (yv + V) / 2 - .02, sz * (L / 2 - .010)), (2 * gx + .05, V - yv + .05, .020), .003), .006)
            q.cut(box((0, yv + .06, 0), (max(2 * gx - .02, .03), .12, L - .055), .014), .008, 'interior')
            for b in (0, 1):
                t = np.radians(s.banks[b] * .62); u = np.array([np.sin(t), np.cos(t), 0]); c = np.array([*s.cam, 0])
                for i in range(s.per * 2): z = L / 2 - .045 - i * (L - .09) / (s.per * 2 - 1); p = c + [0, 0, z]; q.add(cyl(p + u * .02, p + u * .062, .0135, .002), .005); q.cut(cyl(p + u * .03, p + u * .1, .0098), .0008, 'mec'); X.join(lat('acero', [(1e-4, .058), (.005, .058), (.0065, .0605), (.0092, .0605), (.0092, .03)], 18, aim(u), p))
        else:
            cx = s.cam[0]; q.add(box((cx + .004, .102, 0), (.064, .105, L), .012), .010); q.add(box((cx - .005, .150, 0), (.060, .06, L - .03), .010), .012)
            q.add(cyl((-.095, .02, -L * .22), (-.119, .0243, -L * .22), .037, .002), .006)
            if not s.dohc:
                cv = cx - .043
                for z in (-L * .23, L * .23):
                    e = Solid('negro'); e.add(box((cv, .118, z), (.014, .058, L * .40), .003)); e.add(box((cv - .007, .118, z), (.010, .036, L * .34), .0035), .004); X.join(e.mesh(.0012, 3000)); bolt(X, (cv - .012, .118, z), (-1, 0, 0), .9)
        if s.v: q.add(cyl((-.115, .02, -L * .22), (-.136, .0238, -L * .22), .037, .002), .006)
        letra(q, '%s %s' % (s.name, s.lit), .017, .0016, SIDE, (hx, .028, -L * .20 if s.per < 5 else -L * .16))
        letra(q, '%d-%s' % (int(s.bore * 1e4), s.id[:2].upper()), .010, .0014, SIDE, (hx, .028, L * .36))
        q.add(cyl((.05, .055, L / 2 - .006), (.05, .055, L / 2 + .003), .012, .001), .004); q.cut(cyl((.05, .055, L / 2 - .02), (.05, .055, L / 2 + .02), .006))
        # Cortes
        for i in range(s.n): R = s.B(i // s.per); q.cut(cyl((0, .045, s.cz[i % s.per]), (0, d + .05, s.cz[i % s.per]), s.bore / 2).at(R), .0010, 'camisa')
        for z in s.cz: q.cut(box((0, -.012, z), (cw - .032, .140, s.sp - .026), .014), .003, 'interior')
        for z in s.mz: q.cut(box((0, -.025, z), (.135, .05, .04)), .001, 'mec')
        q.cut(cyl((0, 0, -L), (0, 0, L), .033), .0008, 'mec'); s.dohc or q.cut(cyl((*s.cam, -L), (*s.cam, L), .024), .0008, 'mec')
        for b in range(len(s.banks)): q.cut(box((0, d + .1, 0), (s.bore + .09, .2, L + .1)).at(s.B(b)), .0012, 'mec')
        q.cut(box((0, -.145, 0), (.6, .2, L + .3)), .0012, 'mec')
        return X.join(q.mesh(.0016, 36000 + 5000 * s.n, .05))

    def head(s):
        q = Solid('pintado'); hw, hl = s.hw, s.hl; X = Out(); D = s.dohc
        q.add(box((0, .032, 0), (hw - .014, .062, hl), .007)); q.add(box((0, .007, 0), (hw, .014, hl), .003), .005)
        rw = hw * (.90 if not D else .985); q.add(box((0, .072, 0), (rw, .036, hl), .007), .010)
        q.add(tube([(hw / 2 - .008, .012, hl / 2 - .02), (hw / 2 - .008, .012, -hl / 2 + .02)], .008), .005)
        for z in s.cz:
            zi, ze, zp = z - s.sp * .18, z + s.sp * .2, z - s.sp * .2
            q.add(box((-hw / 2 + .008, .042, zi), (.026, .054, .050), .008), .007); q.add(box((hw / 2 - .008, .036, ze), (.026, .048, .046), .008), .007)
            for dz in (-.0, ): pass
            if not D:
                u = np.array([.866, .5, 0]); p = np.array([hw / 2, .055, zp]); q.add(cyl(p - u * .035, p + u * .001, .0165, .002), .006); q.cut(cyl(p - u * .004, p + u * .03, .0125), .0008, 'mec'); q.cut(cyl(p - u * .02, p + u * .03, .007), .0008)
        for sx in (-1, 1): q.cut(box((sx * (hw / 2 + .052), .04, 0), (.102, .062, hl + .1)), .0010, 'mec')
        for z in s.cz:
            zi, ze = z - s.sp * .18, z + s.sp * .2
            q.cut(box((-hw / 2, .042, zi), (.05, .034, .026), .010), .001, 'interior'); q.cut(cyl((hw / 2 - .03, .040, ze), (hw / 2 + .02, .036, ze), .0135), .001, 'interior')
            for dy, dz in ((.019, .019), (-.019, -.019)): q.cut(cyl((-hw / 2 - .01, .042 + dy, zi + dz), (-hw / 2 + .02, .042 + dy, zi + dz), .0036), .0006); q.cut(cyl((hw / 2 + .01, .036 + dy * .85, ze + dz), (hw / 2 - .02, .036 + dy * .85, ze + dz), .0036), .0006)
        q.cut(box((0, .085, 0), (rw - .015, .050 if not D else .072, hl - .018), .012), .004, 'interior')
        for sz in (-1, 1):
            for x in (-.35, .35): q.add(cyl((x * hw, .028, sz * (hl / 2 - .01)), (x * hw, .028, sz * (hl / 2 + .001)), .0115, .001), .004); q.cut(cyl((x * hw, .028, sz * (hl / 2 - .015)), (x * hw, .028, sz * (hl / 2 + .02)), .005), .0006)
        yb = .087 if not D else .057
        for x, z in s.hb(): q.add(cyl((x, .02, z), (x, yb, z), .0135), .005)
        if D:
            for z in s.cz:
                for sx in (-1, 1):
                    q.add(box((sx * s.cx, .068, z), (.050, .060, .017), .003), .005)
                    for dz in (-.25, .25): q.add(cyl((sx * s.cx, .03, z + dz * s.sp), (sx * s.cx, .064, z + dz * s.sp), .0185, .001), .004); q.cut(cyl((sx * s.cx, .045, z + dz * s.sp), (sx * s.cx, .09, z + dz * s.sp), .0156), .0006, 'mec')
                    for dx in (-.017, .017): q.cut(cyl((sx * s.cx + dx, .06, z), (sx * s.cx + dx, .1, z), .0036), .0006)
                q.add(cyl((0, .02, z), (0, .092, z), .0165), .004); q.cut(cyl((0, .022, z), (0, .12, z), .0118), .0008, 'mec')
            for sx in (-1, 1): q.cut(cyl((sx * s.cx, .087, -hl), (sx * s.cx, .087, hl), .0128), .0007, 'mec')
        else:
            for i in range(s.per * 2):
                z = s.cz[i // 2] + s.sp * (.22 if i % 2 == 0 else -.22); q.add(cyl((.024, .05, z), (.024, .0715, z), .0165, .001), .004); q.cut(cyl((-.025, .04, z), (-.025, .09, z), .0062), .001)
            for z in s.cz: q.add(box((0, .08, z), (.022, .050, .015), .003), .006)
        q.cut(box((0, .137, 0), (hw + .1, .100, hl + .1)) if D else box((0, .137, 0), (hw + .1, .100, hl + .1)), .0010, 'mec') if D else [q.cut(box((sx * hw * .45, .137, 0), (hw * .9 - .030, .100, hl + .1)), .0010, 'mec') for sx in (-1, 1)]
        for z in s.cz: q.cut(box((0, 0, z), (s.bore * .66, .026, s.bore * .84), .012), .001, 'interior')
        q.cut(box((0, -.05, 0), (hw + .1, .1, hl + .1)), .0010, 'mec')
        letra(q, s.id[:3].upper() + '%d' % int(s.bore * 1e3), .009, .0012, SIDE, (hw / 2 - .0035, .066 if D else .0, 0)) if D else letra(q, '%d' % int(s.bore * 1e3), .009, .0012, None, (0, .035, hl / 2))
        return X.join(q.mesh(.0014, 18000 + 3000 * s.per))

    def valves(s):
        """Resortes, balancines y varillas, o botadores si los árboles van en la tapa."""
        o = Out()
        if s.dohc:
            for z in s.cz:
                for sx in (-1, 1):
                    for dz in (-.25, .25): t = (sx * s.cx, 0, z + dz * s.sp); o.join(lat('acero', [(1e-4, .0722), (.0135, .0722), (.0150, .0710), (.0150, .048)], 26, None, t))
            return o
        m = malla.Mesh(); malla.lathe(m, 'acero', [(1e-4, s.hl / 2 - .022), (.0068, s.hl / 2 - .022), (.008, s.hl / 2 - .0235), (.008, -s.hl / 2 + .0235), (.0068, -s.hl / 2 + .022), (1e-4, -s.hl / 2 + .022)], 20); o.join(m.moved(ZX, (0, .1055, 0)))
        r = Solid('balancin'); r.add(cyl((0, 0, -.0085), (0, 0, .0085), .0128, .001)); r.add(box((.013, -.001, 0), (.030, .010, .011), .003), .008); r.add(box((-.013, .001, 0), (.030, .011, .012), .003), .008); r.add(cyl((.0245, -.004, -.006), (.0245, -.004, .006), .0052, .001), .004); r.add(cyl((-.025, -.004, 0), (-.025, .008, 0), .0062, .001), .004); r.cut(box((.005, .014, 0), (.030, .008, .006), .002), .001); R = r.mesh(.0007, 1500)
        for z in s.cz: bolt(o, (0, .1125, z), (0, 1, 0), 1.0)
        for i in range(s.per * 2):
            z = s.cz[i // 2] + s.sp * (.22 if i % 2 == 0 else -.22); t = (.024, 0, z)
            o.join(coil('resorte', .0118, .0019, .0735, .0985, 5.2, t), coil('acero', .0078, .0012, .0730, .0985, 6.5, t, 10)); o.join(lat('acero', [(.004, .1035), (.0075, .1030), (.0132, .1005), (.0137, .0990), (.0132, .0982)], 24, None, t), lat('laton', [(.0036, .1040), (.0062, .1040), (.0066, .1030)], 16, None, t), lat('acero', [(1e-4, .1062), (.0032, .1062), (.0036, .1055), (.0036, .070)], 14, None, t))
            o.join(R.moved(rot('z', -5 if i % 2 else 3), (0, .1055, z))); o.join(lat('acero', [(1e-4, .125), (.0030, .125), (.0034, .1240), (.0034, .117)], 12, None, (-.025, -.003, z)), lat('tornillo', [(1e-4, .1165), (.0062, .1165), (.0062, .1115)], 6, None, (-.025, -.001, z), 20)); o.join(lat('acero', [(.0040, .1005), (.0036, .096), (.0036, -.01)], 12, None, (-.025, 0, z)))
        return o

    def camshaft(s):
        def one(L, js, lobes, r=.0115, base=.0150, lift=.0080, jr=.0225):
            q = Solid('fund'); q.add(cyl((0, 0, -L / 2), (0, 0, L / 2), r, .001))
            for z in js: q.add(cyl((0, 0, z - .0075), (0, 0, z + .0075), jr, .0008), .0012, 'mec')
            a = np.linspace(0, 2 * np.pi, 40, endpoint=False); e = base + lift * np.exp(-(np.angle(np.exp(1j * (a - np.pi / 2))) / .62) ** 2); P = np.c_[np.cos(a) * e, np.sin(a) * e]
            for z, t in lobes: q.add(ext(P @ rot('z', t)[:2, :2].T, z - .0068, z + .0068, .0008), .0012, 'mec')
            return q.mesh(.0009, 5200 + 420 * len(lobes))
        if s.dohc:
            fire = {4: [0, 180, 90, 270], 3: [0, 120, 240], 5: [0, 144, 288, 72, 216], 6: [0, 240, 120, 300, 60, 180]}[s.per]; o = Out()
            for sx in (-1, 1): o.join(one(s.hl + .012, s.cz, [(z + dz * s.sp, fire[i] + sx * 52) for i, z in enumerate(s.cz) for dz in (-.25, .25)], .0105, .0150, .0078, .0124).moved(None, (sx * s.cx, .087, .008)))
            return o
        n = s.per * 2; return one(s.L + .02, [z * .95 for z in s.mz], [(s.L / 2 - .03 - i * (s.L - .06) / (n - 1), i * 137.) for i in range(n)])
    def camcap(s):
        """Puente de los dos árboles de levas; se atornilla sobre la tapa, uno por cilindro."""
        q = Solid('alu')
        for sx in (-1, 1):
            q.add(cyl((sx * s.cx, .087, -.008), (sx * s.cx, .087, .008), .0195, .002)); q.add(box((sx * s.cx, .093, 0), (.050, .012, .016), .0025), .004)
            for dx in (-.017, .017): q.add(cyl((sx * s.cx + dx, .088, 0), (sx * s.cx + dx, .0990, 0), .0078, .0008), .003)
            q.add(cyl((sx * s.cx, .10, 0), (sx * s.cx, .1085, 0), .0045, .001), .003); q.cut(cyl((sx * s.cx, .087, -1), (sx * s.cx, .087, 1), .0126), .0006, 'mec')
        q.cut(box((0, .037, 0), (.3, .1, .1)), .0006, 'mec'); return q.mesh(.0008, 3200)

    def crank(s):
        q = Solid('fund'); L = s.L; r = s.stroke / 2; T = THROWS[s.n]
        q.add(cyl((0, 0, L / 2 - .012), (0, 0, L / 2 + .045), .0205, .001), .001, 'mec'); q.add(cyl((0, 0, L / 2 - .02), (0, 0, L / 2 + .008), .030, .001), .001, 'mec'); q.add(cyl((0, 0, -L / 2 - .018), (0, 0, -L / 2 + .003), .042, .0015), .001, 'mec')
        for i in range(s.per):
            a = np.radians(T[i % len(T)]); z = s.cz[i]; pin = np.array([np.sin(a), np.cos(a)]) * r; k = np.linspace(0, np.pi, 14); w = [(np.cos(t) * .034, np.sin(t) * .034 + r) for t in k]; g = np.radians(np.linspace(202, 338, 16)); w += [(np.cos(t) * (r + .026), np.sin(t) * (r + .026)) for t in g]
            W = np.array(w) @ rot('z', -np.degrees(a))[:2, :2].T
            for sd in (-1, 1): zc = z + sd * (s.sp / 2 - .0215); q.add(ext(W, zc - .0068, zc + .0068, .003), .003)
            q.add(cyl((*pin, z - s.sp / 2 + .022), (*pin, z + s.sp / 2 - .022), .0250), .003, 'mec')
        for z in s.mz: q.add(cyl((0, 0, z - .0165), (0, 0, z + .0165), .0300), .003, 'mec')
        for z in s.mz: q.cut(cyl((0, .02, z), (0, .05, z), .0028), .0015)
        for i in range(s.per): a = np.radians(T[i % len(T)]); u = np.array([np.sin(a), np.cos(a)]); p = u * r; q.cut(cyl((*(p + u * .015), s.cz[i]), (*(p + u * .04), s.cz[i]), .0028), .0015)
        for k in range(6): a = k * np.pi / 3; q.cut(cyl((np.cos(a) * .03, np.sin(a) * .03, -L / 2 - .05), (np.cos(a) * .03, np.sin(a) * .03, -L / 2 - .004), .0045), .0006)
        return q.mesh(.0012, 9000 + 2600 * s.per)

    def rodm(s, hbeam=False):
        R = s.rod; q = Solid('biela'); q.add(cyl((0, 0, -.0105), (0, 0, .0105), .0340, .001)); q.add(cyl((0, R, -.0115), (0, R, .0115), .0172, .001), .008); q.add(ext([(-.0165, .022), (.0165, .022), (.0105, R - .008), (-.0105, R - .008)], -.0075, .0075, .001), .008)
        for sx in (-1, 1): q.add(box((sx * .0310, .010, 0), (.0195, .030, .0200), .003), .005); q.cut(cyl((sx * .031, -.02, 0), (sx * .031, .05, 0), .0043), .0006)
        t = (R - .052) / 2 + .030
        if hbeam:
            for sx in (-1, 1): q.cut(ext([(sx * .0055, .044), (sx * .03, .044), (sx * .03, R - .026), (sx * .0045, R - .026)], -.0040, .0040, .0015), .003)
        else:
            for sz in (-1, 1): q.cut(ext([(-.0105, .042), (.0105, .042), (.0062, R - .026), (-.0062, R - .026)], sz * .0030, sz * .02, .0015), .003)
        q.cut(cyl((0, 0, -.1), (0, 0, .1), .0266), .0006, 'mec'); q.cut(cyl((0, R, -.1), (0, R, .1), .0116), .0006, 'laton'); q.cut(box((0, -.05, 0), (.2, .1, .1)), .0006, 'mec')
        for sz in (-1, 1): q.cut(box((0, 0, sz * .0600), (.11, .12, .0992)), .0008, 'mec')
        return q.mesh(.0008, 4200)
    def rodcap(s):
        q = Solid('biela'); q.add(cyl((0, 0, -.0105), (0, 0, .0105), .0330, .001))
        for sx in (-1, 1): q.add(box((sx * .0310, -.017, 0), (.0195, .038, .0200), .003), .006)
        q.add(box((0, -.033, 0), (.030, .010, .010), .003), .005); q.cut(cyl((0, 0, -.1), (0, 0, .1), .0266), .0006, 'mec'); q.cut(box((0, .05, 0), (.2, .1, .1)), .0006, 'mec')
        for sx in (-1, 1): q.cut(box((sx * .034, -.056, 0), (.024, .040, .1)), .0008, 'mec')
        return q.mesh(.0008, 2200)
    def piston(s, dome):
        r = s.bore / 2 - .0009; g = [.0100, .0165, .0230]; P = [(0, -.028), (r, -.028), (r, g[0])]
        q = Solid('piston'); pr = [(0, -.028), (r, -.028), (r, .0325), (0, .0325)]
        if dome > .001: pr = [(0, -.028), (r, -.028), (r, .0325), (r * .82, .0325), (r * .58, .0325 + dome), (0, .0325 + dome)]
        q.add(rev(pr), .001, 'mec'); 
        for y in g: q.cut(rev([(r - .0040, y), (r + .01, y), (r + .01, y + .0022), (r - .0040, y + .0022)]), .0003)
        for sz in (-1, 1): q.cut(box((0, -.018, sz * (r + .012)), (r * 1.25, .044, .052), .006), .003); 
        q.cut(rev([(0, -.05), (r - .0055, -.05), (r - .007, .002), (r * .5, .022), (0, .024)]), .003); 
        for sz in (-1, 1): q.add(cyl((0, 0, sz * .013), (0, 0, sz * (r - .013)), .0175, .001), .005); q.add(box((0, .012, sz * r * .40), (.024, .022, r * .5), .004), .004)
        q.cut(cyl((0, 0, -1), (0, 0, 1), .0114), .0006, 'mec')
        if dome <= .001: q.cut(rev([(0, .0285), (r * .55, .0285), (r * .66, .05), (0, .05)]), .003, 'mec')
        for sz in (-1, 1): q.cut(cyl((.010, .0305 + dome * .2, sz * r * .44), (.010, .08, sz * r * .44), r * .40), .0012, 'mec')
        o = q.mesh(.0008, 6500)
        for k, y in enumerate(g): o.join(lat('aro', [(r - .003, y + .0004), (r + .0006, y + .0004), (r + .0006, y + .0018), (r - .003, y + .0018)], 56))
        o.join(lat('acero', [(.0055, r - .006), (.0098, r - .006), (.0112, r - .0072), (.0112, -r + .0072), (.0098, -r + .006), (.0055, -r + .006), (.0055, r - .006)], 24, ZX)); return o

    def cams(s, b):  # centro del engranaje de levas en el frente, en coordenadas del motor
        if not s.dohc: return np.array(s.cam)
        m = -1 if s.v and b == 0 else 1; return (s.B(b) @ [m * s.cx, s.deck + .0895, 0])[:2]
    def timing(s, double):
        z = s.L / 2 + .014; o = Out(); nb = range(len(s.banks)) if s.dohc else (0,); zs = [z - .0045, z + .0055] if s.v and s.dohc else [z]
        for b in nb:
            c = s.cams(b); zc = zs[b]; rows = (-.0042, .0042) if double else (0,)
            for dz in rows: o.join(gear(.0265, 18, zc + dz - .0016, zc + dz + .0016, .005)); o.join(gear(.0535, 36, zc + dz - .0016, zc + dz + .0016, .005, 5).moved(None, (*c, 0)))
            o.join(lat('acero', [(.0225, -.006), (.0225, .006)], 28, ZX, (0, 0, zc)), lat('fund', [(1e-4, .0065), (.017, .0065), (.019, .005), (.019, -.006)], 28, ZX, (*c, zc))); bolt(o, (*c, zc + .0065), (0, 0, 1), 1.5)
            path = ring(hull((0, 0, .0275), (*c, .0545)))
            for dz in rows: o.join(chain(path, zc + dz))
            if s.dohc:
                m = -1 if s.v and b == 0 else 1; R = s.B(b)
                for sx in (-1, 1): p = R @ [sx * s.cx, s.deck + .0895, 0]; o.join(gear(s.cx - .0005, 30, z - .0145, z - .0080, .004).moved(rot('z', 6 if sx > 0 else 0), (p[0], p[1], 0)))
                p = R @ [-m * s.cx, s.deck + .0895, 0]; bolt(o, (p[0], p[1], z - .008), (0, 0, 1), 1.4)
            # patín tensor
            t = c / np.linalg.norm(c); nn = np.array([-t[1], t[0]]); L = np.linalg.norm(c); a = [t * L * f + nn * (.0275 + .027 * f + .006 + .003 * np.sin(np.pi * (f - .2) / .6)) for f in np.linspace(.22, .78, 9)]; m_ = malla.Mesh(); malla.sweep(m_, 'plast', np.c_[a, np.full(9, zc)], rrect(.006, .010, .002, 2)); o.join(m_)
        return o
    def tcover_shape(s):
        cr = [(0, -.028, .06), (-.085, -.030, .014), (.085, -.030, .014)]
        if not s.dohc: c = s.cam; g = hull((*c, .066), *cr)
        else:
            g = hull(*cr, (0, 0, .066))
            for b in range(len(s.banks)):
                R = s.B(b); q = [(R @ [x, s.deck + y, 0])[:2] for x, y in ((-.045, .084), (.045, .084))]; c = s.cams(b); g = g.union(hull((0, 0, .05), (*q[0], .052), (*q[1], .052), (*c, .068)))
            if s.v: g = g.buffer(.05).buffer(-.05)
        return g.intersection(sbox(-1, -.043, 1, 1))
    def tcover(s):
        z0 = s.L / 2 + .001; g = s.tcover_shape(); D = s.dohc; h = .034 if not D else .038; z1 = s.L / 2 + h; X = Out(); q = Solid('alu'); q.add(ext(ring(g.buffer(-.006, join_style=1)), z0, z1 - .002, .007)); q.add(ext(ring(g), z0, z0 + .007, .0015), .003)
        q.cut(ext(ring(g.buffer(-.012)), z0 - .01, z1 - .008, .004), .001, 'interior')
        q.add(cyl((0, 0, z0 + .006), (0, 0, z1 + .010), .043, .003), .006); q.add(cyl((0, 0, z0), (0, 0, z1 + .012), .036, .002), .003)
        for b in range(len(s.banks) if D else 1):
            c = s.cams(b); q.add(cyl((*c, z1 - .008), (*c, z1 + .003), .036, .003), .006); q.cut(cyl((*c, z1 + .001), (*c, z1 + .02), .026), .002); t = c / np.linalg.norm(c)
            for k in (-.020, 0, .020): n = np.array([-t[1], t[0]]) * k; q.add(tube([(*(t * .046 + n), z1 - .002), (*(c - t * .036 + n), z1 - .002)], .0032), .004)
        l = g.buffer(-.002).exterior; n = int(l.length / .075)
        for k in range(n):
            p = np.array(l.interpolate((k + .5) / n, normalized=True).coords[0]); u = np.array(g.centroid.coords[0]) - p; p = p + u / np.linalg.norm(u) * .0055; q.add(cyl((*p, z0), (*p, z0 + .013), .0088, .001), .003); bolt(X, (*p, z0 + .013), (0, 0, 1), .85)
        q.cut(cyl((0, 0, z0 - .1), (0, 0, z0 + .1), .029), .0006, 'mec'); q.add(ext([(.046, .020), (.075, .045), (.078, .041), (.050, .014)], z1 - .002, z1 + .004, .001), .002)
        X.join(lat('goma', [(.0215, .004), (.0285, .0055), (.0300, .003), (.0300, -.004)], 32, ZX, (0, 0, z1 + .008))); letra(q, s.lit, .016, .0014, None, (s.cams(0)[0] * .5 + (0 if not s.v or not D else .0), s.cams(0)[1] * .5, z1 - .001)) if not D else None
        return X.join(q.mesh(.0012, 10000 if not D else 42000 if s.v else 26000))

    def pan(s, deep):
        L = s.L; pw = .27 if s.v else .235; dp = .185 if deep else .15; q = Solid('carter'); X = Out(); q.add(box((0, -.0545, 0), (pw + .022, .005, L + .006), .0015))
        side = [(-L / 2 + .006, -.050), (L / 2 - .006, -.050), (L / 2 - .014, -.102), (L * .13, -.116), (L * .05, -.055 - dp + .012), (L * .02, -.055 - dp), (-L / 2 + .035, -.055 - dp), (-L / 2 + .014, -.055 - dp + .014)]
        W = np.array([[0, 0, 1.], [0, 1, 0], [1, 0, 0]]); q.add(ext(side, -pw / 2 + .006, pw / 2 - .006, .013).at(W), .006)
        for k in np.linspace(-.42, -.02, 5): 
            for sx in (-1, 1): q.add(tube([(sx * (pw / 2 - .0075), -.075, L * k), (sx * (pw / 2 - .0075), -.055 - dp + .03, L * k)], .0045), .005) if not deep else [q.add(box((sx * (pw / 2 - .002), -.055 - dp * .55, L * k), (.018, dp * .62, .0035), .001), .002)]
        for x in (-.05, 0, .05): q.add(tube([(x, -.055 - dp + .001, -L / 2 + .06), (x, -.055 - dp + .001, -.01)], .004), .005)
        q.add(cyl((0, -.055 - dp - .002, -L * .25), (0, -.055 - dp + .01, -L * .25), .017, .001), .003)
        o = q.mesh(.0014, 7500); bolt(o, (0, -.055 - dp - .002, -L * .25), (0, -1, 0), 1.6)
        for sx in (-1, 1):
            for z in np.linspace(-L / 2 + .02, L / 2 - .02, s.per + 3): bolt(o, (sx * (pw / 2 + .003), -.0575, z), (0, -1, 0), .85)
        return o.join(flat('junta', sbox(-pw / 2 - .012, -L / 2 - .004, pw / 2 + .012, L / 2 + .004), -.0515, -.0455, .05))

    def gasket(s):
        hw, hl = s.hw, s.hl; g = sbox(-hw / 2 + .003, -hl / 2, hw / 2 - .003, hl / 2).buffer(-.006).buffer(.006)
        g = g.difference(unary_union([Point(0, z).buffer(s.bore / 2 + .001, 28) for z in s.cz] + [Point(x, z).buffer(.0065, 10) for x, z in s.hb()] + [Point(sx * (s.bore + .017) * .40, z + sz * s.sp * .4).buffer(.0042, 8) for z in s.cz for sx in (-1, 1) for sz in (-1, 1)])); o = flat('junta', g, -.0024, -.0002, .03)
        for z in s.cz: o.join(lat('acero', [(s.bore / 2 - .0003, -.0025), (s.bore / 2 - .0003, .0002), (s.bore / 2 + .0032, .0002)], 56, None, (0, 0, z)))
        return o

    def cover(s, cap=False):
        q = Solid('tapa'); X = Out(); hw, hl = s.hw, s.hl; TX = UPX; y0 = .0875
        if s.dohc:
            q.add(box((0, y0 + .006, 0), (hw * .985, .013, hl), .003)); 
            for sx in (-1, 1): q.add(cyl((sx * s.cx, y0 + .004, -hl / 2 + .004), (sx * s.cx, y0 + .004, hl / 2 - .004), .0365, .008), .010)
            q.add(box((0, y0 + .012, 0), (hw * .82, .030, hl - .01), .008), .008)
            q.cut(box((0, y0 + .048, 0), (.031, .044, hl - .05), .008), .003)
            for z in s.cz: q.add(cyl((0, y0 + .01, z), (0, y0 + .031, z), .0145, .001), .003); q.cut(cyl((0, y0 + .012, z), (0, y0 + .1, z), .0105), .0008)
            for sx in (-1, 1):
                for k in (-1, 0, 1): q.add(tube([(sx * (s.cx + k * .010 + sx * .004), y0 + .0395 - abs(k) * .0022 - (.0015 if k == sx else 0), hl * .12), (sx * (s.cx + k * .010 + sx * .004), y0 + .0395 - abs(k) * .0022, -hl / 2 + .03)], .0016), .0015) if False else None
            letra(q, s.name, .017, .0022, TX, (s.cx, y0 + .0395, -hl * .05)); letra(q, '%dV' % (s.n * 4), .017, .0022, TX, (-s.cx, y0 + .0395, -hl * .05)); cy = y0 + .040; cxp = -s.cx; edge = hw * .47; yb = y0 + .0125
        else:
            w = hw * .88; P = [(-w * .455, y0), (w * .455, y0), (w * .44, y0 + .036), (w * .30, y0 + .058), (-w * .30, y0 + .058), (-w * .44, y0 + .036)]
            q.add(ext(P, -hl / 2 + .006, hl / 2 - .006, .014)); q.add(box((0, y0 + .0035, 0), (w + .004, .006, hl), .0025), .006)
            for x in (-.27, .27): q.add(tube([(w * x, y0 + .0575, -hl / 2 + .035), (w * x, y0 + .0575, hl / 2 - .035)], .0035), .004)
            letra(q, s.name, .018 if hw > .14 else .015, .0022, TX, (0, y0 + .058, -hl * .10)); cy = y0 + .058; cxp = 0; edge = w * .5 - .003; yb = y0 + .0065
        if not cap: X.join(q.mesh(.0011, 13000 if not s.dohc else 17000))
        for k in range(3 + (s.per > 4)):
            for sx in (-1, 1): bolt(X, (sx * edge, yb, (k / (2 + (s.per > 4)) - .5) * (hl - .045)), (0, 1, 0), .8)
        if not cap: return X.join(flat('junta', sbox(-edge - .003, -hl / 2, edge + .003, hl / 2).difference(sbox(-edge + .008, -hl / 2 + .012, edge - .008, hl / 2 - .012)), y0 - .0012, y0 + .0008, .05))
        X = Out(); c = Solid('plast'); c.add(cyl((0, 0, 0), (0, .015, 0), .0205, .003))
        for k in range(12): a = k * np.pi / 6; c.add(cyl((np.cos(a) * .0205, .001, np.sin(a) * .0205), (np.cos(a) * .0205, .0135, np.sin(a) * .0205), .0025, .001), .001)
        letra(c, 'ACEITE', .0062, .0012, TX, (0, .015, 0)); return X.join(lat('acero', [(.0225, .0025), (.0225, -.004)], 30, None, (cxp, cy, hl * .34)), c.mesh(.0007, 2600).moved(None, (cxp, cy, hl * .34)))

    def carb(s): return np.array([0, s.deck * .707 + .155, 0]) if s.v else np.array([-s.bore / 2 - .135, s.deck + .105, 0])
    def intake(s, single):
        q = Solid('alu'); c = s.carb(); X = Out(); hw = s.hw; r = .0205 if single else .0185; pl = .17 if s.v or single else .13; yp = c[1] - .034
        q.add(box((c[0], yp, 0), (.088 if s.v else .076, .044, pl), .016)); q.add(box((c[0], c[1] - .0055, 0), (.112, .011, pl + .004), .004), .008)
        ports = []
        for b in range(len(s.banks)):
            R = s.B(b); o = 1 if not s.v else (-1, 1)[b]; A = lambda x, y, z: R @ [x, y + s.deck + .0025, z]
            for z in s.cz:
                zi = z - s.sp * .18 * (o if s.v else 1); p = A(-o * (hw / 2 + .001), .042, zi); u = R @ [-o, 0.10, 0]; e = np.array([c[0] + np.clip(p[0] - c[0], -.030, .030), yp - .002, np.clip(zi * .52, -pl / 2 + .022, pl / 2 - .022)])
                md = p + u * .040; q.add(tube([p + u * .002, md, (md * .45 + e * .55) + [0, .006 if single else -.004, 0], e], r, r * 1.08), .012); q.add(box((0, 0, 0), (.010, .052, .050), .004).at(R, A(-o * (hw / 2 + .0062), .042, zi)), .004)
                for dy, dz in ((.019, .019), (-.019, -.019)): q.add(cyl((0, 0, 0), (-o * .009, 0, 0), .0085, .001).at(R, A(-o * (hw / 2 + .006), .042 + dy, zi + dz)), .002); bolt(X, A(-o * (hw / 2 + .0155), .042 + dy, zi + dz), R @ [-o, 0, 0], .75)
            q.add(box((0, 0, 0), (.009, .030, s.hl - .03), .003).at(R, A(-o * (hw / 2 + .0058), .040, 0)), .004)
            q.cut(box((0, 0, 0), (.1, .2, 1)).at(R, A(-o * (hw / 2 - .0494), .04, 0)), .0006, 'mec') if False else None
        if s.v:
            yt = s.deck * np.cos(np.radians(s.banks[1])) + .010; g = abs((s.B(1) @ [-(hw / 2 + .006), s.deck + .035, 0])[0]); y1 = (s.B(1) @ [-(hw / 2 + .006), s.deck + .030, 0])[1]
            q.add(box((0, y1 - .004, 0), (2 * g, .012, s.L - .03), .004), .008)
            if not single:
                for k in np.linspace(-.36, .36, 5): q.add(box((0, y1 + .008, s.L * k), (2 * g - .02, .02, .008), .003), .006)
            zf = s.L / 2 - .045; q.add(tube([(-g + .01, y1 + .004, zf), (0, y1 + .010, zf), (g - .01, y1 + .004, zf)], .015), .008); q.add(cyl((0, y1 + .005, zf), (0, y1 + .042, zf), .021, .002), .008); q.add(cyl((0, y1 + .036, zf), (0, y1 + .044, zf), .029, .001), .003); q.add(tube([(0, y1 + .045, zf), (0, y1 + .068, zf + .008), (0, y1 + .080, zf + .035), (0, y1 + .082, zf + .060)], .0165), .005); q.add(tor((0, y1 + .082, zf + .055), (0, 0, 1), .0160, .0022), .002)
            for sx in (-1, 1): bolt(X, (sx * .0235, y1 + .044, zf), (0, 1, 0), .8)
        nb = 2 if pl > .15 else 1; q.cut(box((c[0], c[1], 0), (.056, .03, pl - .05), .012), .001, 'interior'); q.cut(box((c[0], c[1] + .05, 0), (.2, .1, .4)), .0008, 'mec')
        for sx in (-1, 1):
            for sz in (-1, 1): X.join(lat('acero', [(1e-4, .024), (.0032, .024), (.0036, .022), (.0036, -.004)], 12, None, (c[0] + sx * .045, c[1], sz * (pl / 2 - .010))))
        for z in (-.4, .4): q.add(cyl((c[0], yp - .01, pl * z), (c[0] + (.02 if s.v else -.045), yp + .002, pl * z), .0075, .001), .003)
        return X.join(q.mesh(.0012, 30000 if s.v else 20000))

    def header(s, b, tub):
        """En coordenadas del motor."""
        q = Solid('inox' if tub else 'caliente'); X = Out(); R = s.B(b); o = 1 if not s.v else (-1, 1)[b]; hw = s.hw; A = lambda x, y, z: R @ [o * x, y + s.deck + .0025, z]; out = R @ [o, 0, 0]
        ex = abs((R @ [o * (hw / 2 + .11), s.deck, 0])[0]); end = np.array([o * (ex if s.v else .245), -.03 if tub else .10, -s.L / 2 + .02]); per = s.per; T = s.d.get('turbo')
        if T: end = np.array([.265, .135 if tub else .10, -s.L / 2 + (.10 if tub else .02)])
        for i, z in enumerate(s.cz):
            ze = z + s.sp * .2 * (o if s.v else 1); p = A(hw / 2 + .002, .036, ze); q.add(box((0, 0, 0), (.009, .044, .046), .004).at(R, A(hw / 2 + .0062, .036, ze)), .003)
            for dy in (.0162, -.0162): q.add(cyl((0, 0, 0), (o * .010, 0, 0), .0088, .001).at(R, A(hw / 2 + .005, .036 + dy, ze + dy * 1.18)), .002); bolt(X, A(hw / 2 + .0155, .036 + dy, ze + dy * 1.18), out, .8)
            if tub:
                sp = np.array([(i % 2 - .5) * .034, (i // 2 - (per / 2 - 1) / 2) * .034, .05]); P = [p, p + out * .05, p + out * .078 + [0, -.05, -.02], end + sp + [0, .03, .05], end + sp * [.6, .6, 0]]; q.add(tube(P, .0162, sub=7), .0015); q.add(tor(p + out * .012, out, .0165, .0026), .002)
            else: q.add(tube([p, p + out * .030, p + out * .050 + [0, -.014, -.012]], .0205, .0215), .012)
        if tub: q.add(cyl(end + [0, .0, .012], end + [0, -.012, -.065], .046, .002, .030), .004); q.add(cyl(end + [0, -.012, -.065], end + [0, -.02, -.14], .030, .001) if not T else tube([end + [0, -.012, -.055], end + [0, -.018, -.085], end + [0, -.045, -.105], end + [0, -.085, -.107]], .0275, sub=7), .002); q.add(tor(end + [0, -.012, -.065], (0, 0, 1), .0300, .0028), .002) if not T else q.add(tor(end + [0, -.012, -.05], (0, 0, 1), .0300, .0028), .002); f = end + [0, -.02, -.14]; q.add(ext(ring(hull((0, .046, .012), (-.040, -.023, .012), (.040, -.023, .012))), -.005, .005, .001).at(None, f), .002)
        else:
            a = A(hw / 2 + .052, .020, s.cz[0] + s.sp * .2 * (o if s.v else 1)); z = A(hw / 2 + .052, .010, s.cz[-1]); q.add(tube([a, (a + z) / 2, z, end + [0, .035, .010], end + [0, -.045, -.025]], .0245, .030, 8), .014); f = end + [0, -.05, -.027]
            q.add(ext(ring(hull((0, .046, .013), (-.040, -.023, .013), (.040, -.023, .013))), -.006, .006, .001).at(aim((0, 1, .25)) @ rot('x', -90), f), .004)
            for k in (.25, .5, .75): m = a * (1 - k) + z * k; q.add(tor(m, (z - a) / np.linalg.norm(z - a), .0262, .0028), .004)
        return X.join(q.mesh(.0014, 14000 if tub else 9000))

    def turbo(s):
        """Turbo colgado del múltiple: caracol de escape, cuerpo, compresor y el caño de aire hasta el carburador."""
        f = np.array([.265, .05, -s.L / 2 - .007]); c = f + [0, -.066, 0]; X = Out()
        def snail(q, c, R, r0, r1, a0, sg, out):  # voluta que crece hasta la salida
            t = np.linspace(0, 1, 22); a = a0 + sg * t * 2 * np.pi * .93; P = np.c_[c[0] + np.cos(a) * R, c[1] + np.sin(a) * R, np.full(22, c[2])]
            for i in range(21): q.add(tube([P[i], P[i + 1]], r0 + (r1 - r0) * t[i]), .007)
            q.add(tube([P[-1], P[-1] + np.array(out)], r1), .006)
            return P[-1] + np.array(out)
        q = Solid('caliente'); snail(q, c, .034, .010, .020, np.pi * .55, -1, (.0, .0, 0)); q.add(cyl(c + [0, 0, -.018], c + [0, 0, .020], .036, .004), .006); q.add(tube([f, f + [0, -.030, 0], c + [.024, .030, 0]], .022), .008); q.add(ext(ring(hull((0, .046, .013), (-.040, -.023, .013), (.040, -.023, .013))), -.005, .005, .001).at(rot('x', -90), f + [0, -.011, 0]), .003)
        q.add(cyl(c + [0, 0, -.018], c + [0, 0, -.045], .030, .002), .004); q.add(cyl(c + [0, 0, -.040], c + [0, 0, -.050], .044, .002), .002); q.add(tube([c + [0, 0, -.045], c + [0, -.004, -.085], c + [-.004, -.040, -.115], c + [-.010, -.085, -.120]], .027, sub=7), .004); X.join(q.mesh(.0013, 9000))
        q = Solid('fund'); q.add(cyl(c + [0, 0, .015], c + [0, 0, .070], .022, .002), .003); q.add(cyl(c + [0, 0, .018], c + [0, 0, .026], .040, .002), .003); q.add(cyl(c + [0, .015, .044], c + [0, .034, .044], .009, .001), .003); q.add(cyl(c + [0, -.015, .044], c + [0, -.034, .044], .012, .001), .003); X.join(q.mesh(.0012, 2500))
        k = c + [0, 0, .092]; q = Solid('alu'); e = snail(q, k, .038, .009, .0195, -np.pi * .45, 1, (0, 0, 0)); q.add(cyl(k + [0, 0, -.022], k + [0, 0, .016], .040, .004), .007); q.add(cyl(k + [0, 0, .010], k + [0, 0, .052], .029, .002, .0305), .004); q.add(cyl(k + [0, 0, -.026], k + [0, 0, -.018], .050, .002), .003)
        q.cut(cyl(k + [0, 0, .018], k + [0, 0, .2], .0255), .0008, 'mec'); top = k + [.056, .040, 0]; q.add(tube([k + [.030, -.022, 0], k + [.052, -.004, 0], top], .0195, sub=6), .006); X.join(q.mesh(.0011, 9000))
        X.join(lat('acero', [(1e-4, .024), (.004, .022), (.007, .012), (.010, 0)], 20, ZX, k + [0, 0, .006]))
        for i in range(10): a = 2 * np.pi * i / 10; m = malla.Mesh(); malla.sweep(m, 'alu', np.array([[np.cos(a + w) * r, np.sin(a + w) * r, .008 + .016 * (r - .024) / -.016] for r, w in ((.007, 0), (.013, .12), (.019, .30), (.0245, .50))]) + k, rrect(.0012, .010, .0004, 1), (0, 0, 1)); X.join(m)
        # actuador de la válvula de descarga
        w = k + [-.010, .066, -.045]; X.join(lat('zamac', [(1e-4, .020), (.014, .020), (.020, .015), (.021, .010), (.021, 0), (.014, -.012), (1e-4, -.014)], 32, ZX, w)); m = malla.Mesh(); malla.sweep(m, 'acero', np.array([w + [0, 0, -.012], w + [.004, -.010, -.040], c + [.012, .044, -.008]]), circ(.0022, 8)); X.join(m)
        # caño de presión por encima de la tapa hasta el carburador
        h = np.array(s.carb()) + [0, .075, 0]; yt = s.deck + .188; z1 = k[2] + .02; P = [top, top + [.0, .06, 0], [top[0] - .01, yt - .06, z1], [top[0] - .06, yt, z1 + .02], [.02, yt + .006, (z1 + h[2]) / 2], [h[0] + .085, max(yt, h[1] + .040), h[2] - .01], [h[0] + .020, h[1] + .045, h[2]], [h[0], h[1] + .020, h[2]]]
        t = np.linspace(0, len(P) - 1, 110); C = CubicSpline(np.arange(len(P)), np.array(P))(t); m = malla.Mesh(); malla.sweep(m, 'alu', C, circ(.0225, 24)); X.join(m)
        for a, b in ((0, 12), (52, 62), (92, 106)):
            m = malla.Mesh(); malla.sweep(m, 'silicona', C[a:b], circ(.0258, 24)); X.join(m)
            for i in (a + 2, b - 3): m = malla.Mesh(); d = C[i + 1] - C[i]; d /= np.linalg.norm(d); malla.sweep(m, 'acero', np.array([C[i] - d * .004, C[i] + d * .004]), circ(.0270, 28)); X.join(m)
        q = Solid('alu'); q.add(cyl(h + [0, -.012, 0], h + [0, .012, 0], .044, .005)); q.add(cyl(h + [0, .005, 0], h + [0, .032, 0], .0225, .002), .012); X.join(q.mesh(.0012, 1500))
        return X
    def front(s):
        """Bomba de agua con su polea, alternador, correa y polea del cigüeñal."""
        L = s.L; y = .17 if s.v else .125; z0 = L / 2 + (.034 if not s.dohc else .040); zp = L / 2 + .092; al = np.array([.162, .25] if s.v else [.142, .165]); q = Solid('alu'); W = Out()
        q.add(cyl((0, y, z0), (0, y, z0 + .024), .044, .004)); q.add(cyl((0, y, z0 + .02), (0, y, zp - .008), .024, .002, .017), .010)
        for x, yy in ((-.052, .030), (.052, .030), (-.052, -.034), (.052, -.034)): q.add(tube([(0, y, z0 + .008), (x, y + yy, z0 + .007)], .0085), .008); q.add(cyl((x, y + yy, z0), (x, y + yy, z0 + .016), .0105, .001), .003); bolt(W, (x, y + yy, z0 + .016), (0, 0, 1), .9)
        q.add(tube([(-.02, y - .01, z0 + .012), (-.07, y - .035, z0 + .016), (-.105, y - .055, z0 + .030)], .0175), .008); q.add(tor((-.100, y - .0525, z0 + .0285), np.array([-.85, -.45, .3]) / 1.007, .0165, .0025), .002)
        for k in range(5): a = k * 2 * np.pi / 5; q.add(box((np.cos(a) * .033, y + np.sin(a) * .033, z0 + .024), (.004, .004, .008), .001), .004)
        W.join(q.mesh(.0011, 5500)); W.join(pulley('polea', .0600, 'negro', zp).moved(None, (0, y, 0)), lat('acero', [(1e-4, .014), (.013, .014), (.015, .012), (.015, 0)], 24, ZX, (0, y, zp)))
        for k in range(4): a = k * np.pi / 2 + .4; bolt(W, (np.cos(a) * .024, y + np.sin(a) * .024, zp - .003), (0, 0, 1), .8)
        D = Out(); D.join(lat('negro', [(.030, -.026), (.058, -.026), (.060, -.024), (.060, -.012), (.054, -.010)], 48, ZX, (0, 0, zp)), lat('goma', [(.0600, -.024), (.0615, -.024), (.0615, -.013), (.0600, -.013)], 48, ZX, (0, 0, zp)), pulley('p', .0750, 'fund', zp), lat('fund', [(.0205, -.040), (.030, -.040), (.030, .006), (.018, .009), (.0205, -.040)], 32, ZX, (0, 0, zp))); bolt(D, (0, 0, zp + .008), (0, 0, 1), 1.9)
        for k in range(3): a = k * 2 * np.pi / 3; bolt(D, (np.cos(a) * .042, np.sin(a) * .042, zp + .000), (0, 0, 1), .9)
        g = hull((0, 0, .0735), (0, y, .0585), (*al, .0300)); P = ring(g); P = np.array([LineString(np.vstack([P, P[:1]])).interpolate(k / 150, normalized=True).coords[0] for k in range(150)]); P = np.vstack([P, P[:2]]); m = malla.Mesh(); prof = [(-.0048, -.0075), (.0, -.0075)] + [(x, yy) for k in range(5) for x, yy in ((.0, -.0075 + .003 * k), (.0018, -.0066 + .003 * k), (.0018, -.0054 + .003 * k))] + [(0, .0075), (-.0030, .0075), (-.0030, -.0075)]
        prof = [(-.0022, -.0078), (-.0022, .0078)] + [(x, .0078 - .0026 * k - d) for k in range(6) for x, d in ((.0004, .0002), (.0022, .0008), (.0022, .0018), (.0004, .0024))]; pr = np.array(prof); pr[:, 0] *= 1
        malla.sweep(m, 'goma', np.c_[P, np.full(len(P), zp)], np.c_[pr[:, 1], pr[:, 0]], (0, 0, 1), True, False) if False else malla.sweep(m, 'correa', np.c_[P, np.full(len(P), zp)], np.c_[pr[:, 0], pr[:, 1]], (0, 0, 1), True, False)
        A = Out(); A.join(alternator(zp - .092 + .010 + .0).moved(None, (*al, L / 2))); e = Solid('fund'); h = np.array([.055, .02 if not s.v else .06]); e.add(tube([(h[0], h[1] + .03, L / 2 + .012), (al[0] - .004, al[1] - .062, L / 2 + .020)], .009)); e.add(box((al[0], al[1] - .060, L / 2 + .030), (.022, .020, .045), .004), .006); e.add(tube([(.03, y + .035, L / 2 + .030), ((.03 + al[0]) / 2, (y + .05 + al[1] + .05) / 2, L / 2 + .030), (al[0] - .015, al[1] + .058, L / 2 + .030)], .0065), .003); A.join(e.mesh(.0012, 2200)); bolt(A, (al[0], al[1] - .060, L / 2 + .053), (0, 0, 1), 1.0); bolt(A, (al[0] - .015, al[1] + .058, L / 2 + .037), (0, 0, 1), .9)
        return W, D, Out().join(m), A
_ALT = None
def pulley(n, r, mat, z):
    g = [(r * .30, .003), (r * .72, .001), (r * .80, .0095), (r + .0015, .0095), (r + .0015, .0082)] + [(r + d, .0072 - .0024 * k - e) for k in range(6) for d, e in ((-.0032, .0008), (0, .0018))] + [(r + .0015, -.0082), (r + .0015, -.0095), (r * .78, -.0095), (r * .70, -.003), (r * .30, -.002)]
    return lat(mat, g, 52, ZX, (0, 0, z), 40)
def alternator(_):
    """Alternador: eje Z, polea en z = 0,092."""
    global _ALT
    if _ALT is None:
        q = Solid('alu'); q.add(cyl((0, 0, .004), (0, 0, .072), .054, .008)); q.add(cyl((0, 0, .066), (0, 0, .080), .018, .002, .013), .006)
        for k in range(14): a = 2 * np.pi * k / 14; q.cut(box((0, 0, 0), (.020, .0065, .03), .003).at(rot('z', np.degrees(a)), (np.cos(a) * .042, np.sin(a) * .042, .076)), .001, 'interior'); q.cut(box((0, 0, 0), (.022, .0060, .020), .003).at(rot('z', np.degrees(a)), (np.cos(a) * .055, np.sin(a) * .055, .060)), .001, 'interior')
        q.cut(rev([(.0525, .024), (.07, .024), (.07, .046), (.0525, .046)]).at(ZX), .0008)
        for sy, x in ((-1, 0), (1, -.015)): q.add(box((x, sy * .056, .058), (.020, .018, .012), .004), .005)
        o = q.mesh(.0008, 15000)
        for k in range(9): o.join(lat('acero', [(.0525, .0245 + k * .0024), (.0535, .0250 + k * .0024), (.0535, .0262 + k * .0024), (.0525, .0267 + k * .0024)], 40, ZX))
        o.join(lat('negro', [(.0525, .005), (.050, -.004), (.040, -.008), (1e-4, -.008)], 36, ZX), pulley('a', .0320, 'acero', .092), lat('acero', [(1e-4, .106), (.007, .106), (.008, .104), (.008, .096)], 16, ZX)); bolt(o, (0, 0, .096), (0, 0, 1), 1.3)
        for x, y in ((.022, .024), (-.026, .014)): o.join(lat('laton', [(1e-4, .014), (.0028, .014), (.0028, 0)], 10, aim((0, 0, -1)), (x, y, -.008))); bolt(o, (x, y, -.012), (0, 0, -1), .7)
        _ALT = o
    return Out().join(_ALT)

def build(id):
    s = M_(id); P = {}; t0 = time.time()
    def do(n, f): t = time.time(); P[n] = f(); print('  %-12s %6d %4.1fs' % (n, P[n].tris(), time.time() - t), flush=True)
    do('block', s.block)
    do('head', s.head); do('valvetrain', s.valves); do('gasket', s.gasket); do('cover', s.cover); do('oilcap', lambda: s.cover(True))
    if s.dohc: do('camcap', s.camcap)
    for b in range(len(s.banks)):
        do('header_%d' % b, lambda: s.header(b, False)); do('header_t_%d' % b, lambda: s.header(b, True))
        if s.dohc: do('cam_%d' % b, lambda: s.top(s.camshaft(), 1 if s.v and False else b) if not (s.v and b == 0) else (lambda o: o.moved(s.B(0), s.B(0) @ [0, s.deck + .0025, 0]))(s.camshaft()))
    if not s.dohc: do('cam', s.camshaft)
    do('crank', s.crank); do('rod', s.rodm); do('rod_h', lambda: s.rodm(True)); do('rodcap', s.rodcap)
    for n, d in (('pist_std', 0), ('pist_dome', .003), ('pist_forged', .006)): do(n, lambda: s.piston(d))
    do('timing', lambda: s.timing(False)); do('tcover', s.tcover); do('pan', lambda: s.pan(False)); do('pan_deep', lambda: s.pan(True)); do('intake', lambda: s.intake(False)); do('intake_s', lambda: s.intake(True))
    if s.d.get('turbo'): do('turbo', s.turbo)
    P['wpump'], P['damper'], P['belt'], P['alternator'] = s.front()
    save(P, DIR + id + '.glb'); print(id, sum(p.tris() for p in P.values()), 'triángulos', os.path.getsize(DIR + id + '.glb') // 1024, 'KB', '%.0fs' % (time.time() - t0), flush=True)
if __name__ == '__main__':
    os.makedirs(DIR, exist_ok=True)
    for i in sys.argv[1:] or ENG: build(i)
