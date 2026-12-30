"""Mallas: parches paramétricos triangulados con bordes exactos, y sólidos simples."""
import numpy as np, triangle
from shapely.geometry import Polygon, MultiPolygon, Point, LineString, box
from shapely.ops import unary_union

class Mesh:
    """Triángulos agrupados por material."""
    def __init__(s): s.d = {}
    def add(s, mat, V, N, F):
        if len(F) == 0: return s
        b = s.d.setdefault(mat, [[], [], [], 0])
        b[0].append(np.asarray(V, float)); b[1].append(np.asarray(N, float)); b[2].append(np.asarray(F, int) + b[3]); b[3] += len(V)
        return s
    def join(s, o):
        for m, (V, N, F, _) in o.d.items(): s.add(m, np.vstack(V), np.vstack(N), np.vstack(F))
        return s
    def mirror(s):
        o = Mesh()
        for m, (V, N, F, _) in s.d.items():
            k = np.array([-1, 1, 1.0]); o.add(m, np.vstack(V) * k, np.vstack(N) * k, np.vstack(F)[:, ::-1])
        return o
    def moved(s, M, t=(0, 0, 0)):
        o = Mesh(); M = np.asarray(M, float); NM = np.linalg.inv(M).T
        for m, (V, N, F, _) in s.d.items():
            n = np.vstack(N) @ NM.T; n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-12
            f = np.vstack(F); f = f[:, ::-1] if np.linalg.det(M) < 0 else f
            o.add(m, np.vstack(V) @ M.T + np.asarray(t, float), n, f)
        return o
    def recolor(s, a, b):
        if a in s.d:
            V, N, F, _ = s.d.pop(a); s.add(b, np.vstack(V), np.vstack(N), np.vstack(F))
        return s
    def weld(s, angle=42.0):
        """Une vértices iguales con normales parecidas, para que no se note la costura."""
        c = np.cos(np.radians(angle))
        for m, b in s.d.items():
            V, N, F = np.vstack(b[0]), np.vstack(b[1]), np.vstack(b[2])
            key = np.round(V, 4); _, inv = np.unique(key, axis=0, return_inverse=True); inv = inv.ravel()
            order = np.argsort(inv); splits = np.split(order, np.flatnonzero(np.diff(inv[order])) + 1)
            N2 = N.copy(); remap = np.arange(len(V))
            for g in splits:
                if len(g) < 2: continue
                done = set()
                for i in g:
                    if i in done: continue
                    same = [j for j in g if N[i] @ N[j] > c and j not in done]
                    n = N[same].sum(0); n /= np.linalg.norm(n) + 1e-12
                    for j in same: done.add(j); N2[j] = n; remap[j] = same[0]
            F = remap[F]; F = F[(F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 0] != F[:, 2])]
            used, F2 = np.unique(F, return_inverse=True)
            b[0], b[1], b[2], b[3] = [V[used]], [N2[used]], [F2.reshape(-1, 3)], len(used)
        return s
    def tris(s): return sum(len(np.vstack(b[2])) for b in s.d.values())

def resample(ring, h):
    r = np.asarray(ring)[:-1]; out = []
    for i in range(len(r)):
        a, b = r[i], r[(i + 1) % len(r)]; n = max(1, int(np.ceil(np.linalg.norm(b - a) / (h * 1.5))))
        if np.linalg.norm(b - a) < 1e-7: continue
        for k in range(n): out.append(a + (b - a) * k / n)
    return np.array(out)

def polys(g):
    if g.is_empty: return []
    if isinstance(g, Polygon): return [g] if g.area > 1e-6 else []
    return [p for q in g.geoms for p in polys(q)] if hasattr(g, 'geoms') else []

def fill(poly, h, inner=None):
    """Triángulos de un polígono con huecos. Devuelve puntos, caras y anillos de borde."""
    rings = [resample(poly.exterior.coords, h)] + [resample(r.coords, h) for r in poly.interiors]
    P, S = [], []; idx = []; n = 0
    for r in rings:
        P.append(r); k = np.arange(len(r)); S.append(np.c_[k, np.roll(k, -1)] + n); idx.append(k + n); n += len(r)
    d = dict(vertices=np.vstack(P), segments=np.vstack(S))
    ho = [np.array(Polygon(r).representative_point().coords[0]) for r in rings[1:]]
    if ho: d['holes'] = np.array(ho)
    if inner is not None and len(inner):  # grilla propia de la superficie: triángulos parejos y brillos limpios
        import shapely
        sh = poly.buffer(-h * .28); k = shapely.contains_xy(sh, inner[:, 0], inner[:, 1]) if not sh.is_empty else np.zeros(len(inner), bool)
        d['vertices'] = np.vstack([d['vertices'], inner[k]])
        t = triangle.triangulate(d, 'pYY'); return t['vertices'], t['triangles'], idx
    t = triangle.triangulate(d, 'pqYYa%.7f' % (h * h * 0.6))
    return t['vertices'], t['triangles'], idx

EPS = 1e-4
def normals(f, P):
    du, dv = np.array([EPS, 0]), np.array([0, EPS])
    n = np.cross(f(P + du) - f(P - du), f(P + dv) - f(P - dv))
    l = np.linalg.norm(n, axis=1, keepdims=True); return n / np.maximum(l, 1e-15) * (-1 if getattr(f, 'down', 0) else 1)

def patch(mesh, mat, f, geom, h=0.05, flange=0.0, skip=None, depth=0.0, flip=False, side=None):
    """Coloca un polígono 2D sobre la superficie f. flange: retorno hacia adentro en los bordes."""
    for poly in polys(geom):
        poly = poly.simplify(0.0002)
        if poly.is_empty or poly.area < 2e-6: continue
        P, F, rings = fill(poly, h, f.grid if hasattr(f, 'grid') and h <= .055 else None)
        V, N = f(P), normals(f, P); V0 = V - N * depth
        if flip: N = -N
        a = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
        bad = (a * N[F[:, 0]]).sum(1) < 0; F = F.copy(); F[bad] = F[bad][:, ::-1]
        mesh.add(mat, V0, N, F)
        if flange > 0:
            c = np.array(poly.representative_point().coords[0])
            for r in rings:
                nx = np.roll(r, -1); A, B = r, nx
                keep = np.ones(len(r), bool)
                if skip is not None: keep = ~np.array([skip((P[i] + P[j]) / 2) for i, j in zip(A, B)])
                T = V0[B] - V0[A]; m = (N[A] + N[B]) / 2; out = np.cross(T, m); out /= np.linalg.norm(out, axis=1, keepdims=True) + 1e-12
                # hacia afuera del material: probar un punto apenas corrido en 2D
                mid = (P[A] + P[B]) / 2; e = P[B] - P[A]; n2 = np.c_[e[:, 1], -e[:, 0]]; n2 /= np.linalg.norm(n2, axis=1, keepdims=True) + 1e-12
                test = f(mid + n2 * 2e-4) - f(mid)
                ins = np.array([poly.contains(Point(q)) for q in mid + n2 * 2e-4]); test[ins] *= -1
                sg = np.sign((out * test).sum(1)); sg[sg == 0] = 1; out *= sg[:, None]
                A, B, out = A[keep], B[keep], out[keep]
                if len(A) == 0: continue
                n = len(A); q = np.vstack([V0[A], V0[B], V0[B] - N[B] * flange, V0[A] - N[A] * flange]); k = np.arange(n)
                fa = np.vstack([np.c_[k, k + n, k + 2 * n], np.c_[k, k + 2 * n, k + 3 * n]])
                g = np.cross(q[fa[:, 1]] - q[fa[:, 0]], q[fa[:, 2]] - q[fa[:, 0]]); w = (g * np.vstack([out, out])).sum(1) < 0
                fa[w] = fa[w][:, ::-1]
                mesh.add(side or mat, q, np.vstack([out] * 4), fa)

def lathe(mesh, mat, prof, seg=40, sharp=35.0):
    """Revolución alrededor de Y de un perfil (radio, altura)."""
    p = np.array(prof, float); n = len(p); d = np.diff(p, axis=0); en = np.c_[d[:, 1], -d[:, 0]]; en /= np.linalg.norm(en, axis=1, keepdims=True) + 1e-12
    a = np.linspace(0, 2 * np.pi, seg + 1)
    for i in range(n - 1):
        na = en[i] + (en[i - 1] if i > 0 and en[i] @ en[i - 1] > np.cos(np.radians(sharp)) else 0); nb = en[i] + (en[i + 1] if i < n - 2 and en[i] @ en[i + 1] > np.cos(np.radians(sharp)) else 0)
        na, nb = na / np.linalg.norm(na), nb / np.linalg.norm(nb)
        V = np.vstack([np.c_[np.cos(a) * q[0], np.full_like(a, q[1]), np.sin(a) * q[0]] for q in (p[i], p[i + 1])])
        N = np.vstack([np.c_[np.cos(a) * q[0], np.full_like(a, q[1]), np.sin(a) * q[0]] for q in (na, nb)])
        k = np.arange(seg); m = seg + 1
        F = np.vstack([np.c_[k, k + 1, k + 1 + m], np.c_[k, k + 1 + m, k + m]])
        g = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); w = (g * N[F].mean(1)).sum(1) < 0; F[w] = F[w][:, ::-1]
        ok = np.linalg.norm(g, axis=1) > 1e-12; mesh.add(mat, V, N, F[ok])
    return mesh

def sweep(mesh, mat, path, prof, up=(0, 1, 0), closed=True, caps=True):
    """Barre un perfil 2D (lateral, arriba) a lo largo de un camino 3D."""
    p = np.asarray(path, float); q = np.asarray(prof, float); up = np.asarray(up, float)
    t = np.gradient(p, axis=0); t /= np.linalg.norm(t, axis=1, keepdims=True)
    sd = np.cross(up, t); sd /= np.linalg.norm(sd, axis=1, keepdims=True) + 1e-12; u = np.cross(t, sd)
    m = len(q); V = (p[:, None] + sd[:, None] * q[None, :, :1] + u[:, None] * q[None, :, 1:]).reshape(-1, 3)
    d = np.roll(q, -1, 0) - np.roll(q, 1, 0); n2 = np.c_[d[:, 1], -d[:, 0]]; n2 /= np.linalg.norm(n2, axis=1, keepdims=True) + 1e-12
    if ((q - q.mean(0)) * n2).sum() < 0: n2 = -n2
    N = (sd[:, None] * n2[None, :, :1] + u[:, None] * n2[None, :, 1:]).reshape(-1, 3)
    F = []; e = m if closed else m - 1
    for i in range(len(p) - 1):
        k = np.arange(e); k2 = (k + 1) % m; a, b = i * m, (i + 1) * m
        F += [np.c_[k + a, k2 + a, k2 + b], np.c_[k + a, k2 + b, k + b]]
    F = np.vstack(F); g = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); w = (g * N[F].mean(1)).sum(1) < 0; F[w] = F[w][:, ::-1]
    mesh.add(mat, V, N, F)
    if caps and closed:
        for i, s in ((0, -1), (len(p) - 1, 1)):
            v = V[i * m:(i + 1) * m]; c = v.mean(0); vv = np.vstack([v, c]); k = np.arange(m); f = np.c_[k, (k + 1) % m, np.full(m, m)]
            nn = np.tile(t[i] * s, (m + 1, 1)); g = np.cross(vv[f[:, 1]] - vv[f[:, 0]], vv[f[:, 2]] - vv[f[:, 0]]); w = (g * nn[0]).sum(1) < 0; f[w] = f[w][:, ::-1]
            mesh.add(mat, vv, nn, f)
    return mesh

def circ(r, n=12, sx=1.0): a = np.linspace(0, 2 * np.pi, n, endpoint=False); return np.c_[np.cos(a) * r * sx, np.sin(a) * r]
def rrect(w, h, r, n=5):
    o = []
    for cx, cy, a0 in ((w / 2 - r, h / 2 - r, 0), (-w / 2 + r, h / 2 - r, 90), (-w / 2 + r, -h / 2 + r, 180), (w / 2 - r, -h / 2 + r, 270)):
        for k in range(n + 1): a = np.radians(a0 + 90 * k / n); o.append((cx + r * np.cos(a), cy + r * np.sin(a)))
    return np.array(o)

def rbox(mesh, mat, c, size, r=0.02, n=4, M=None):
    """Caja con todos los cantos redondeados."""
    s = np.array(size, float) / 2; r = min(r, s.min() * 0.999); V, N, F = [], [], []; k0 = 0
    g = np.unique(np.r_[np.linspace(-1, -0.999, 1), np.linspace(-1, 1, 2)]); a = np.linspace(0, np.pi / 4, n + 1)
    t = np.tan(a); ed = np.r_[-1 * np.ones(1), -1 + 0 * t[:0]]
    for ax in range(3):
        for sg in (-1, 1):
            u, v = (ax + 1) % 3, (ax + 2) % 3
            def line(L):  # posiciones interiores y ángulos de esquina
                return [(-L, -x) for x in t[::-1]] + [(L, x) for x in t]
            lu, lv = line(s[u] - r), line(s[v] - r); m = len(lu); 
            for pu, du in lu:
                for pv, dv in lv:
                    n_ = np.zeros(3); n_[ax] = sg; n_[u] = du; n_[v] = dv; n_ /= np.linalg.norm(n_)
                    p = np.zeros(3); p[ax] = sg * (s[ax] - r); p[u] = pu; p[v] = pv; V.append(p + n_ * r); N.append(n_)
            for i in range(m - 1):
                for j in range(m - 1): q = k0 + i * m + j; F += [(q, q + 1, q + m + 1), (q, q + m + 1, q + m)]
            k0 += m * m
    V, N, F = np.array(V), np.array(N), np.array(F); gg = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); w = (gg * N[F].mean(1)).sum(1) < 0; F[w] = F[w][:, ::-1]
    F = F[np.linalg.norm(gg, axis=1) > 1e-13]
    if M is not None: V, N = V @ np.asarray(M).T, N @ np.asarray(M).T
    mesh.add(mat, V + np.asarray(c, float), N, F); return mesh

def rot(ax, deg):
    a = np.radians(deg); c, s = np.cos(a), np.sin(a)
    return np.array({'x': [[1, 0, 0], [0, c, -s], [0, s, c]], 'y': [[c, 0, s], [0, 1, 0], [-s, 0, c]], 'z': [[c, -s, 0], [s, c, 0], [0, 0, 1]]}[ax], float)
def aim(n):
    """Matriz que lleva Y a la dirección n."""
    n = np.asarray(n, float); n = n / np.linalg.norm(n); a = np.array([0, 1.0, 0]) if abs(n[1]) < 0.95 else np.array([1.0, 0, 0]); x = np.cross(a, n); x /= np.linalg.norm(x); z = np.cross(x, n); return np.c_[x, n, z]

def save(parts, path):
    """Escribe un .glb con un nodo por pieza y un material por nombre."""
    import json, struct
    mats, nodes, meshes, acc, views, buf = [], [], [], [], [], bytearray()
    def put(a, target, kind, comp):
        while len(buf) % 4: buf.append(0)
        o = len(buf); buf.extend(a.tobytes()); views.append(dict(buffer=0, byteOffset=o, byteLength=a.nbytes, target=target))
        if comp == 5120: views[-1]['byteStride'] = 4
        d = dict(bufferView=len(views) - 1, componentType=comp, count=len(a) if kind != 'SCALAR' else a.size, type=kind)
        if kind == 'VEC3' and target == 34962 and comp == 5126: d['min'] = a.min(0).tolist(); d['max'] = a.max(0).tolist()
        if comp == 5120: d['normalized'] = True
        acc.append(d); return len(acc) - 1
    for name, v in parts.items():
        m, pos = v if isinstance(v, tuple) else (v, (0, 0, 0)); pr = []; m.weld()
        for mat, b in m.d.items():
            if mat not in mats: mats.append(mat)
            V, N, F = b[0][0].astype('<f4'), b[1][0].astype('<f4'), b[2][0]
            uv = np.zeros((len(V), 2), '<f4')
            big = len(V) > 65535; i = F.astype('<u4' if big else '<u2').ravel()
            pr.append(dict(attributes=dict(POSITION=put(V, 34962, 'VEC3', 5126), NORMAL=put(np.c_[np.clip(np.round(N * 127), -127, 127), np.zeros(len(N))].astype('i1'), 34962, 'VEC3', 5120)), indices=put(i, 34963, 'SCALAR', 5125 if big else 5123), material=mats.index(mat)))
        if not pr: continue
        meshes.append(dict(name=name, primitives=pr)); nodes.append(dict(name=name, mesh=len(meshes) - 1, translation=[float(x) for x in pos]))
    while len(buf) % 4: buf.append(0)
    j = dict(asset=dict(version='2.0'), extensionsUsed=['KHR_mesh_quantization'], scene=0, scenes=[dict(nodes=list(range(len(nodes))))], nodes=nodes, meshes=meshes, materials=[dict(name=x, pbrMetallicRoughness=dict(roughnessFactor=0.5)) for x in mats], accessors=acc, bufferViews=views, buffers=[dict(byteLength=len(buf))])
    js = json.dumps(j, separators=(',', ':')).encode(); js += b' ' * (-len(js) % 4)
    with open(path, 'wb') as f: f.write(struct.pack('<4sII', b'glTF', 2, 28 + len(js) + len(buf)) + struct.pack('<I4s', len(js), b'JSON') + js + struct.pack('<I4s', len(buf), b'BIN\0') + buf)
