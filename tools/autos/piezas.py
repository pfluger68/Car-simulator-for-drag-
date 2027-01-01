"""Ruedas, frenos y suspensión en medida unitaria.  python piezas.py  ->  assets/autos/piezas.glb
Eje de giro = X, cara exterior = +X. Llantas y cubiertas: radio de rueda 1 y ancho 1 (se escalan aparte)."""
import os, sys
from malla import *
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
AX = np.array([[0, 1, 0], [-1, 0, 0], [0, 0, 1.0]]).T @ np.eye(3)  # Y -> X
AX = np.array([[0, 1.0, 0], [-1.0, 0, 0], [0, 0, 1.0]]); AX = AX if (AX @ [0, 1, 0])[0] > 0 else -AX
RIM = .66
def lx(m, mat, prof, seg=64, sharp=35): q = Mesh(); lathe(q, mat, prof, seg, sharp); m.join(q.moved(AX))

def tire(kind):
    """Cubierta con flanco, hombro redondeado y dibujo."""
    m = Mesh(); h = .5; R = 1.0
    side = [(RIM, -.40), (RIM + .02, -.455), (.74, -.50), (.80, -.515), (.86, -.512), (.915, -.495), (.955, -.465), (.982, -.42), (.994, -.375)]
    grooves = {'calle': (-.19, 0, .19), 'semi': (-.13, .13), 'slick': (), 'banda': (-.19, 0, .19)}[kind]
    tr = []; w = .028
    for g in grooves: tr += [(1.0 - .02 * g * g, g - w - .004), (.972, g - w), (.972, g + w), (1.0 - .02 * g * g, g + w + .004)]
    prof = side + tr + [(a, -b) for a, b in side[::-1]]; lx(m, 'tire', prof, 72, 30)
    if kind != 'slick':  # tacos de hombro
        n = 60
        for i in range(n):
            a = 2 * np.pi * i / n
            for sx in (-1, 1):
                q = Mesh(); rbox(q, 'tire', (0, 0, 0), (.150, .016, .060), .004, 1); m.join(q.moved(rot('x', np.degrees(a)) @ rot('z', -sx * 9), (sx * .345, np.cos(a) * .991, np.sin(a) * .991)))
    lx(m, 'whitewall' if kind == 'banda' else 'tirelogo', [(.765, .511), (.80, .519), (.86, .516), (.895, .505)] if kind == 'banda' else [(.835, .5165), (.875, .5135)], 72)
    return m

def barrel(m, mat):
    lx(m, mat, [(RIM + .012, -.43), (RIM - .005, -.44), (RIM - .035, -.40), (RIM - .05, -.32), (RIM - .085, -.18), (RIM - .085, .22), (RIM - .055, .33), (RIM - .045, .38), (RIM - .025, .415), (RIM - .008, .435), (RIM + .014, .43)], 72, 40)
    lx(m, mat, [(RIM - .02, -.41), (RIM - .10, -.17), (RIM - .10, .20), (RIM - .062, .33)], 72)

def nuts(m, x, r=.155, n=5):
    for k in range(n):
        a = 2 * np.pi * (k + .5) / n; q = Mesh(); lathe(q, 'steel', [(.030, -.03), (.030, .03), (.022, .042), (1e-4, .044)], 6, 20); m.join(q.moved(AX, (x, np.cos(a) * r, np.sin(a) * r)))

def spoke(m, mat, a, r0, r1, w0, w1, x0, x1, t0=.10, t1=.09, sweep_=0.0, dish=.0, n=10, edge=.014):
    """Rayo: sección redondeada que va del centro al aro."""
    t = np.linspace(0, 1, n); r = r0 + (r1 - r0) * t; an = a + sweep_ * t; x = x0 + (x1 - x0) * t + dish * np.sin(np.pi * t)
    p = np.c_[x, np.cos(an) * r, np.sin(an) * r]; V = []; 
    for i in range(n):
        w = w0 + (w1 - w0) * t[i]; th = t0 + (t1 - t0) * t[i]; q = rrect(w, th, min(edge, th * .45, w * .45), 3); tn = np.array([0, -np.sin(an[i]), np.cos(an[i])]); V.append(p[i] + tn * q[:, :1] + np.array([1., 0, 0]) * (q[:, 1:] - th / 2))
    k = len(V[0]); V = np.array(V); 
    d1 = np.roll(V, -1, 1) - np.roll(V, 1, 1); d2 = np.gradient(V, axis=0); N = np.cross(d1, d2); N /= np.linalg.norm(N, axis=2, keepdims=True) + 1e-12; c = V.mean(1, keepdims=True); N *= np.sign(((V - c) * N).sum(2).mean())
    F = []
    for i in range(n - 1): j = np.arange(k); j2 = (j + 1) % k; F += [np.c_[j + i * k, j2 + i * k, j2 + (i + 1) * k], np.c_[j + i * k, j2 + (i + 1) * k, j + (i + 1) * k]]
    F = np.vstack(F); V, N = V.reshape(-1, 3), N.reshape(-1, 3); g = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); w = (g * N[F].mean(1)).sum(1) < 0; F[w] = F[w][:, ::-1]; m.add(mat, V, N, F)

def hub(m, mat, x, r=.23, cap=.075):
    lx(m, mat, [(r, x - .14), (r, x - .02), (r - .02, x), (.115, x + .004), (cap + .012, x + .004)], 48); lx(m, 'chrome' if mat != 'rimdark' else 'trimgloss', [(cap + .012, x), (cap + .010, x + .020), (cap * .5, x + .034), (1e-4, x + .037)], 36)

def rim(kind):
    m = Mesh(); A = 2 * np.pi
    if kind == 'chapa':
        barrel(m, 'rimsteel'); lx(m, 'rimsteel', [(.13, .10), (.21, .11), (.27, .20), (.37, .215), (.44, .16), (RIM - .085, .10)], 72, 50); lx(m, 'rimsteel', [(RIM - .085, .06), (.30, .12), (.13, .05)], 64, 50)
        for k in range(12): a = A * k / 12; q = Mesh(); lathe(q, 'liner', [(.030, 0), (1e-4, .001)], 18); m.join(q.moved(AX, (.185, np.cos(a) * .47, np.sin(a) * .47)))
        nuts(m, .135, .175, 5); lx(m, 'chrome', [(.125, .10), (.122, .17), (.10, .20), (1e-4, .215)], 36)
    elif kind == 'estrella':
        barrel(m, 'rimalu'); hub(m, 'rimalu', .24)
        for k in range(5): spoke(m, 'rimalu', A * k / 5, .15, RIM - .055, .215, .155, .25, .30, .16, .12, dish=-.03, edge=.03)
        nuts(m, .245)
    elif kind == 'multi':
        barrel(m, 'rimdark'); hub(m, 'rimdark', .22)
        for k in range(10): spoke(m, 'rimdark', A * k / 10, .16, RIM - .050, .062, .044, .235, .345, .16, .10, dish=.012, edge=.012)
        nuts(m, .225)
    elif kind == 'doble':
        barrel(m, 'rimalu'); hub(m, 'rimalu', .20)
        for k in range(5):
            for e in (-1, 1): spoke(m, 'rimalu', A * k / 5 + e * .10, .15, RIM - .050, .070, .046, .22, .345, .15, .10, sweep_=e * .115, dish=.02, edge=.013)
        nuts(m, .205)
    elif kind == 'rayos':
        barrel(m, 'chrome'); lx(m, 'chrome', [(.13, -.10), (.15, .0), (.13, .12), (.11, .30), (.05, .35), (1e-4, .36)], 36)
        for k in range(48):
            a = A * k / 48; b = a + (.30 if k % 2 else -.30); o = (.24 if k % 4 < 2 else -.08); r = RIM - .09; sweep(m, 'steel', np.array([[o if o > 0 else -.08, np.cos(a) * .12, np.sin(a) * .12], [.10 if k % 2 else .0, np.cos(b) * r, np.sin(b) * r]]), circ(.0075, 6), up=(1, 0, 0), caps=False)
    elif kind == 'plato':
        barrel(m, 'rimsteel'); lx(m, 'chrome', [(RIM - .03, .385), (RIM - .07, .40), (.50, .36), (.42, .34), (.36, .365), (.22, .39), (.10, .42), (1e-4, .425)], 72, 50)
        for k in range(36): spoke(m, 'chrome', A * k / 36, .38, .56, .012, .018, .365, .395, .02, .02, edge=.004, n=3)
    elif kind == 'turbina':  # aletas curvas
        barrel(m, 'rimalu'); hub(m, 'rimalu', .27, .22, .10); lx(m, 'rimdark', [(RIM - .085, .10), (.19, .12)], 64)
        for k in range(18): spoke(m, 'rimalu', A * k / 18, .18, RIM - .050, .030, .062, .24, .345, .10, .08, sweep_=.42, dish=.02, edge=.010)
    elif kind == 'malla':  # rejilla cruzada con aro pulido
        barrel(m, 'chrome'); hub(m, 'rimalu', .22, .16, .07)
        for k in range(14):
            for e in (-1, 1): spoke(m, 'rimalu', A * k / 14, .15, RIM - .075, .034, .026, .20, .285, .09, .06, sweep_=e * .45, dish=.03, edge=.007, n=8)
        for k in range(28): a = A * k / 28; q = Mesh(); lathe(q, 'steel', [(.013, 0), (.013, .02), (1e-4, .024)], 6, 20); m.join(q.moved(AX, (.335, np.cos(a) * (RIM - .068), np.sin(a) * (RIM - .068))))
    elif kind == 'ocho':  # ocho rayos macizos, de rally
        barrel(m, 'rimalu'); hub(m, 'rimalu', .23, .23)
        for k in range(8): spoke(m, 'rimalu', A * k / 8, .15, RIM - .055, .105, .120, .24, .27, .15, .13, edge=.022)
        nuts(m, .235)
    elif kind == 'tres':  # tres palos anchos
        barrel(m, 'rimalu'); hub(m, 'rimalu', .21, .24)
        for k in range(3): spoke(m, 'rimalu', A * k / 3, .13, RIM - .050, .25, .30, .26, .36, .13, .09, sweep_=.12, dish=.015, edge=.030)
        nuts(m, .245, .13)
    elif kind == 'telefono':  # disco con cinco agujeros grandes
        barrel(m, 'rimalu'); lx(m, 'rimalu', [(RIM - .05, .33), (RIM - .08, .345), (.20, .30), (.12, .30), (.10, .34), (1e-4, .345)], 72, 40)
        for k in range(5):
            a = A * k / 5; q = Mesh(); lathe(q, 'liner', [(.108, .0), (1e-4, .001)], 28); lathe(q, 'rimalu', [(.108, -.005), (.112, .012), (.124, .012), (.130, -.005)], 28); m.join(q.moved(AX, (.337, np.cos(a) * .40, np.sin(a) * .40)))
        nuts(m, .30, .17)
    elif kind == 'lisa':  # taza lisa pulida
        barrel(m, 'rimsteel'); lx(m, 'chrome', [(RIM - .02, .40), (RIM - .05, .425), (.45, .47), (.30, .50), (.15, .515), (1e-4, .52)], 72, 50)
    elif kind == 'artillera':  # chapa con ventanas, aro cromado y tacita
        barrel(m, 'rimsteel'); lx(m, 'chrome', [(RIM + .005, .425), (RIM - .02, .435), (RIM - .07, .40), (RIM - .085, .36)], 72, 50); lx(m, 'rimsteel', [(RIM - .085, .30), (.47, .33), (.36, .33), (.27, .22), (.13, .20)], 72, 50)
        for k in range(5):
            a = A * k / 5; R_ = rot('x', np.degrees(a)); rbox(m, 'liner', R_ @ np.array([.322, .435, 0]), (.022, .085, .22), .010, 2, R_)
        lx(m, 'chrome', [(.215, .20), (.21, .28), (.18, .33), (.10, .365), (1e-4, .375)], 48, 50)
    elif kind == 'seis':  # todoterreno, seis rayos y aro abulonado
        barrel(m, 'rimdark'); hub(m, 'rimdark', .20, .25, .10); lx(m, 'rimalu', [(RIM + .01, .425), (RIM - .015, .445), (RIM - .065, .435), (RIM - .07, .38)], 72, 40)
        for k in range(6): spoke(m, 'rimdark', A * k / 6, .17, RIM - .055, .16, .20, .24, .33, .16, .12, edge=.022)
        for k in range(18): a = A * k / 18; q = Mesh(); lathe(q, 'steel', [(.016, 0), (.016, .018), (1e-4, .022)], 6, 20); m.join(q.moved(AX, (.438, np.cos(a) * (RIM - .040), np.sin(a) * (RIM - .040))))
        nuts(m, .205, .165)
    elif kind == 'tapa':  # tapa aerodinámica
        barrel(m, 'rimalu'); lx(m, 'rimalu', [(RIM - .03, .385), (RIM - .05, .405), (.40, .41), (.16, .42), (.13, .40), (1e-4, .40)], 72, 40)
        for k in range(9): a = A * k / 9; R_ = rot('x', np.degrees(a)); rbox(m, 'liner', R_ @ np.array([.398, .50, 0]), (.022, .115, .075), .010, 2, R_ @ rot('x', 24))
    return m

def disc(vent=True):
    """Radio exterior 1. Campana al centro."""
    m = Mesh(); t = .075; lx(m, 'disc', [(.56, -t), (.98, -t), (1, -t + .01), (1, -.02), (.97, -.02), (.97, .02), (1, .02), (1, t - .01), (.98, t), (.56, t)], 72, 30); lx(m, 'cast', [(.56, t), (.55, t), (.53, .30), (.50, .33), (.20, .33)], 60, 40); lx(m, 'cast', [(.20, -.02), (.52, -.02), (.56, -t)], 60)
    for k in range(5): a = 2 * np.pi * (k + .5) / 5; q = Mesh(); lathe(q, 'steel', [(.045, 0), (.045, .30), (.03, .32), (1e-4, .32)], 12); m.join(q.moved(AX, (.33, np.cos(a) * .36, np.sin(a) * .36)))
    return m

def caliper(kind):
    """En metros, para un disco de 0,28 m de diámetro; el centro del disco queda en el origen."""
    m = Mesh(); mat = 'caliper'; r = .118
    for i, a in enumerate(np.linspace(-26, 26, 5)): 
        R_ = rot('x', a); rbox(m, mat, R_ @ np.array([.0, r + .022, 0]), (.085, .030, .034), .008, 3, R_)
        for sx in (-1, 1): rbox(m, mat, R_ @ np.array([sx * .034, r - .008, 0]), (.030, .062, .034), .009, 3, R_)
    for a in (-19, 19): R_ = rot('x', a); q = Mesh(); lathe(q, 'steel', [(.008, 0), (.008, .006), (1e-4, .007)], 6, 20); m.join(q.moved(R_ @ AX, R_ @ np.array([.050, r - .008, 0])))
    lathe(q := Mesh(), 'cast', [(.020, 0), (.020, .018), (.012, .022), (1e-4, .022)], 24); m.join(q.moved(-AX @ np.diag([1, 1, -1]), (-.049, r - .012, 0)))
    return m

def pads():
    m = Mesh()
    for sx in (-1, 1):
        for a in (-12, 0, 12): R_ = rot('x', a); rbox(m, 'padlining', R_ @ np.array([sx * .0165, .112, 0]), (.009, .044, .027), .002, 1, R_); rbox(m, 'padback', R_ @ np.array([sx * .0225, .113, 0]), (.004, .050, .028), .001, 1, R_)
    return m

def drum():
    m = Mesh(); lx(m, 'cast', [(.98, -.30), (1, -.28), (1, .20), (.96, .26), (.50, .30), (.30, .32), (.20, .32)], 60, 30); lx(m, 'cast', [(.2, -.28), (.98, -.30)], 48)
    for x in np.linspace(-.2, .15, 5): lx(m, 'cast', [(1, x - .02), (1.03, x - .012), (1.03, x + .012), (1, x + .02)], 60)
    for k in range(5): a = 2 * np.pi * (k + .5) / 5; q = Mesh(); lathe(q, 'steel', [(.045, 0), (.045, .30), (.03, .32), (1e-4, .32)], 12); m.join(q.moved(AX, (.32, np.cos(a) * .40, np.sin(a) * .40)))
    return m

def shoes():
    m = Mesh()
    for s_ in (0, 180):
        t = np.radians(np.linspace(30, 150, 18) + s_ - 90); p = np.c_[0 * t, np.sin(t), np.cos(t)]; sweep(m, 'padlining', p * .90, rrect(.32, .05, .01, 2)[:, ::1], up=(1, 0, 0)); sweep(m, 'padback', p * .82, rrect(.06, .10, .01, 2), up=(1, 0, 0))
    lx(m, 'cast', [(.98, -.22), (.95, -.24), (.2, -.24)], 48); sweep(m, 'spring', np.array([[0, .55, -.55], [0, .55, .55]]), circ(.03, 8), up=(1, 0, 0))
    return m

def spring(kind):
    """Espiral de alto 1 y radio 1, base en y = 0."""
    m = Mesh(); n = 6.5 if kind == 'std' else 5.0; t = np.linspace(0, n * 2 * np.pi, int(n * 26)); y = np.clip((t - 1.5) / (t[-1] - 3), 0, 1); p = np.c_[np.cos(t), y * .94 + .03, np.sin(t)]; return p

def coil(r, h, n, wire, mat):
    m = Mesh(); t = np.linspace(0, n * 2 * np.pi, int(n * 26)); y = np.clip((t - 1.8) / (t[-1] - 3.6), 0, 1); sweep(m, mat, np.c_[np.cos(t) * r, y * (h - wire * 2) + wire, np.sin(t) * r], circ(wire, 10), up=(0, 1, 0)); return m

def shock(col):
    """Amortiguador de 0,40 m de alto, base en y = 0."""
    m = Mesh(); q = Mesh(); lathe(q, col, [(1e-4, .0), (.024, .002), (.026, .010), (.026, .215), (.022, .225), (.012, .226)], 28); lathe(q, 'chrome', [(.0085, .22), (.0085, .385)], 16); lathe(q, 'rubber', [(.018, .345), (.024, .352), (.024, .375), (.016, .382)], 20); lathe(q, 'steel', [(.034, .384), (.036, .390), (.030, .398), (.009, .400), (.009, .418), (1e-4, .419)], 24); m.join(q)
    e = Mesh(); lathe(e, 'steel', [(.012, -.020), (.022, -.020), (.022, .020), (.012, .020)], 20); m.join(e.moved(AX, (0, -.012, 0))); return m

def arm():
    """Parrilla de suspensión: rótula en el origen, bujes hacia -X (adentro)."""
    m = Mesh(); L_ = .30
    for z in (-.13, .13): sweep(m, 'chassis', np.array([[0, 0, 0], [-L_ * .5, -.012, z * .55], [-L_, 0, z]]), rrect(.040, .026, .009, 3)); q = Mesh(); lathe(q, 'rubber', [(.008, -.03), (.024, -.03), (.024, .03), (.008, .03)], 20); lathe(q, 'steel', [(.008, -.034), (.012, -.034), (.012, .034), (1e-4, .034)], 12); m.join(q.moved(rot('x', 90), (-L_, 0, z)))
    rbox(m, 'chassis', (-.02, 0, 0), (.09, .03, .07), .012, 3); lathe(q := Mesh(), 'steel', [(.018, -.022), (.022, -.01), (.020, .012), (.010, .022), (.010, .05), (1e-4, .051)], 20); m.join(q); return m

def knuckle():
    m = Mesh(); rbox(m, 'cast', (-.02, 0, 0), (.045, .26, .055), .016, 3); lathe(q := Mesh(), 'cast', [(.055, -.03), (.055, .03), (.035, .045), (.035, .06), (1e-4, .06)], 28); m.join(q.moved(AX, (0, 0, 0))); return m

def axle():
    """Puente trasero de 1 m de punta a punta, con el diferencial al centro."""
    m = Mesh(); lx(m, 'chassis', [(.034, -.5), (.034, .5)], 24); q = Mesh(); lathe(q, 'cast', [(1e-4, -.12), (.07, -.115), (.125, -.07), (.14, 0), (.125, .07), (.07, .115), (.045, .17), (.042, .20), (1e-4, .20)], 32); m.join(q.moved(rot('x', 90), (.0, 0, 0)))
    for k in range(10): a = 2 * np.pi * k / 10; q = Mesh(); lathe(q, 'steel', [(.008, 0), (.008, .008), (1e-4, .009)], 6, 20); m.join(q.moved(rot('x', -90), (np.cos(a) * .118, np.sin(a) * .118, -.078)))
    return m

def gearbox():
    m = Mesh(); q = Mesh(); lathe(q, 'alucast', [(.175, 0), (.175, .015), (.150, .06), (.115, .16), (.105, .20)], 36); lathe(q, 'alucast', [(.10, .20), (.10, .42), (.075, .45), (.06, .66), (.045, .68), (1e-4, .68)], 10, 20); m.join(q.moved(rot('x', -90)))
    rbox(m, 'alucast', (0, -.03, -.33), (.17, .19, .20), .02, 3); rbox(m, 'steel', (0, -.13, -.33), (.15, .012, .18), .005, 2); return m

if __name__ == '__main__':
    P = {}
    for k in ('calle', 'semi', 'slick', 'banda'): P['cubierta_' + k] = tire(k)
    for k in ('chapa', 'estrella', 'multi', 'doble', 'rayos', 'plato', 'turbina', 'malla', 'ocho', 'tres', 'telefono', 'lisa', 'artillera', 'seis', 'tapa'): P['llanta_' + k] = rim(k)
    P.update(disco=disc(), pinza=caliper(0), pastillas=pads(), campana=drum(), cintas=shoes(), espiral=coil(.052, .30, 6.0, .0068, 'spring'), espiral_corto=coil(.050, .25, 5.5, .0075, 'springred'), amortiguador=shock('shockblk'), amortiguador_sport=shock('shockyel'), parrilla=arm(), punta=knuckle(), puente=axle(), caja=gearbox())
    out = os.path.join(ROOT, 'assets/autos/piezas.glb'); save(P, out); print({k: m.tris() for k, m in P.items()}, os.path.getsize(out) // 1024, 'KB')
