"""Piezas de fundición con campos de distancia: uniones redondeadas, caras mecanizadas y mugre por rincón.
Cada pieza sale como triángulos por material, con color de vértice R = rincón tapado, G = canto expuesto."""
import os, sys, json, struct
import numpy as np, fast_simplification
from skimage.measure import marching_cubes
from numba import njit, prange
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'autos'))
import malla
from malla import rot, aim, rrect, circ
F = np.float32
v3 = lambda *a: np.array(a, F)

class Prim:
    def __init__(s, f, lo, hi): s.f, s.lo, s.hi = f, np.asarray(lo, F), np.asarray(hi, F)
    def at(s, M=None, t=(0, 0, 0)):
        M = np.eye(3) if M is None else np.asarray(M, float); t = np.asarray(t, float); Mi = np.linalg.inv(M).astype(F); f = s.f; tf = t.astype(F)
        c = np.array([[(s.lo, s.hi)[i][0], (s.lo, s.hi)[j][1], (s.lo, s.hi)[k][2]] for i in (0, 1) for j in (0, 1) for k in (0, 1)]) @ M.T + t
        return Prim(lambda p: f((p - tf) @ Mi.T), c.min(0), c.max(0))

ln = lambda a: np.sqrt((a * a).sum(-1))
def box(c, size, r=0.0):
    c, h = np.asarray(c, F), np.asarray(size, F) / 2
    def f(p): q = np.abs(p - c) - h + r; return ln(np.maximum(q, 0)) + np.minimum(q.max(-1), 0) - r
    return Prim(f, c - h, c + h)
def _axis(a, b): a, b = np.asarray(a, F), np.asarray(b, F); d = b - a; L = np.linalg.norm(d); return a, b, d / L, L
def cyl(a, b, r, rd=0.0, r2=None):
    a, b, d, L = _axis(a, b); r2 = r if r2 is None else r2; m = max(r, r2)
    def f(p):
        q = p - a; t = q @ d; x = ln(q - t[..., None] * d); rr = r + (r2 - r) * np.clip(t / L, 0, 1); u = np.stack([x - rr + rd, np.abs(t - L / 2) - L / 2 + rd], -1)
        return ln(np.maximum(u, 0)) + np.minimum(u.max(-1), 0) - rd
    return Prim(f, np.minimum(a, b) - m, np.maximum(a, b) + m)
def tor(c, n, R, r):
    c, n = np.asarray(c, F), np.asarray(n, F)
    def f(p): q = p - c; t = q @ n; return np.hypot(ln(q - t[..., None] * n) - R, t) - r
    return Prim(f, c - R - r, c + R + r)
def spline(pts, sub=5):
    p = np.asarray(pts, float); n = len(p)
    if n < 3: return p
    o = []
    for i in range(n - 1):
        a, b, c, d = p[max(i - 1, 0)], p[i], p[i + 1], p[min(i + 2, n - 1)]
        for k in range(sub): t = k / sub; o.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return np.array(o + [p[-1]])
def tube(pts, r, r2=None, sub=5, sx=1.0):
    P = spline(pts, sub).astype(F); n = len(P); R = np.linspace(r, r if r2 is None else r2, n).astype(F); m = R.max()
    def f(p): return _tube(p.reshape(-1, 3), P, R).reshape(p.shape[:-1])
    return Prim(f, P.min(0) - m, P.max(0) + m)
@njit(parallel=True, fastmath=True, cache=True)
def _tube(p, P, R):
    o = np.empty(len(p), np.float32)
    for i in prange(len(p)):
        best = 1e9
        for k in range(len(P) - 1):
            ax, ay, az = P[k]; dx = P[k + 1, 0] - ax; dy = P[k + 1, 1] - ay; dz = P[k + 1, 2] - az; qx = p[i, 0] - ax; qy = p[i, 1] - ay; qz = p[i, 2] - az
            t = (qx * dx + qy * dy + qz * dz) / (dx * dx + dy * dy + dz * dz + 1e-12); t = min(max(t, 0.), 1.)
            d = np.sqrt((qx - t * dx) ** 2 + (qy - t * dy) ** 2 + (qz - t * dz) ** 2) - (R[k] + (R[k + 1] - R[k]) * t)
            if d < best: best = d
        o[i] = best
    return o
@njit(parallel=True, fastmath=True, cache=True)
def _poly(x, y, P):
    o = np.empty(len(x), np.float32); n = len(P)
    for i in prange(len(x)):
        best = 1e9; s = 1.0
        for k in range(n):
            ax, ay = P[k]; bx, by = P[k - 1]; ex = bx - ax; ey = by - ay; wx = x[i] - ax; wy = y[i] - ay
            t = min(max((wx * ex + wy * ey) / (ex * ex + ey * ey + 1e-14), 0.), 1.); d = (wx - ex * t) ** 2 + (wy - ey * t) ** 2
            if d < best: best = d
            c1 = y[i] >= ay; c2 = y[i] < by; c3 = ex * wy > ey * wx
            if (c1 and c2 and c3) or (not c1 and not c2 and not c3): s = -s
        o[i] = s * np.sqrt(best)
    return o
def ext(poly, z0, z1, rd=0.0):
    """Contorno 2D (x, y) extruido en z."""
    P = np.asarray(poly, F); c, h = (z0 + z1) / 2, abs(z1 - z0) / 2
    def f(p):
        d = _poly(p[..., 0].ravel(), p[..., 1].ravel(), P).reshape(p.shape[:-1]); u = np.stack([d + rd, np.abs(p[..., 2] - c) - h + rd], -1)
        return ln(np.maximum(u, 0)) + np.minimum(u.max(-1), 0) - rd
    return Prim(f, [*P.min(0), min(z0, z1)], [*P.max(0), max(z0, z1)])
def rev(prof, rd=0.0):
    """Perfil cerrado (radio, y) girado alrededor de Y."""
    P = np.asarray(prof, F); m = P[:, 0].max()
    f = lambda p: _poly(np.hypot(p[..., 0], p[..., 2]).ravel().astype(F), p[..., 1].ravel(), P).reshape(p.shape[:-1])
    return Prim(f, [-m, P[:, 1].min(), -m], [m, P[:, 1].max(), m])
_font = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'assets', 'fonts', 'BarlowCondensed-Bold.ttf')
def text(s, size, depth):
    """Letras en relieve en el plano XY, centradas; salen hacia +Z."""
    from PIL import Image, ImageDraw, ImageFont
    from scipy.ndimage import distance_transform_edt as edt, map_coordinates
    k = 64; ft = ImageFont.truetype(_font, k); b = ft.getbbox(s); pad = 12; im = Image.new('L', (b[2] - b[0] + 2 * pad, b[3] - b[1] + 2 * pad)); ImageDraw.Draw(im).text((pad - b[0], pad - b[1]), s, font=ft, fill=255)
    a = np.asarray(im) > 127; mm = size / (b[3] - b[1]); d = ((edt(~a) - edt(a)) * mm).astype(F); H, W = d.shape
    def f(p):
        x = p[..., 0] / mm + W / 2; y = H / 2 - p[..., 1] / mm; q = map_coordinates(d, [y.ravel(), x.ravel()], order=1, mode='nearest').reshape(x.shape); return np.maximum(q, np.abs(p[..., 2]) - depth)
    return Prim(f, [-W * mm / 2, -H * mm / 2, -depth], [W * mm / 2, H * mm / 2, depth])

class Solid:
    """Lista de operaciones. k = radio de empalme. mach = la cara cortada queda mecanizada."""
    def __init__(s, mat): s.mat, s.ops = mat, []
    def add(s, p, k=.004, mach=None): s.ops.append((1, p, k, mach)); return s
    def cut(s, p, k=.0012, mach=None): s.ops.append((-1, p, k, mach)); return s
    def clip(s, p, k=.0012, mach=None): s.ops.append((0, p, k, mach)); return s
    def field(s, p, ctr=None, rad=0.0, reach=.03):
        """p: (B, n, 3) por bloques, con centro y radio de cada bloque para saltear lo lejano."""
        f = np.full(p.shape[:-1], 1.0, F)
        for kind, q, k, _ in s.ops:
            if kind == 0: on = np.arange(len(p))
            else: on = np.flatnonzero(((ctr > q.lo - rad - reach - k) & (ctr < q.hi + rad + reach + k)).all(1))
            if not len(on): continue
            for c in np.array_split(on, max(1, len(on) // 3000)):
                d = q.f(p[c]).astype(F); a = f[c]
                if kind == 1: h = np.maximum(k - np.abs(a - d), 0) / max(k, 1e-9); f[c] = np.minimum(a, d) - h * h * k * .25
                else:
                    if kind == -1: d = -d
                    h = np.maximum(k - np.abs(a - d), 0) / max(k, 1e-9); f[c] = np.maximum(a, d) + h * h * k * .25
        return f
    def pts(s, p):
        """Campo en puntos sueltos."""
        p = np.asarray(p, F); key = np.floor(p / .02).astype(int); _, inv, n = np.unique(key, axis=0, return_inverse=True, return_counts=True); o = np.argsort(inv.ravel()); out = np.empty(len(p), F)
        w = 64; m = -len(o) % w; oo = np.r_[o, np.repeat(o[-1:], m)].reshape(-1, w); q = p[oo]; lo, hi = q.min(1), q.max(1); c = (lo + hi) / 2; r = (hi - lo).max(1) / 2
        f = s.field(q, c, r[:, None], .05); out[oo.ravel()] = f.ravel(); return out
    def grad(s, p, e=.0005):
        g = np.stack([s.pts(p + np.eye(3, dtype=F)[i] * e) - s.pts(p - np.eye(3, dtype=F)[i] * e) for i in range(3)], -1); return g / (np.linalg.norm(g, axis=1, keepdims=True) + 1e-9)
    def mesh(s, h=.0015, tris=12000, split=.030, clean=True):
        lo = np.min([q.lo for k, q, _, _ in s.ops if k == 1], 0) - 3 * h; hi = np.max([q.hi for k, q, _, _ in s.ops if k == 1], 0) + 3 * h
        n = 8; nb = np.ceil((hi - lo) / h / n).astype(int) + 1; I = np.stack(np.meshgrid(*[np.arange(x) for x in nb], indexing='ij'), -1).reshape(-1, 3)
        ctr = (lo + (I * n + (n - 1) / 2) * h).astype(F); R = h * n * .87; fc = s.field(ctr[:, None], ctr, 0.0, .03)[:, 0]
        near = np.abs(fc) < R + .008; g = np.where(fc < 0, -1, 1).astype(F); V = np.repeat(g, n ** 3).reshape(-1, n, n, n)
        o = np.stack(np.meshgrid(*[np.arange(n)] * 3, indexing='ij'), -1).reshape(-1, 3) * h; ii = np.flatnonzero(near)
        for c in np.array_split(ii, max(1, len(ii) // 6000)): V[c] = s.field((ctr[c][:, None] - (n - 1) / 2 * h + o).astype(F), ctr[c], R).reshape(-1, n, n, n)
        V = V.reshape(*nb, n, n, n).transpose(0, 3, 1, 4, 2, 5).reshape(*(nb * n))
        P, T, _, _ = marching_cubes(V, 0.0); del V
        P = (P * h + lo).astype(F); T = T.astype(np.int64)
        if clean: P, T = biggest(P, T)
        for agg in (1, 3, 5):  # de a poco: así no se deforman los agujeros
            if len(T) > tris: P, T = fast_simplification.simplify(P, T.astype(np.int32), target_count=tris, agg=agg)
        P = np.asarray(P, F); T = np.asarray(T, np.int64)
        for _ in range(4): d = s.pts(P); P = P - s.grad(P) * np.clip(d, -h, h)[:, None]
        for _ in range(5):
            m = len(T); P, T = halve(P, T, split)
            if len(T) == m: break
        N = s.grad(P, .0007); g = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]); fn = g / (np.linalg.norm(g, axis=1, keepdims=True) + 1e-15)
        w = (fn * N[T].mean(1)).sum(1).mean() < 0
        if w: T = T[:, ::-1]; fn = -fn
        N = N.astype(F); bad = (fn[:, None] * N[T]).sum(-1).min(1) < .2  # normales dudosas en cantos muy finos
        ao = np.zeros(len(P), F); w_ = 0
        for t, k in ((.003, 1.), (.007, 1.), (.015, 1.), (.03, 1.), (.045, .7)): ao += k * np.clip(1 - s.pts(P + N * t) / t, 0, 1); w_ += k
        ao = np.clip(1 - ao / w_ * 1.15, 0, 1); ed = np.clip(1 + s.pts(P - N * .0035) / .0035, 0, 1) * 1.6; C = np.c_[ao, np.clip(ed, 0, 1)]
        # separar caras mecanizadas
        ms = [(k, q, m) for k, q, _, m in s.ops if m]; lab = np.full(len(T), s.mat, dtype=object); fc = P[T].mean(1)
        for k, q, m in ms:
            c = (fc > q.lo - .002).all(1) & (fc < q.hi + .002).all(1) if k == -1 or k == 1 else np.ones(len(T), bool); i = np.flatnonzero(c)
            if not len(i): continue
            ok = np.abs(q.f(P[T[i]].reshape(-1, 3))).reshape(-1, 3).max(1) < .0007; e = .0005; gq = np.stack([q.f(fc[i] + np.eye(3, dtype=F)[j] * e) - q.f(fc[i] - np.eye(3, dtype=F)[j] * e) for j in range(3)], -1); gq /= np.linalg.norm(gq, axis=1, keepdims=True) + 1e-9
            lab[i[ok & (np.abs((gq * fn[i]).sum(1)) > .93)]] = m
        o = Out()
        for m in dict.fromkeys(lab):
            f = T[lab == m]; b = bad[lab == m]; u, inv = np.unique(f, return_inverse=True); f2 = inv.reshape(-1, 3); VV, NN, CC = P[u], N[u].copy(), C[u]
            if b.any():  # vértices propios con la normal de la cara
                fi = np.flatnonzero(b); k = f[fi]; base = len(VV); ex = np.arange(len(fi) * 3).reshape(-1, 3) + base; VV = np.vstack([VV, P[k].reshape(-1, 3)]); nn = np.where(((fn[lab == m][fi])[:, None] * N[k]).sum(-1, keepdims=True) < .2, fn[lab == m][fi][:, None], N[k]); NN = np.vstack([NN, nn.reshape(-1, 3)]); CC = np.vstack([CC, C[k].reshape(-1, 2)]); f2 = f2.copy(); f2[fi] = ex
            o.put(m, VV, NN, f2, CC)
        return o

def biggest(P, T, keep=.004):
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import connected_components as cc
    n = len(P); A = coo_matrix((np.ones(len(T) * 2), (np.r_[T[:, 0], T[:, 1]], np.r_[T[:, 1], T[:, 2]])), (n, n)); k, l = cc(A, False); c = np.bincount(l[T[:, 0]], minlength=k); ok = c >= max(c.max() * keep, 60); T = T[ok[l[T[:, 0]]]]; u, i = np.unique(T, return_inverse=True); return P[u], i.reshape(-1, 3)

def halve(P, T, L):
    """Parte las aristas largas sin dejar uniones en T."""
    E = np.sort(np.stack([T, np.roll(T, -1, 1)], -1), -1).reshape(-1, 2); u, inv = np.unique(E, axis=0, return_inverse=True); inv = inv.reshape(-1, 3); lg = np.linalg.norm(P[u[:, 0]] - P[u[:, 1]], axis=1) > L
    if not lg.any(): return P, T
    idx = np.full(len(u), -1); idx[lg] = len(P) + np.arange(lg.sum()); P = np.vstack([P, (P[u[lg, 0]] + P[u[lg, 1]]) / 2]).astype(F); m = idx[inv]; n = (m >= 0).sum(1); out = [T[n == 0]]
    for r in range(3):
        t, q = np.roll(T, -r, 1), np.roll(m, -r, 1)
        a = (n == 1) & (q[:, 0] >= 0); out += [np.c_[t[a, 0], q[a, 0], t[a, 2]], np.c_[q[a, 0], t[a, 1], t[a, 2]]]
        a = (n == 2) & (q[:, 2] < 0); out += [np.c_[q[a, 0], t[a, 1], q[a, 1]], np.c_[t[a, 0], q[a, 0], q[a, 1]], np.c_[t[a, 0], q[a, 1], t[a, 2]]]
    a = n == 3; t, q = T[a], m[a]; out += [np.c_[t[:, 0], q[:, 0], q[:, 2]], np.c_[q[:, 0], t[:, 1], q[:, 1]], np.c_[q[:, 2], q[:, 1], t[:, 2]], q]
    return P, np.vstack(out)

class Out:
    """Triángulos por material con color de vértice."""
    def __init__(s): s.d = {}
    def put(s, m, V, N, T, C=None):
        if len(T): s.d.setdefault(m, []).append((np.asarray(V, F), np.asarray(N, F), np.asarray(T, np.int64), np.tile(F([1, 0]), (len(V), 1)) if C is None else np.asarray(C, F)))
        return s
    def join(s, *os_):
        for o in os_:
            if isinstance(o, malla.Mesh):
                o.weld()
                for m, b in o.d.items(): s.put(m, b[0][0], b[1][0], b[2][0])
            else:
                for m, L in o.d.items(): s.d.setdefault(m, []).extend(L)
        return s
    def moved(s, M=None, t=(0, 0, 0)):
        M = np.eye(3) if M is None else np.asarray(M, float); NM = np.linalg.inv(M).T; o = Out(); fl = np.linalg.det(M) < 0
        for m, L in s.d.items():
            for V, N, T, C in L: n = N @ NM.T; n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-12; o.put(m, V @ M.T + np.asarray(t), n, T[:, ::-1] if fl else T, C)
        return o
    def mirror(s): return s.moved(np.diag([-1., 1, 1]))
    def recolor(s, a, b):
        if a in s.d: s.d.setdefault(b, []).extend(s.d.pop(a))
        return s
    def tris(s): return sum(len(l[2]) for L in s.d.values() for l in L)

def save(parts, path):
    mats, nodes, meshes, acc, views, buf = [], [], [], [], [], bytearray()
    def put(a, target, kind, comp, norm=False):
        while len(buf) % 4: buf.append(0)
        o = len(buf); buf.extend(a.tobytes()); views.append(dict(buffer=0, byteOffset=o, byteLength=a.nbytes, target=target)); views[-1].update(dict(byteStride=4) if comp == 5120 else {}); d = dict(bufferView=len(views) - 1, componentType=comp, count=len(a) if kind != 'SCALAR' else a.size, type=kind)
        if norm: d['normalized'] = True
        if comp == 5126: d['min'] = a.min(0).tolist(); d['max'] = a.max(0).tolist()
        acc.append(d); return len(acc) - 1
    for name, p in parts.items():
        pr = []
        for m, L in p.d.items():
            if m not in mats: mats.append(m)
            k = np.cumsum([0] + [len(l[0]) for l in L]); V = np.vstack([l[0] for l in L]); N = np.vstack([l[1] for l in L]); N = np.c_[np.clip(np.round(N * 127), -127, 127), np.zeros(len(N))].astype('i1'); T = np.vstack([l[2] + k[i] for i, l in enumerate(L)]); C = np.vstack([l[3] for l in L]); c = np.c_[np.clip(C * 255 + .5, 0, 255), np.zeros(len(C)), np.full(len(C), 255)].astype('u1')
            pr.append(dict(attributes=dict(POSITION=put(V.astype('<f4'), 34962, 'VEC3', 5126), NORMAL=put(N, 34962, 'VEC3', 5120, True), COLOR_0=put(c, 34962, 'VEC4', 5121, True)), indices=put(T.astype('<u4' if len(V) > 65535 else '<u2').ravel(), 34963, 'SCALAR', 5125 if len(V) > 65535 else 5123), material=mats.index(m)))
        meshes.append(dict(name=name, primitives=pr)); nodes.append(dict(name=name, mesh=len(meshes) - 1))
    while len(buf) % 4: buf.append(0)
    j = dict(asset=dict(version='2.0'), extensionsUsed=['KHR_mesh_quantization'], scene=0, scenes=[dict(nodes=list(range(len(nodes))))], nodes=nodes, meshes=meshes, materials=[dict(name=x, pbrMetallicRoughness=dict(roughnessFactor=.5)) for x in mats], accessors=acc, bufferViews=views, buffers=[dict(byteLength=len(buf))])
    js = json.dumps(j, separators=(',', ':')).encode(); js += b' ' * (-len(js) % 4)
    with open(path, 'wb') as f: f.write(struct.pack('<4sII', b'glTF', 2, 28 + len(js) + len(buf)) + struct.pack('<I4s', len(js), b'JSON') + js + struct.pack('<I4s', len(buf), b'BIN\0') + buf)
