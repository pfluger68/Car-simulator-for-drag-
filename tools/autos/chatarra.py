"""Autos aplastados para las pilas del desarmadero, a partir de los de tránsito.  python chatarra.py"""
import os, numpy as np, trimesh, fast_simplification as fs
A = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'assets', 'autos'); R = np.random.default_rng(3); sc = trimesh.Scene()
GRIS = {'paint': 1.0, 'trim': .10, 'liner': .07, 'seat': .16, 'chrome': .42}
for n, src in enumerate(('nandu', 'hornero', 'churrinche')):
    g = trimesh.load(f'{A}/t_{src}.glb'); V, F, K = [], [], []; k = 0
    for m in g.geometry.values():
        v = GRIS.get(m.visual.material.name)
        if v is None: continue
        w = trimesh.Trimesh(m.vertices, m.faces, process=False); w.merge_vertices(merge_tex=True, merge_norm=True); goal = {'paint': 3000, 'chrome': 500, 'trim': 500, 'liner': 700, 'seat': 400}[m.visual.material.name]
        p, f = fs.simplify(w.vertices.astype('f4'), w.faces.astype('i4'), target_count=min(goal, len(w.faces) - 4)); V.append(p); F.append(f + k); K.append(np.full(len(p), v)); k += len(p)
    V, F, K = np.vstack(V), np.vstack(F), np.concatenate(K); y = V[:, 1]; h = y.max()
    a, b = R.uniform(0, 6, 2); V[:, 1] = np.where(y > .8, .8 + (y - .8) * (.34 + .16 * np.sin(V[:, 2] * 1.7 + a)), y) * (.94 + .05 * np.sin(V[:, 2] * 2.3 + b)) - .10
    V += .035 * np.sin(V[:, [2, 0, 1]] * 5.1 + a) * np.sin(V[:, [1, 2, 0]] * 3.7 + b)
    t = trimesh.Trimesh(V[:, [2, 1, 0]] * [1, 1, -1], F, process=False)  # largo sobre X
    c = np.ones((len(V), 4)); c[:, :3] = K[:, None]; t.visual = trimesh.visual.ColorVisuals(t, vertex_colors=(c * 255).astype('u1')); t.vertex_normals; sc.add_geometry(t, node_name=f'chatarra_{n}', geom_name=f'chatarra_{n}'); print(src, len(F), t.extents)
sc.export(f'{A}/chatarra.glb')
