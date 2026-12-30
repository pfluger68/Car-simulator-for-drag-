"""Piezas iguales en todos los motores.  python comunes.py  ->  assets/motores/comunes.glb"""
from motor import *

def maincap():
    q = Solid('fund'); q.add(ext([(-.066, 0), (.066, 0), (.066, -.028), (.052, -.044), (.026, -.047), (-.026, -.047), (-.052, -.044), (-.066, -.028)], -.0128, .0128, .003))
    for sx in (-1, 1): q.add(cyl((sx * .052, -.02, 0), (sx * .052, -.047, 0), .0135, .001), .004); q.cut(cyl((sx * .052, -.1, 0), (sx * .052, .1, 0), .0062), .0008); q.cut(cyl((sx * .052, -.0465, 0), (sx * .052, -.1, 0), .0125), .0006, 'mec')
    q.cut(cyl((0, 0, -1), (0, 0, 1), .0326), .0006, 'mec'); q.cut(box((0, .1, 0), (.3, .2, .1)), .0006, 'mec')
    for sz in (-1, 1): q.cut(box((0, -.036, sz * .0135), (.060, .010, .006), .002), .002)
    q.add(ext([(-.006, -.046), (.006, -.046), (0, -.046)], -.004, .004), .001) if False else None
    return q.mesh(.0009, 3200)
def hbolt():
    """Tornillo de cabeza con reborde; apoya en y = 0."""
    return lat('tornillo', [(1e-4, .0118), (.0070, .0118), (.0086, .0102), (.0086, .0022)], 6, None, sharp=20).join(lat('tornillo', [(.0080, .0030), (.0112, .0014), (.0112, 0)], 24), lat('tornillo', [(.0112, .0002), (.0112, -.0016)], 24), lat('mec', [(1e-4, .01185), (.0045, .01185), (.0052, .0112)], 14))
def oilpump():
    q = Solid('fund'); q.add(box((0, 0, 0), (.070, .038, .056), .009)); q.add(box((0, -.023, 0), (.076, .010, .062), .003), .003); q.add(cyl((0, .0, -.005), (0, .035, -.005), .019, .002), .006); q.add(cyl((-.02, .0, .02), (-.02, .035, .02), .012, .002), .006); X = Out()
    for x in (-.03, .03):
        for z in (-.023, .023): q.add(cyl((x, -.02, z), (x, -.030, z), .0075, .001), .002); bolt(X, (x, -.030, z), (0, -1, 0), .75)
    q.add(tube([(.012, -.022, .012), (0, -.040, .030), (-.014, -.052, .070), (-.030, -.056, .10)], .0095), .004); q.add(cyl((-.030, -.050, .10), (-.030, -.064, .10), .034, .003, .030), .004)
    X.join(lat('malla', [(1e-4, -.0645), (.030, -.0640)], 30, None, (-.03, 0, .10))); return X.join(q.mesh(.0010, 5000))
def carb(n):
    """Carburador de n bocas, base en y = 0."""
    q = Solid('zamac'); X = Out(); w = .070 if n == 1 else .100; d = .078 if n < 4 else .150; bx = [(0, 0)] if n == 1 else [(-.023, 0), (.023, 0)] if n == 2 else [(-.024, .032), (.024, .032), (-.024, -.032), (.024, -.032)]; rb = .0175 if n < 4 else .0190
    q.add(box((0, .006, 0), (w + .018, .012, d + .018), .004)); q.add(box((0, .034, 0), (w * .92, .046, d * .92), .009), .004); q.add(box((0, .0625, 0), (w + .004, .008, d + .004), .003), .003)
    for sz in ((1,) if n < 4 else (1, -1)):
        q.add(box((0, .037, sz * (d / 2 + .018)), (w * .80, .042, .040), .009), .005); q.add(box((0, .060, sz * (d / 2 + .018)), (w * .86, .006, .046), .002), .003); q.add(cyl((w * .2, .036, sz * (d / 2 + .036)), (w * .2, .036, sz * (d / 2 + .046)), .0085, .001), .003); q.add(tube([(-w * .2, .052, sz * (d / 2 + .034)), (-w * .2, .052, sz * (d / 2 + .056)), (-w * .2 - .012, .052, sz * (d / 2 + .066)), (-w * .2 - .04, .050, sz * (d / 2 + .066))], .0045), .002)
        for x in (-.3, .3):
            for y in (.024, .050): bolt(X, (w * x, y, sz * (d / 2 + .038)), (0, 0, sz), .55)
    for x, z in bx: q.add(cyl((x, .05, z), (x, .0705, z), rb + .0045, .001), .003); q.cut(cyl((x, -.02, z), (x, .1, z), rb), .0008, 'mec'); q.add(cyl((x, .036, z), (x, .052, z), .0065, .001), .001); q.cut(cyl((x, .03, z), (x, .06, z), .0042), .0006); q.add(tube([(x - rb, .044, z), (x + rb, .044, z)], .0024), .001)
    for x, z in bx:
        X.join(lat('laton', [(1e-4, .0008), (rb - .0006, .0008), (rb - .0006, -.0004)], 26, rot('x', 28), (x, .014, z)))
        if z >= 0: X.join(lat('laton', [(1e-4, .0006), (rb - .0004, .0006), (rb - .0004, -.0006), (1e-4, -.0006)], 26, rot('x', 76), (x, .0625, z)))
    for z in sorted({z for _, z in bx}): X.join(lat('acero', [(1e-4, w / 2 + .022), (.0030, w / 2 + .022), (.0030, -w / 2 - .016), (1e-4, -w / 2 - .016)], 10, aim((1, 0, 0)), (0, .014, z)))
    e = Solid('cincado'); z = bx[0][1]; e.add(ext([(-.010, -.012), (.012, -.010), (.020, .022), (.008, .034), (-.012, .014)], -.0012, .0012, .0006).at(SIDE, (w / 2 + .018, .018, z))); e.cut(cyl((0, .044, z + .012), (1, .044, z + .012), .0030)); X.join(e.mesh(.0006, 500)); X.join(coil('resorte', .0048, .0007, 0, .040, 11, (0, 0, 0), 10).moved(aim((0, .2, -1)), (w / 2 + .022, .040, z - .002)))
    q.add(cyl((w / 2 - .004, .040, -d * .18), (w / 2 + .012, .040, -d * .18), .0165, .002), .004); X.join(lat('plast', [(1e-4, .010), (.0165, .009), (.0180, .006), (.0180, 0)], 26, aim((1, 0, 0)), (w / 2 + .012, .040, -d * .18)))
    for sx in (-1, 1):
        for sz in (-1, 1): X.join(lat('tornillo', [(1e-4, .009), (.0060, .009), (.0060, .0005), (.0085, .0005), (.0085, -.001)], 6, None, (sx * .045, .0125, sz * ((.17 if n == 4 else .13) / 2 - .010) * (1 if n == 4 else .82))))
    for k in range(6): bolt(X, ((k % 2 - .5) * w * .92, .0665, (k // 2 - 1) * d * .44), (0, 1, 0), .5)
    q.add(tube([(-w / 2 + .002, .030, -d * .1), (-w / 2 - .016, .030, -d * .1)], .0045), .002); q.add(text('GARZA %d' % n, .008, .0010).at(np.array([[1., 0, 0], [0, 1, 0], [0, 0, 1]]), (0, .040, d / 2 + .038)), .0004)
    return X.join(q.mesh(.0009, 18000 if n < 4 else 26000))
def dist(n):
    """Distribuidor: eje Y, tapa arriba, con n torres."""
    q = Solid('alu'); q.add(cyl((0, -.055, 0), (0, .042, 0), .0145, .001)); q.add(cyl((0, -.018, 0), (0, -.008, 0), .021, .002), .003); q.add(rev([(0, .036), (.020, .040), (.0365, .054), (.0375, .078), (0, .078)]), .003); q.add(box((.044, .062, 0), (.022, .012, .020), .003), .004); X = Out()
    for sz in (-1, 1): X.join(lat('cincado', [(1e-4, .0), (.004, .0), (.004, -.030)], 8, None, (0, .100, sz * .0385)))
    X.join(lat('cincado', [(1e-4, .018), (.018, .017), (.0225, .012), (.0225, .003), (.018, 0), (1e-4, -.002)], 28, aim((1, 0, 0)), (.050, .062, 0)))
    c = Solid('tapadist'); R = .0245 if n < 12 else .0275; c.add(rev([(0, .078), (.0385, .078), (.0385, .090), (.0350, .104), (.0250, .110), (0, .112)]), .002)
    for k in range(n): a = 2 * np.pi * k / n; c.add(cyl((np.cos(a) * R, .10, np.sin(a) * R), (np.cos(a) * R, .126, np.sin(a) * R), .0062 if n < 12 else .0052, .001), .003)
    c.add(cyl((0, .10, 0), (0, .131, 0), .0070, .001), .003); return X.join(q.mesh(.0010, 2600), c.mesh(.0009, 2600 + 160 * n))
def plug():
    """Bujía: rosca hacia -Y, asiento en y = 0."""
    return lat('acero', [(1e-4, -.021), (.0060, -.021), (.0064, -.020)] + [(r, y) for k in range(9) for r, y in ((.0068, -.0195 + k * .0018), (.0060, -.0186 + k * .0018))] + [(.0062, -.002), (.0100, -.001), (.0100, .001)], 18).join(lat('acero', [(1e-4, .0125), (.0092, .0125), (.0104, .0112), (.0104, .0014), (.0092, .0005)], 6, sharp=20), lat('ceram', [(.0060, .012), (.0062, .017)] + [(r, y) for k in range(5) for r, y in ((.0058, .018 + k * .0030), (.0050, .0194 + k * .0030))] + [(.0044, .036), (.0040, .0375)], 20, sharp=50), lat('acero', [(1e-4, .0445), (.0024, .0440), (.0030, .042), (.0022, .040), (.0026, .0375)], 14))
def boot():
    return lat('goma', [(.0066, .012), (.0072, .013), (.0074, .022), (.0062, .030), (.0060, .046), (.0070, .049), (.0070, .056), (.0046, .060), (.0042, .066)], 18, sharp=50)
def coil_boot():
    """Capuchón largo de los motores de doble árbol."""
    return lat('goma', [(.0085, -.02), (.0085, .062), (.0140, .064), (.0150, .068), (.0150, .078), (.0120, .083), (.0050, .085), (.0044, .092)], 20, sharp=40)
def oilfilter():
    o = lat('filtro', [(.0335, 0), (.0372, .002), (.0380, .006), (.0380, .078), (.0365, .084), (.0350, .0875), (.0300, .0915), (1e-4, .0925)], 44); q = Solid('filtro')
    for k in range(14): a = 2 * np.pi * k / 14; q.add(cyl((np.cos(a) * .0352, .070, np.sin(a) * .0352), (np.cos(a) * .0335, .089, np.sin(a) * .0335), .0036, .002), .002)
    return o.join(q.mesh(.0008, 7000, clean=False), lat('goma', [(.0345, -.0025), (.0345, .001)], 30), lat('etiqueta', [(.03815, .026), (.03815, .058)], 44))
def flywheel(light):
    z = lambda p: p; o = Out(); q = Solid('volante'); q.add(rev([(0, -.012), (.140, -.012), (.140, .012), (.052, .012), (.048, .004), (0, .004)]), .001, 'mec')
    for k in range(6): a = k * np.pi / 3; q.cut(cyl((np.cos(a) * .115, .005, np.sin(a) * .115), (np.cos(a) * .115, .03, np.sin(a) * .115), .0045), .0006)
    if light:
        for k in range(8): a = k * np.pi / 4; q.cut(cyl((np.cos(a) * .085, -.05, np.sin(a) * .085), (np.cos(a) * .085, .05, np.sin(a) * .085), .019), .002)
    q.cut(cyl((0, -1, 0), (0, 1, 0), .012), .001, 'mec'); o.join(q.mesh(.0013, 5000).moved(ZX.T)); o.join(gear(.1445, 112, -.007, .004, .005))
    for k in range(6): a = k * np.pi / 3; bolt(o, (np.cos(a) * .030, np.sin(a) * .030, -.004), (0, 0, -1), 1.35)
    return o
def clutch():
    """Placa de embrague, mirando hacia atrás (-Z)."""
    q = Solid('prensa'); q.add(rev([(.068, .026), (.100, .030), (.112, .012), (.114, 0), (.128, 0), (.128, .004), (.118, .005), (.110, .034), (.068, .036)]), .002); o = Out()
    for k in range(6):
        a = k * np.pi / 3; c, s_ = np.cos(a), np.sin(a); q.add(cyl((c * .120, 0, s_ * .120), (c * .120, .006, s_ * .120), .011, .001), .004); a2 = a + np.pi / 6; q.cut(box((0, 0, 0), (.020, .030, .040), .006).at(rot('y', -np.degrees(a2)), (np.cos(a2) * .114, .016, np.sin(a2) * .114)), .002); bolt(o, (c * .120, .006, s_ * .120), (0, 1, 0), .95)
    o.join(q.mesh(.0010, 14000)); g = Point(0, 0).buffer(.078, 40).difference(Point(0, 0).buffer(.022, 24)).difference(unary_union([LineString([(np.cos(a) * .015, np.sin(a) * .015), (np.cos(a) * .058, np.sin(a) * .058)]).buffer(.0013) for a in np.arange(18) * np.pi / 9] + [Point(np.cos(a) * .058, np.sin(a) * .058).buffer(.0035, 8) for a in np.arange(18) * np.pi / 9])); d = flat('acero', g, 0, .0024, .008)
    for m, L in d.d.items():
        for V, N, T, C in L: V[:, 1] += .040 - .012 * np.hypot(V[:, 0], V[:, 2]) / .078
    o.join(d, lat('disco', [(.040, .001), (.111, .001), (.111, -.007), (.040, -.007)], 60)); return o.moved(ZX.T)
def starter():
    """Arranque: eje Z, nariz hacia -Z en z = 0."""
    q = Solid('alu'); q.add(cyl((0, 0, -.012), (0, 0, .040), .034, .006)); q.add(box((0, .040, .022), (.040, .034, .036), .008), .008); q.add(box((0, 0, .010), (.110, .034, .014), .006), .006); o = q.mesh(.0010, 7000)
    o.join(lat('negro', [(.0355, .038), (.0362, .040), (.0362, .132), (.0355, .134), (.033, .142), (.012, .146), (1e-4, .146)], 40, ZX), lat('cincado', [(.0215, .030), (.0215, .092), (.019, .096), (1e-4, .097)], 30, ZX, (0, .050, 0)), lat('plast', [(1e-4, .108), (.013, .108), (.014, .096)], 24, ZX, (0, .050, 0)), lat('cobre', [(1e-4, .120), (.004, .120), (.004, .106)], 12, ZX, (0, .056, 0)))
    for x in (-.044, .044): bolt(o, (x, 0, .017), (0, 0, 1), 1.2)
    for a in (.6, 3.7): o.join(lat('tornillo', [(.0024, .040), (.0024, .140), (.005, .140), (.005, .146), (1e-4, .146)], 8, ZX, (np.cos(a) * .038, np.sin(a) * .038, 0)))
    return o
if __name__ == '__main__':
    P = dict(maincap=maincap(), hbolt=hbolt(), oilpump=oilpump(), carb_1=carb(1), carb_2=carb(2), carb_4=carb(4), plug=plug(), boot=boot(), boot_d=coil_boot(), oilfilter=oilfilter(), flywheel=flywheel(False), flywheel_l=flywheel(True), clutch=clutch(), starter=starter(), **{'dist_%d' % n: dist(n) for n in (4, 6, 8, 10, 12)})
    save(P, DIR + 'comunes.glb'); print({k: v.tris() for k, v in P.items()}, os.path.getsize(DIR + 'comunes.glb') // 1024, 'KB')
