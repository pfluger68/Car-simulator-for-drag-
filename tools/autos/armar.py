"""Arma cada auto en paneles y lo guarda en assets/autos/<id>.glb.  python armar.py [id...]"""
import json, sys, os
from carroceria import *
import detalles
from shapely.affinity import scale as sscale, rotate as srot, translate as stra

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
CARS = json.load(open(os.path.join(ROOT, 'data/cars.json')))
PG = Polygon

def build(id):
    s = Body(id, CARS[id]); b, st, c = s.b, s.st, s.c; mod = s.mod; P = {}
    M = lambda n: P.setdefault(n, Mesh())
    sg = s.sg; Zs = lambda z: float(s.s_of_z(z)); T = lambda u: float(s.T(u)); RT = lambda u: float(s.rim_t(u))
    d4 = c.get('doors', 2) == 4; pick = st.get('pickup'); van = st.get('furgon'); hatch = b['roof_b'] > .8
    # --- Cortes a lo largo ---
    zdf = s.zc - .06 - (.10 if mod else .02); zcab = s.Z(b['roof_b'])
    door_len = (min(1.02, s.fz - s.rz) if d4 else 1.18)
    if pick: door_len = s.zc - s.Z(b['deck']) - .02
    zdf = min(zdf, s.fz - s.Raf - .10); zd1 = zdf - door_len
    if not d4 and not pick: zd1 = max(zd1, s.rz + s.Ra * .55)
    zd2 = max(zd1 - .82, s.rz - .02) if d4 else zd1
    sdf, sd1, sd2 = Zs(zdf), Zs(zd1), Zs(zd2); saf0, saf1 = Zs(s.fz + s.Raf), Zs(s.fz - s.Raf); sar0, sar1 = Zs(s.rz + s.Ra), Zs(s.rz - s.Ra)
    ejes = ((s.fz, s.Rf, s.Raf), (s.rz, s.R, s.Ra))
    arch = unary_union([Point(Zs(z), r).buffer(ra, 48) for z, r, ra in ejes] + [box(Zs(z + ra), -1, Zs(z - ra), r) for z, r, ra in ejes])
    def region(a, z, lo=None, hi=None, top=True):
        u = np.r_[a, sg[(sg > a + 1e-3) & (sg < z - 1e-3)], z]
        up = [(q, T(q)) for q in u] if hi is None else [(a, hi), (z, hi)] if np.isscalar(hi) else hi
        dn = [(q, float(s.bot(q))) for q in u] if lo is None else [(a, lo), (z, lo)]
        return PG(up + dn[::-1]).buffer(0)
    def strip(a, z, q0=0.0, q1=E_):
        u = np.r_[a, sg[(sg > a + 1e-3) & (sg < z - 1e-3)], z]; return PG([(q, q0) for q in u] + [(q, q1) for q in u[::-1]])
    rimskip = lambda p: p[1] > s.T(p[0]) - .003 or p[0] < .002 or p[0] > s.S - .002
    stripskip = lambda p: p[1] < .002 or p[0] < .002 or p[0] > s.S - .002
    cut = lambda *L: unary_union([LineString(q).buffer(GAP / 2, cap_style=2) for q in L])
    HB = lambda a, z: np.array([s.rim(q, E_) for q in np.r_[a, sg[(sg > a + 1e-3) & (sg < z - 1e-3)], z]])
    def band(n, g, mat='paint', fl=.016, **k): patch(M(n), mat, s.B, g, G, fl, rimskip, **k)
    def brim(n, a, z, mat='paint'): patch(M(n), mat, s.K, strip(a, z), G, .014, stripskip)
    def half(n):  # paneles que cruzan el centro
        m = P[n]; m.join(m.mirror())
    # --- Trompa ---
    sc = Zs(s.L/2 - .30) if False else None
    zc_front = s.L/2 - (.13 if mod else .05) - st['rc'] * .9; s1 = Zs(min(zc_front, s.fz + s.Raf + .06)); s1 = min(s1, saf0 - .03) if saf0 - .03 > .5 else s1
    top0 = T(.2); ny = b['nose']; xw = s.W
    H = []; opens = []; fr = st['front']
    sn = lambda x: float(np.interp(x, s.cx(np.linspace(0, 1.2 * xw, 400)) , np.linspace(0, 1.2 * xw, 400))) if x < xw * .85 else x
    if mod:
        yh = RT(.6 * xw) + .002; s_in, s_out = xw * .60, xw * 1.17
        if fr == 'musculo': hl = PG([(s_in - .05, yh - .020), (s_in + .02, yh + .012), (s_out + .02, yh + .035), (s_out + .10, yh + .012), (s_out - .02, yh - .062), (s_in + .06, yh - .085)])
        elif fr == 'oval': cx_ = (s_in + s_out) / 2 + .03; hl = PG([(cx_ + .185 * np.cos(a) - .02 * np.sin(a), yh - .042 + .058 * np.sin(a) + .030 * np.cos(a)) for a in np.linspace(0, 2 * np.pi, 40)[:-1]])
        elif fr == 'led': hl = PG([(s_in - .10, yh - .062), (s_in - .02, yh - .022), (s_out + .06, yh + .022), (s_out + .20, yh + .042), (s_out + .06, yh - .018), (s_in + .02, yh - .078)])
        elif fr == 'fino': hl = PG([(s_in - .04, yh - .055), (s_in + .02, yh - .010), (s_out + .10, yh + .036), (s_out + .20, yh + .045), (s_out + .04, yh - .035), (s_in + .07, yh - .088)])
        else: hl = PG([(s_in - .07, yh - .085), (s_in - .05, yh - .010), (s_out - .02, yh + .030), (s_out + .13, yh + .040), (s_out + .03, yh - .070), (s_in + .04, yh - .105)])
        hl = hl.buffer(-.012).buffer(.024, 6).buffer(-.012); H = [('poly', hl)]
        gw = s_in - .075
        if fr == 'musculo': gr = PG([(-gw - .02, yh - .012), (gw + .02, yh - .012), (gw - .03, yh - .150), (-gw + .03, yh - .150)]); inn = PG([(-gw + .02, .375), (gw - .02, .375), (gw - .10, .285), (-gw + .10, .285)])
        elif fr == 'oval': gr = PG([(-gw + .10, yh - .060), (gw - .10, yh - .060), (gw - .13, yh - .095), (-gw + .13, yh - .095)]); inn = PG([(-gw + .02, .40), (gw - .02, .40), (gw + .03, .27), (-gw - .03, .27)])
        elif fr == 'led': gr = PG([(-gw + .04, yh - .075), (gw - .04, yh - .075), (gw + .03, yh - .17), (gw - .09, .33), (-gw + .09, .33), (-gw - .03, yh - .17)]); inn = PG([(-gw + .05, .318), (gw - .05, .318), (gw - .10, .255), (-gw + .10, .255)])
        elif fr == 'fino': gr = None; inn = PG([(-gw - .06, .43), (gw + .06, .43), (gw - .02, .27), (-gw + .02, .27)])
        else: gr = PG([(-gw + .06, yh - .025), (gw - .06, yh - .025), (gw - .12, yh - .100), (-gw + .12, yh - .100)]); inn = PG([(-gw - .02, .40), (gw + .02, .40), (gw + .06, .28), (-gw - .06, .28)])
        pr = st.get('parrilla')
        if pr == 'sin': gr = None
        elif pr == 'partida': gr = PG([(.030, yh - .025), (gw - .05, yh - .020), (gw - .08, yh - .125), (.045, yh - .135)])
        elif pr == 'grande': gr = PG([(-gw + .02, yh - .015), (gw - .02, yh - .015), (gw + .02, yh - .13), (gw - .12, .36), (-gw + .12, .36), (-gw - .02, yh - .13)]); inn = PG([(-gw + .04, .325), (gw - .04, .325), (gw - .08, .265), (-gw + .08, .265)])
        elif pr == 'escudo': gr = PG([(-.15, yh - .015), (.15, yh - .015), (.17, yh - .10), (.09, .37), (-.09, .37), (-.17, yh - .10)]); inn = PG([(-gw + .02, .335), (gw - .02, .335), (gw - .04, .27), (-gw + .04, .27)])
        elif pr == 'boca': gr = None; inn = PG([(-gw + .06, .50), (gw - .06, .50), (gw + .06, .40), (gw, .27), (-gw, .27), (-gw - .06, .40)])
        elif pr == 'ranura': gr = PG([(-gw - .02, yh - .028), (gw + .02, yh - .028), (gw, yh - .060), (-gw, yh - .060)])
        side_in = PG([(xw * .74, .43), (xw * 1.02, .40), (xw * 1.0, .28), (xw * .84, .28)]) if fr != 'compacto' else PG([(xw * .80, .39), (xw * 1.0, .39), (xw * .98, .31), (xw * .82, .31)])
        rnd = lambda p, r: p.buffer(-r).buffer(2 * r, 6).buffer(-r)
        opens = [rnd(q, .018) for q in (gr, inn) if q is not None] + [rnd(side_in, .02)]
        if s.up: opens = [stra(q, 0, s.up * (.35 if i == 0 and gr is not None else .8)) if not (i == 0 and gr is not None) else q for i, q in enumerate(opens)]
    else:
        yh = max(.50, (ny + .43) / 2 + .035); r = (.092 if fr == 'redondo' else .078) * st.get('faro_r', 1); xh = xw * .76 if fr == 'redondo' else xw * .79
        H = [('circ', Point(xh, yh).buffer(r, 24), xh, yh, r)]
        if fr == 'apilados':  # dos faros, uno arriba del otro
            r = min(.072, (ny - .56) / 4.6); yh = .545 + 2.05 * r; H = [('circ', Point(xh, yh + e * r * 1.12).buffer(r, 24), xh, yh + e * r * 1.12, r) for e in (1, -1)]
        if fr == 'doble': H.append(('circ', Point(xh - 2.35 * r, yh).buffer(r, 24), xh - 2.35 * r, yh, r))
        gx = xh - (2.35 * r if fr == 'doble' else 0) - r - .035; hh = min(.085, ny - .035 - yh); 
        if fr in ('rect', 'escamoteable', 'rect_chico', 'rect_doble'):
            pop = fr == 'escamoteable'; w_, h_ = (.25, .036) if pop else (.17, .105) if fr == 'rect_chico' else (.27, .118); yh = ny - .135 if pop else yh + .012; xh = xw * .72
            H = [('rect', stra(PG(rrect(w_, h_, .008)), xh, yh))]; gx = xh - w_ / 2 - .03; hh = h_ / 2
            if fr == 'rect_doble': xh = xw * .74; H = [('rect', stra(PG(rrect(.145, .098, .010)), xh + e, yh)) for e in (.080, -.080)]; gx = xh - .185; hh = .052
        pr = st.get('parrilla'); top_, bot_ = ny - .040, .535
        if fr == 'apilados': hh = min(.10, 2 * r)
        opens = [PG(rrect(2 * gx, 2 * hh, .02 if fr not in ('rect', 'escamoteable') else .006)).buffer(0)]
        if pr == 'partida': opens = [PG(rrect(gx - .045, 2 * hh, .02)).buffer(0)]; opens = [stra(opens[0], .045 + (gx - .045) / 2, 0)]
        elif pr == 'ovalada': opens = [sscale(Point(0, 0).buffer(1, 32), gx * .80, max(hh, .06) * 1.12)]
        elif pr == 'angosta': opens = [PG(rrect(2 * gx, .050, .012)).buffer(0)]
        elif pr == 'chica': opens = [PG(rrect(gx * 1.05, 2 * hh, .025)).buffer(0)]
        elif pr == 'trapecio': opens = [PG([(-gx * .95, hh), (gx * .95, hh), (gx * .62, -hh * 1.1), (-gx * .62, -hh * 1.1)]).buffer(-.012).buffer(.012, 5)]
        elif pr == 'escudo': opens = [PG([(-.13, top_ - yh), (.13, top_ - yh), (.15, 0), (.06, bot_ - yh), (-.06, bot_ - yh), (-.15, 0)]).buffer(-.012).buffer(.012, 5)]
        elif pr == 'escudo_alas': opens = [PG([(-.12, top_ - yh), (.12, top_ - yh), (.13, 0), (.05, bot_ - yh), (-.05, bot_ - yh), (-.13, 0)]).buffer(-.012).buffer(.012, 5), stra(PG(rrect(max(.08, gx - .17), .055, .015)).buffer(0), .16 + max(.08, gx - .17) / 2, -.01)]
        elif pr == 'baja': opens = [stra(PG(rrect(gx * 1.3, .070, .02)).buffer(0), 0, .355 + s.up - yh)]
        elif pr == 'sin': opens = []
        opens = [stra(q, 0, yh) for q in opens]
    opens = [q for q in opens if not q.is_empty]
    hls = unary_union([q[1] for q in H])
    front = region(0, s1).difference(arch)
    if mod:
        ymid = yh - .02; up = PG([(s_in, 9), (s_in, ymid), (s1 + 1, ymid), (s1 + 1, 9)])
        bump_ = front.difference(up); fend = region(0, sdf).difference(arch).difference(bump_.buffer(GAP)).intersection(box(s_in * .9, -1, 9, 9)); fs = s_in
    else:
        bump_ = front; fend = region(s1, sdf).difference(arch).difference(bump_.buffer(GAP)); fs = s1
    fend = fend.intersection(box(0, -1, sdf - GAP / 2, 9))
    sill_y = (.30 if mod else .315) + s.up
    band('bumper_f', bump_.difference(hls).difference(unary_union(opens)).difference(box(-9, -1, 0, 9)))
    brim('bumper_f', 0, fs - GAP / 2)
    if mod: band('bumper_f', LineString([(0, .235 + s.up), (s1 * .72, .235 + s.up)]).buffer(.003).intersection(box(0, 0, 9, 9)), 'black', 0, depth=-.001)
    band('fender_l', fend.difference(hls)); brim('fender_l', fs + GAP / 2, sdf - GAP / 2)
    # Labio negro bajo la trompa y bajo la cola
    def lip(n, a, z, y0, y1, out, mat='trim'):
        u = np.linspace(a, z, 40); x, zz, nx, nz = s.plan(u); d = np.array([float(s.D(np.array([q]), np.array([y1]))[0]) for q in u]); path = np.c_[x + nx * (d + out), np.full(40, (y0 + y1) / 2), zz + nz * (d + out)]
        sweep(M(n), mat, path, rrect(.05, y1 - y0, .008, 3))
    if mod: lip('bumper_f', 0, s1 + .02, .155 + s.up, .19 + s.up, -.004 + .02 * st.get('splitter', 0), 'carbon' if st.get('splitter') else 'trim')
    # Capot
    zh1 = s.zc + .02; sh1 = Zs(zh1); hb = HB(0, sh1); hood = PG([tuple(q) for q in hb] + [(0, hb[-1, 1])]).buffer(0)
    zhb = lambda x: zh1 - (s.sweep[0] * .9) * (x / xw) ** 2
    xs = np.linspace(xw, 0, 24); hoodcut = PG([(xw + 1, zhb(xw)), *[(x, zhb(x)) for x in xs], (0, 9), (xw + 1, 9)]); 
    sh1 = Zs(zhb(xw * .9) - .03); hb = HB(0, sh1); hood = PG([tuple(q) for q in hb] + [(0, hb[-1, 1])]).buffer(0).intersection(hoodcut)
    hoodp = hood.buffer(-GAP, join_style=2).union(hood.buffer(-GAP, join_style=2).intersection(box(0, -9, .01, 9))); hoodp = PG([(max(0, x) if x > GAP * 1.5 else 0, z) for x, z in polys(hoodp)[0].exterior.coords]).buffer(0)
    patch(M('hood'), 'paint', s.C, hoodp, .045, .018, lambda p: p[0] < .002)
    # Chapa interior del capot
    patch(M('hood'), 'inner', s.C, shrink(hoodp, .03), .09, 0, depth=.018, flip=True)
    if st.get('domo'): pass
    # Torpedo negro entre capot y parabrisas
    ib = lambda i, j: s.base_loop[i:j]
    n0 = np.searchsorted(s.pg, s.ph[1]) + 1; cow = PG([(0, zhb(0) - .003)] + [(x, zhb(x) - .003) for x in np.linspace(0, xw, 24)] + [(xw, s.zc - .5), (0, s.zc - .5)]).buffer(0)
    inside = PG([tuple(q) for q in HB(Zs(zhb(xw * .9)) - .2, Zs(s.zc - .6))] + [(0, s.zc - .6), (0, zhb(0) + .3)]).buffer(0)
    cabin_poly = PG([tuple(q) for q in s.base_loop] + [(0, s.base_loop[-1, 1])]).buffer(0)
    cowl = cow.intersection(inside).difference(cabin_poly)
    patch(M('frame'), 'trim', s.C, cowl, .05, 0, depth=.004)
    # --- Puertas ---
    dr = region(sdf + GAP / 2, sd1 - GAP / 2, sill_y).difference(arch.buffer(.045))
    rnd2 = lambda p, r: PG(p.exterior).buffer(-r).buffer(r, 6).union(p.intersection(box(-9, .5, 99, 9)))
    pdr = rnd2(polys(dr)[0], .05); band('door_l', pdr); brim('door_l', sdf + GAP / 2, sd1 - GAP / 2); doors = [pdr]
    if d4:
        dr2 = region(sd1 + GAP / 2, sd2 - GAP / 2, sill_y).difference(arch.buffer(.04)); dr2 = rnd2(max(polys(dr2), key=lambda q: q.area), .04); band('door2_l', dr2); brim('door2_l', sd1 + GAP / 2, sd2 - GAP / 2); doors.append(dr2)
    alld = unary_union(doors)
    # --- Cola ---
    zr0 = -s.L/2 + (.10 if mod else .04) + st['rc'] * .9; s2 = max(Zs(max(zr0, -s.L/2 + .12)), sar1 + .04); s2 = min(s2, s.S - xw * .85)
    S = s.S; sr = lambda x: S - x  # x desde el centro de la cola
    ty = b['tail'] - (.115 if mod else .15); tl = []; cola = st.get('cola', c['tail'])
    yt = RT(sr(.6 * xw))
    if cola == 'barras': tl = [PG([(sr(xw * a), yt + .002), (sr(xw * a + .075), yt + .004), (sr(xw * a + .085), yt - .115), (sr(xw * a + .010), yt - .120)]) for a in (.56, .68, .80)]
    elif cola == 'tira': tl = [PG([(sr(0), yt - .02), (sr(xw * 1.08), yt + .010), (sr(xw * 1.14), yt - .012), (sr(xw * .86), yt - .072), (sr(xw * .60), yt - .058), (sr(0), yt - .052)])]
    elif cola == 'alta': tl = [PG([(sr(xw * .74), yt + .01), (sr(xw * 1.06), yt + .035), (sr(xw * 1.12), yt - .11), (sr(xw * .96), yt - .165), (sr(xw * .76), yt - .15)])]
    elif cola == 'envolvente': tl = [PG([(sr(xw * .52), yt - .005), (sr(xw * 1.0), yt + .02), (sr(xw * 1.24), yt + .012), (sr(xw * 1.02), yt - .095), (sr(xw * .56), yt - .105)])]
    elif cola == 'banda': tl = [stra(PG(rrect(.30, .115, .010)), sr(xw * .70), ty + .015)]
    elif cola == 'triple': tl = [stra(PG(rrect(.115, .095, .014)), sr(xw * .80 - .135 * k), ty) for k in range(3)]
    elif cola == 'corrida': tl = [box(S - xw * .92, ty - .025, S + 1, ty + .060)]
    elif cola == 'vertical': tl = [stra(PG(rrect(.085, .235, .018)), sr(xw * .90), ty - .010)]
    elif cola == 'finita': tl = [stra(PG(rrect(.34, .060, .010)), sr(xw * .66), ty + .040)]
    elif cola == 'ojo': tl = [Point(sr(xw * .74), ty - .01).buffer(.085, 24)]
    elif cola == 'cohete': tl = [Point(sr(xw * .84), ty).buffer(.062, 20)]
    elif cola == 'cuatro': tl = [stra(PG(rrect(.125, .085, .012)), sr(xw * .82 - .150 * k), ty) for k in range(2)] + [stra(PG(rrect(.125, .085, .012)), sr(xw * .82 - .300), ty)]
    elif cola == 'round': tl = [Point(sr(xw * .78 - k * .145), ty).buffer(.060, 20) for k in range(2)]
    else: tl = [stra(PG(rrect(.15, .19, .018)), sr(xw * .80), ty - .02)]
    if mod: tl = [q.buffer(-.006).buffer(.012, 5).buffer(-.006) for q in tl]
    tl = [q.intersection(box(0, 0, S, 9)) for q in tl]; tls = unary_union(tl)
    yb = ((.50 if mod else .545) if not pick else .56) + s.up * .7
    xl = xw * (.50 if cola in ('barras', 'envolvente') else .70 if cola in ('alta', 'tira') else .42 if cola == 'triple' else .60 if cola in ('vertical', 'cohete') else .52) if not pick else xw * .74
    if hatch and not mod: xl = xw * .66
    tailbox = region(s2, S).difference(arch); low = tailbox.intersection(box(0, -1, 99, yb))
    lid = tailbox.intersection(PG([(sr(xl), 9), (sr(xl), yb + .10), (sr(xl - .06), yb + GAP), (S + 1, yb + GAP), (S + 1, 9)]))
    quarter = region(sd2, S).difference(arch).difference(low.buffer(GAP)).difference(lid.buffer(GAP)).difference(alld.buffer(GAP)).intersection(unary_union([box(sd2 + GAP / 2, sill_y, 99, 9), box((sar0 + sar1) / 2, -1, 99, 9)]))
    band('bumper_r', low.difference(tls)); tapa = 'bumper_r' if c.get('mid') else 'trunk'  # con motor atrás se abre sólo la tapa de arriba: patente y luces quedan en el auto
    band(tapa, lid.difference(tls)); band('quarter_l', quarter.difference(tls))
    if mod: band('bumper_r', region(sr(xw * .72), S, None, .345).buffer(-.0) , 'trim', 0, depth=-.0015)
    brim('quarter_l', sd2 + GAP / 2, sr(xl) - GAP / 2); brim(tapa, sr(xl) + GAP / 2, S)
    # Zócalo
    sill = region(saf1, sar0, None, sill_y - GAP).difference(arch); band('sill', sill, 'paint'); 
    if mod: band('sill', region(saf1 + .02, sar0 - .02, None, .225).difference(arch), 'trim', 0, depth=-.003)
    # Baúl y chapa de atrás
    zt0 = s.base_loop[-1, 1] - .012; rear_in = PG([(0, 9)] + [tuple(q) for q in HB(Zs(zcab + .4), S)] + [(0, 9)]).buffer(0)
    if pick:
        z0, z1 = s.Z(b['deck']) - .05, -s.L/2 + .10
    else:
        deck = rear_in.difference(cabin_poly).intersection(box(0, -9, 9, s.base_loop[int(len(s.base_loop) * .6), 1]))
        zsw = lambda x: zt0 + s.sweep[1] * (x / xw) ** 2 * .6
        lidc = deck.intersection(PG([(0, zsw(0)), *[(x, zsw(x)) for x in np.linspace(0, xl, 10)], (xl, -9), (0, -9)]))
        lp = polys(lidc.buffer(-GAP / 2)) or []
        for q in lp: q = PG([(0 if x < GAP * 1.5 else x, z) for x, z in q.exterior.coords]).buffer(0); patch(M('trunk'), 'paint', s.C, q, .05, .014, lambda p: p[0] < .002); c.get('mid') and patch(M('trunk'), 'inner', s.C, shrink(q, .004), .09, 0, depth=.013, flip=True)  # cara de abajo, se ve al abrirla
        patch(M('quarter_l'), 'paint', s.C, deck.difference(lidc.buffer(GAP / 2)), .05, .012, lambda p: True)
    # --- Contrachapa oscura detrás de las juntas ---
    allp = region(0, S).difference(arch).difference(hls.buffer(-.004)).difference(unary_union(opens)).difference(tls.buffer(-.004))
    holes = unary_union([q.buffer(-.075) for q in doors]); shell = allp.difference(holes)
    patch(M('frame'), 'jamb', s.B, shell, .07, 0, depth=.024); 
    patch(M('frame'), 'jamb', s.K, strip(0, S, 0, E_), .06, 0, depth=.02)
    ring = hood.difference(shrink(hood, .05)); patch(M('frame'), 'jamb', s.C, ring, .06, 0, depth=.03)
    if not pick and lidc.area > .02: patch(M('frame'), 'jamb', s.C, lidc.difference(shrink(lidc, .05)), .06, 0, depth=.026)
    # Reverso de la chapa, para que no se vea transparente desde adentro
    patch(M('frame'), 'inner', s.B, shell, .09, 0, depth=.030, flip=True)
    # --- Pasarruedas ---
    for zc_, sR, sRa in ejes:
        ang = np.linspace(-.12, np.pi + .12, 26); xo = [float(s.B(np.array([[Zs(zc_ + np.cos(a) * sRa), sR + np.sin(a) * sRa]]))[0, 0]) - .012 for a in ang]
        V, N, F = [], [], []
        for i, a in enumerate(ang):
            rr = sRa + .004
            for x in (xo[i], xo[i] - .10, s.W - .46): V.append((x, sR + np.sin(a) * (rr + (.02 if x < xo[i] - .01 else 0)), zc_ + np.cos(a) * (rr + (.02 if x < xo[i] - .01 else 0)))); N.append((0, -np.sin(a), -np.cos(a)))
        for i in range(len(ang) - 1):
            for j in range(2): q = i * 3 + j; F += [(q, q + 1, q + 4), (q, q + 4, q + 3)]
        V, N, F = np.array(V), np.array(N), np.array(F); g = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); w = (g * N[F[:, 0]]).sum(1) < 0; F[w] = F[w][:, ::-1]; M('frame').add('liner', V, N, F); M('frame').add('liner', V, -N, F[:, ::-1])
        # tapa interior del pasarruedas
        k = len(ang); xi = s.W - .46; V = np.array([(xi, sR + np.sin(a) * (sRa + .024), zc_ + np.cos(a) * (sRa + .024)) for a in ang] + [(xi, .28, zc_)]); F = np.array([(i, i + 1, k) for i in range(k - 1)])
        M('frame').add('liner', V, np.tile([1., 0, 0], (k + 1, 1)), F); M('frame').add('liner', V, np.tile([-1., 0, 0], (k + 1, 1)), F[:, ::-1])
    # --- Cabina ---
    ph, tb = s.ph, s.tb; full = PG([(a, 0) for a in s.pg] + [(a, tb) for a in s.pg[::-1]])
    a1 = ph[0] + (ph[1] - ph[0]) * .45; ws = PG([(-1, .012), (a1, .012), (a1 + .01, tb * .90), (-1, tb * .90)]).buffer(-.02).buffer(.02, 5).intersection(box(0, 0, 9, 9))
    zatt = lambda a, t: float(s.Q(np.array([[a, t]]))[0, 2])
    def a_at(z, t):
        aa = np.linspace(ph[1] - .1, ph[2] + .3, 200); zz = s.Q(np.c_[aa, np.full(200, t)])[:, 2]; return float(np.interp(-z, -zz, aa))
    pil = .075; cp = st.get('cp', .10 if hatch else .16); f0, f1 = ph[1] + .01, ph[2] - cp; tt = np.linspace(.018, tb * .885, 9); wins = []
    zb1 = zd1 + .012; 
    def win(zf_, zr_, fa=None, ra=None):
        L_ = [((fa if fa is not None else a_at(zf_, t)), t) for t in tt]; R_ = [((ra if ra is not None else a_at(zr_, t)), t) for t in tt]
        L_ = [(max(p[0], f0), p[1]) for p in L_]; R_ = [(min(p[0], f1), p[1]) for p in R_]; g = PG(L_ + R_[::-1]).buffer(0); g = g.buffer(-.022).buffer(.022, 5); return max(polys(g), key=lambda q: q.area) if polys(g) else None
    w1 = win(None, zb1 + .03, fa=f0); wins.append(('door_l', w1))
    if d4:
        w2 = win(zb1 - .045, zd2 + .03 if zd2 + .1 < zatt(f1, .05) else -99)
        if w2 is not None: wins.append(('door2_l', w2))
        w3 = win(zd2 - .05, -99)
        if w3 is not None and w3.area > .025 : wins.append(('quarter_l', w3))
    elif not pick and not van:
        w3 = win(zb1 - .05, -99)
        if w3 is not None and w3.area > .012: wins.append(('quarter_l', w3))
    a4 = ph[3] - (ph[3] - ph[2]) * .35; rw = PG([(a4, .02), (9, .02), (9, tb * .88), (a4 + .01, tb * .88)]).buffer(-.02).buffer(.02, 5).intersection(box(0, 0, s.PH, 9))
    allw = unary_union([ws, rw] + [w for _, w in wins]); cskip = lambda p: p[1] > tb - .002 or p[1] < .002 or p[0] < .002 or p[0] > s.PH - .002
    patch(M('roof'), 'paint', s.Q, full.difference(allw), .05, .02, cskip, side='trim')
    re_ = s.roof_edge(s.pg); rc = PG([(max(0, x), z) for x, _, z in re_]).buffer(0); patch(M('roof'), 'paint', s.RC, rc, .07)
    patch(M('roof'), 'headliner', s.Q, full.difference(allw.buffer(.004)), .08, 0, depth=.022, flip=True); patch(M('roof'), 'headliner', s.RC, rc.buffer(.02).intersection(box(0, -9, 9, 9)), .1, 0, depth=.024, flip=True)
    def glass(n, w, bw):
        inn = w.buffer(-bw); inn = inn if w.bounds[0] > .01 and w.bounds[2] < s.PH - .01 else w.intersection(w.buffer(-bw).union(box(-1, w.bounds[1] + bw, .1, w.bounds[3] - bw)).union(box(s.PH - .1, w.bounds[1] + bw, 9, w.bounds[3] - bw)))
        inn = inn.intersection(w); patch(M(n), 'glass', s.Q, inn, .06, 0, depth=.006); patch(M(n), 'trimgloss', s.Q, w.difference(inn), .05, 0, depth=.004)
        if not mod and n != 'glass_f' or not mod: # moldura cromada
            pass
    glass('glass_f', ws, .030); glass('glass_r', rw, .026)
    for n, w in wins: glass(n, w, .012)
    if not mod:
        for w in [ws, rw] + [w for _, w in wins]:
            r = resample(w.buffer(.004).exterior.coords, .04); k = (r[:, 0] > .003) & (r[:, 0] < s.PH - .003)
            m = 'chrome'; r = np.vstack([r, r[:1]]); 
            keep = LineString(r).intersection(box(.002, -1, s.PH - .002, 9))
            for ln in ([keep] if keep.geom_type == 'LineString' else keep.geoms):
                pp = np.array(ln.coords); 
                if len(pp) < 3: continue
                v = s.Q(pp) + normals(s.Q, pp) * .001; sweep(M('roof'), m, v, circ(.0055, 6), up=(.13, .2, .97) if abs(v[0, 2] - v[-1, 2]) < 9 else (0, 1, 0))
    # Junquillo de goma en la cintura de las puertas
    # --- Ópticas ---
    head, tail_ = M('head_l'), M('tail_l')
    def loc(u, t): p = np.array([[u, t]]); return s.B(p)[0], normals(s.B, p)[0]
    def place(m, mat, prof, pos, n, seg=32): k = Mesh(); lathe(k, mat, prof, seg); m.join(k.moved(aim(n), pos))
    if mod:
        g = hl; patch(head, 'lens', s.B, g.buffer(-.002), .035, 0, depth=.001); patch(head, 'trimgloss', s.B, g.difference(g.buffer(-.007)), .04, 0, depth=.0025)
        patch(head, 'reflector', s.B, g.buffer(-.004), .035, 0, depth=.055); rg = np.array(g.buffer(-.003).exterior.coords); a = s.B(rg); n = normals(s.B, rg); bk = a - n * .055
        k = len(a) - 1; i = np.arange(k); V = np.vstack([a - n * .002, bk]); F = np.vstack([np.c_[i, i + 1, i + 1 + k + 1], np.c_[i, i + 1 + k + 1, i + k + 1]]); cen = V.mean(0); nn = cen - V; nn /= np.linalg.norm(nn, axis=1, keepdims=True); head.add('trimgloss', V, nn, F); head.add('trimgloss', V, nn, F[:, ::-1])
        x0, y0, x1_, y1_ = g.bounds; fw = np.array([.10, 0, 1.0])
        for t in ((.34, .62) if fr != 'compacto' else (.36, .66)):
            u = x0 + (x1_ - x0) * t; ln = g.intersection(LineString([(u, 0), (u, 2)])); yy = (ln.bounds[1] + ln.bounds[3]) / 2; rr = min(.034, (ln.bounds[3] - ln.bounds[1]) * .36); p, n = loc(u, yy); 
            p = p - n * .050; place(head, 'chrome', [(rr * 1.30, .0), (rr * 1.32, .022), (rr * 1.12, .026), (rr * 1.02, .010)], p, fw); place(head, 'headlight', [(rr, .008), (rr * .9, .018), (rr * .6, .027), (rr * .25, .031), (1e-4, .032)], p, fw)
        e = np.array(polys(g.buffer(-.011))[0].exterior.coords); cen = g.centroid; lowe = polys(g.buffer(-.009).difference(g.buffer(-.017)))
        for q in lowe: patch(head, 'drl', s.B, q.intersection(PG([(x0 - .1, -1), (x1_ + .1, -1), (x1_ + .1, cen.y + .02), (x0 - .1, cen.y - .02)])), .03, .004, depth=.012)
    else:
        if H[0][0] == 'rect':
            for g in [q[1] for q in H]: patch(head, 'lensrib', s.B, g.buffer(-.002), .035, 0, depth=.002); patch(head, 'trim', s.B, g.difference(g.buffer(-.007)), .04, .012, depth=-.002); patch(head, 'reflector', s.B, g, .035, 0, depth=.045)
            for g, k in [(q[1], e) for q in H for e in ((-.055, .055) if len(H) == 1 and fr != 'rect_chico' else (0,))]: p, n = loc(g.centroid.x + k, g.centroid.y); place(head, 'headlight', [(1e-4, -.020), (.015, -.022), (.017, -.040), (1e-4, -.043)], p, n, 16)
            if fr == 'escamoteable':  # tapas de los faros que suben
                zl = s.L/2 - .16; lid_ = stra(PG(rrect(.27, .20, .02)), xw * .66, zl - .04); lid_ = lid_.intersection(hoodp.buffer(-.02)); patch(M('hood'), 'jamb', s.C, lid_.difference(lid_.buffer(-.0045)), .03, 0, depth=-.0012)
        for q in H if H[0][0] == 'circ' else []:
            _, g, xh_, yh_, r = q; p, n = loc(xh_, yh_); n = np.array([n[0] * .4, 0, 1.0]); n /= np.linalg.norm(n); p = p + n * .004
            place(head, 'chrome', [(r + .012, -.03), (r + .016, .0), (r + .012, .016), (r + .002, .020), (r - .004, .012), (r - .005, -.004)], p, n, 44)
            place(head, 'reflector', [(r - .004, .004), (r * .92, -.022), (r * .7, -.045), (r * .35, -.060), (1e-4, -.064)][::-1], p, n, 40); place(head, 'headlight', [(1e-4, -.022), (.017, -.026), (.019, -.052), (1e-4, -.06)], p, n, 16)
            place(head, 'lensrib', [(r - .003, .006), (r * .85, .017), (r * .6, .025), (r * .3, .030), (1e-4, .031)], p, n, 40)
        # luz de giro
        gi = stra(PG(rrect(.13, .040, .010)), xw * .74, .385 if b['nose'] > .7 else .36); patch(head, 'amber', s.B, gi, .03, .006, depth=-.010)
    # Parrillas
    grm = M('grille')
    for g in opens:
        cx_ = g.bounds[0] > .02; g2 = g if cx_ else g.intersection(box(0, 0, 9, 9)); sk = (lambda p: p[0] < .002) if not cx_ else None
        patch(grm, 'liner', s.B, g2.buffer(.01).intersection(box(0, 0, 9, 9)), .06, 0, depth=.075); x0, y0, x1_, y1_ = g2.bounds
        rj = st.get('rejas')
        if rj in ('v', 'h', 'd', 'c'):
            mt = st.get('reja_col', 'trimgloss' if mod else 'chrome'); an, al = x1_ - x0, y1_ - y0
            if rj in ('v', 'c'):
                n = max(3, int(an / (.034 if rj == 'v' else .045)))
                for i in range(n): x = x0 + an * (i + .5) / n; patch(grm, mt, s.B, box(x - .004, y0, x + .004, y1_).intersection(g2.buffer(-.002)), .06, .018, depth=.012)
            if rj in ('h', 'c'):
                n = max(2, int(al / (.030 if rj == 'h' else .038)))
                for i in range(n): y = y0 + al * (i + .5) / n; patch(grm, mt, s.B, box(x0, y - .005, x1_, y + .005).intersection(g2.buffer(-.002)), .06, .018, sk, depth=.010)
            if rj == 'd':  # dientes gruesos
                n = max(3, int(an / .075))
                for i in range(n): x = x0 + an * (i + .5) / n; patch(grm, mt, s.B, PG([(x - .016, y0), (x + .016, y0), (x + .011, y1_), (x - .011, y1_)]).intersection(g2.buffer(-.002)), .04, .026, depth=-.006)
            fr_ = g2.difference(g2.buffer(-.010)) if cx_ else g2.difference(g.buffer(-.010)); patch(grm, st.get('reja_marco', mt), s.B, fr_, .05, .014, sk, depth=-.005)
        elif mod:
            pit = .026; hexs = []; r = pit * .5
            for j in range(int((y1_ - y0) / (pit * .87)) + 3):
                for i in range(int((x1_ - x0) / pit) + 3): hexs.append(Point(x0 + (i + (j % 2) * .5) * pit, y0 + j * pit * .87).buffer(r * .97, 2 if False else 16))
            hx = unary_union([PG([(x0 + (i + (j % 2) * .5) * pit + r * .99 * np.cos(np.pi / 6 + k * np.pi / 3), y0 + j * pit * .87 + r * .99 * np.sin(np.pi / 6 + k * np.pi / 3)) for k in range(6)]) for j in range(int((y1_ - y0) / (pit * .87)) + 3) for i in range(int((x1_ - x0) / pit) + 3)])
            patch(grm, 'trimgloss', s.B, g2.difference(hx.intersection(g2.buffer(-.006))), .05, .010, sk, depth=.028)
            fr_ = g2.difference(g2.buffer(-.010)) if cx_ else g2.difference(g.buffer(-.010)); patch(grm, 'trimgloss', s.B, fr_, .05, .022, sk, depth=.006)
        else:
            n = max(4, int((y1_ - y0) / .024))
            for i in range(n):
                y = y0 + (y1_ - y0) * (i + .5) / n; patch(grm, 'chrome' if st['crease'] > .7 else 'alu', s.B, box(0, y - .0035, x1_ - .004, y + .0035).intersection(g2), .06, .018, sk, depth=.010)
            for i in range(1, 5): x = x1_ * i / 5; patch(grm, 'trim', s.B, box(x - .003, y0, x + .003, y1_), .06, .02, depth=.018)
            patch(grm, 'chrome', s.B, g2.difference(g.buffer(-.009)), .05, .012, sk, depth=-.006)
    # Luces de atrás
    for g in tl:
        ctr = g.bounds[2] > S - .002; sk = (lambda p: p[0] > S - .002) if ctr else None
        if cola in ('ojo', 'cohete'):
            p, n = loc(g.centroid.x, g.centroid.y); r = .080 if cola == 'ojo' else .058; j = .012 if cola == 'ojo' else .095
            place(tail_, 'chrome', [(r + .010, -.03), (r + .012, .010), (r + .004, .018), (r - .002, .006)], p, n, 44); place(tail_, 'tail', [(r, .004), (r * .92, .010 + j * .30), (r * .62, .010 + j * .72), (r * .25, .010 + j), (1e-4, .012 + j)], p, n, 36)
            if cola == 'ojo': place(tail_, 'chrome', [(r * .46, .016), (r * .46, .026), (r * .36, .026), (r * .36, .020)], p, n, 32); place(tail_, 'reverse', [(r * .36, .022), (1e-4, .026)], p, n, 24)
            continue
        if cola == 'round':
            p, n = loc(g.centroid.x, g.centroid.y); place(tail_, 'chrome', [(.068, -.02), (.069, .008), (.060, .014), (.056, .006)], p, n, 40); place(tail_, 'tail', [(.057, .004), (.05, .014), (.03, .021), (1e-4, .023)], p, n, 36); place(tail_, 'reverse', [(.020, .0205), (.018, .025), (1e-4, .027)], p, n, 24)
            continue
        inner = g.buffer(-.008) if not ctr else g.intersection(g.buffer(-.008).union(box(S - .2, yt - .046, S, yt - .028) if cola == 'tira' else box(S - .2, g.bounds[1] + .008, S, g.bounds[3] - .008)))
        patch(tail_, 'tail', s.B, inner, .03, .006, sk, depth=.012); patch(tail_, 'tailglass', s.B, g.buffer(-.001) if not ctr else g, .035, .010, sk, depth=-.003 if mod else -.012); patch(tail_, 'trimgloss', s.B, g, .04, 0, depth=.022)
    if ctr if tl else False: pass
    # Tercera luz, patente, manijas, espejos, escapes, limpiaparabrisas
    pp, n = loc(S - .001, .62 if not mod else .60) if cola not in ('tira',) else loc(S - .001, .50); 
    if cola == 'corrida': pp, n = loc(S - .001, .600)
    if mod and cola != 'tira': pp, n = loc(S - .001, .575)
    if pick: pp, n = loc(S - .001, .66)
    plate = Mesh(); rbox(plate, 'plate', (0, 0, 0), (.40, .13, .012), .004, 2); P['plate_r'] = plate.moved(np.eye(3), pp + np.array([0, 0, -.022]))
    q = Mesh(); rbox(q, 'plate', (0, 0, 0), (.40, .13, .012), .004, 2); pf, _ = loc(.001, .335 if mod else .36); P['plate_f'] = q.moved(np.eye(3), pf + np.array([0, 0, .012 if mod else .03]))
    for (n_, z0) in [('door_l', zd1)] + ([('door2_l', zd2)] if d4 else []):
        u = Zs(z0 + .13); yy = RT(u) - (.075 if mod else .05); p, n = loc(u, yy); tz = np.array([0, 0, 1.0]); R_ = np.c_[n, np.cross(tz, n), tz]
        rbox(M(n_), 'paint' if mod else 'chrome', p + n * .026, (.014, .024, .185), .0068, 4, R_); 
        for k in (-.072, .072): rbox(M(n_), 'paint' if mod else 'chrome', p + n * .012 + tz * k, (.028, .018, .022), .006, 3, R_)
    um = Zs(zdf - .10); xb, _, zb = s.K(np.array([[um, E_]]))[0]; yb_ = float(s.Y(xb, zb)); mir = M('mirror_l'); c0 = np.array([s.W + .085, yb_ + .090, zdf - .06])
    q = Mesh(); a = np.linspace(0, np.pi, 15); lathe(q, 'paint' if mod else 'chrome', [(1e-4, 1.0)] + [(np.sin(t) ** .7, np.cos(t)) for t in a[1:8]] + [(.98, -.12)], 36); mir.join(q.moved(np.diag([.105, .068, .100]) @ aim([0, 0, 1]) @ np.eye(3), c0))
    lathe(q := Mesh(), 'mirror', [(1e-4, 0), (.93, 0)], 36); mir.join(q.moved(np.diag([.105, .068, 1]) @ aim([0, 0, -1]), c0 + [0, 0, -.006])); lathe(q := Mesh(), 'trim', [(.93, -.005), (1.0, -.012), (.99, .1)], 36); mir.join(q.moved(np.diag([.105, .068, .100]) @ aim([0, 0, 1]), c0))
    base = np.array([xb + .005, yb_ + .015, zdf - .11]); sweep(mir, 'trim' if mod else 'chrome', np.linspace(base, c0 + [-.075, -.022, .02], 6), rrect(.05, .020, .009, 3), up=(0, 1, 0))
    for x0, dx in ((.06, .56), (-.50, .54)):
        x = np.linspace(x0, x0 + dx, 12); 
        def onws(x, t): 
            a = np.interp(np.abs(x), s.cb(np.linspace(0, ph[0] + .1, 60))[:, 0], np.linspace(0, ph[0] + .1, 60)); p = s.Q(np.c_[a, np.full(len(a), t)]); p[:, 0] *= np.sign(x + 1e-9); return p
        v = onws(x * .96, .030) + [0, .010, .012]; sweep(M('frame'), 'trim', v, rrect(.012, .012, .003, 2))
    nex = 2 if (mod and fr != 'compacto') or st.get('flare', 0) > 1 else 1
    for sx in () if st.get('escape') else ((-1, 1) if nex == 2 else (-1,)):
        q = Mesh(); r = .040 if mod else .026; lathe(q, 'chrome', [(r - .004, -.10), (r - .004, .10), (r, .104), (r + .003, .10), (r + .003, -.12)], 32); lathe(q, 'liner', [(1e-4, .02), (r - .004, .02)], 24); z = -s.L/2 + (.03 if mod else .05); M('frame').join(q.moved(aim([0, 0, -1]), (sx * xw * .56, (.285 if mod else .235) + s.up, z)))
    # Paragolpes cromados
    tramos = [(saf1 + .03, sdf - .01, 'fender_l'), (sdf + .012, sd1 - .012, 'door_l')] + ([(sd1 + .012, min(sd2 - .012, sar0 - .05), 'door2_l')] if d4 else []) + ([(sd2 + .012, sar0 - .04, 'quarter_l')] if sar0 - .04 > sd2 + .06 else []); tramos = [q for q in tramos if q[1] - q[0] > .05]
    if not mod:
        par = st.get('par', 'cromo'); mpar = {'color': 'paint', 'negro': 'trim', 'fino_negro': 'trim'}.get(par, 'chrome')
        for n_, a, z, y, o in () if par == 'sin' else (('bumper_f', 0, s1 + .10, .455, .062), ('bumper_r', s2 - .10, S, .47, .055)):
            u = np.linspace(a, z, 46); x, zz, nx, nz = s.plan(u); d = np.array([float(s.D(np.array([q]), np.array([y]))[0]) for q in u]); edge = np.minimum((z - u) if a == 0 else (u - a), .10) / .10; oo = d + o * (.25 + .75 * np.sin(edge * np.pi / 2))
            h_ = (.062 if s.L > 4.3 else .052) * {'fino': .52, 'fino_negro': .55, 'doble': .50, 'grueso': 1.45, 'color': 1.25, 'negro': 1.25}.get(par, 1); prof = np.array([(-.018, -h_), (.004, -h_), (.020, -h_ * .72), (.026, -.012), (.026, .012), (.020, h_ * .72), (.004, h_), (-.018, h_)]) * [-1, 1] if False else np.array([(-.018, -h_), (.004, -h_), (.017, -h_ * .8), (.025, -h_ * .4), (.027, 0), (.025, h_ * .4), (.017, h_ * .8), (.004, h_), (-.018, h_)])
            path = np.c_[x + nx * oo, np.full(46, y), zz + nz * oo]; q = Mesh(); 
            t = np.gradient(path, axis=0); sd = np.cross([0, 1, 0], t); prof = prof * [np.sign((sd * np.c_[nx, 0 * nx, nz]).sum()), 1]; sweep(q, mpar, path, prof); M(n_).join(q)
            if par == 'doble': M(n_).join(q.moved(np.eye(3), (0, -.115, 0)))
            if par == 'cromo': sweep(M(n_), 'trim', path + np.c_[nx, 0 * nx, nz] * .026, rrect(.010, .016, .004, 2))
        # moldura lateral
        ym = st.get('mold', .44)
        for y_ in (ym if isinstance(ym, list) else [ym] if ym else []):
            for a, z, n_ in tramos: u = np.linspace(a, z, max(6, int((z - a) / .05))); pt = np.c_[u, np.full(len(u), y_)]; sweep(M(n_), 'chrome', s.B(pt) + normals(s.B, pt) * .003, rrect(.010, .016, .004, 3))
    ala = 'bumper_r' if c.get('mid') else 'trunk'  # el alerón es más ancho que la tapa del motor: queda fijo al auto
    if st.get('aleron'):
        big = st['aleron'] == 2; z = -s.L/2 + .13; yy = b['tail'] + (.075 if id == 'carancho' else .215 if big and mod else .15 if big else .06); x = np.linspace(-xw * .80, xw * .80, 30); prof = [(-.075, 0), (-.05, .010), (0, .014), (.06, .009), (.085, .0), (.06, -.004), (0, -.004), (-.05, -.006)]
        sweep(M(ala), 'carbon' if id in ('puma', 'aguara') else 'paint' if big else 'trimgloss', np.c_[x, yy - .030 * (np.abs(x) / xw) ** 3, np.full(30, z)], prof); 
        for sx in (-1, 1): rbox(M(ala), 'trimgloss', (sx * xw * .55, (yy + b['tail']) / 2 - .008, z), (.02, yy - b['tail'] + .03, .09), .006, 2) if not big else rbox(M(ala), 'paint', (sx * xw * .66, (yy + b['tail']) / 2 - .012, z), (.028, yy - b['tail'] + .02, .12), .008, 2)
    if st.get('techo'):  # visera sobre la luneta
        zt = float(s.roof_loop[-1, 1]); x = np.linspace(-s.wr * .82, s.wr * .82, 24); prof = [(-.085, -.010), (-.05, .004), (.03, .012), (.09, .004), (.06, -.012), (-.04, -.018)]
        sweep(M('roof' if c.get('mid') else 'trunk'), 'paint' if mod else 'trim', np.c_[x, s.Yr(np.abs(x), np.full(24, zt + .07)) + .014, np.full(24, zt - .02) + .05 * (np.abs(x) / s.wr) ** 2], prof)
    if st.get('toma'):  # toma de aire delante de la rueda trasera
        k = st['toma']; a, z = sar0 - .045 - .20 * k, sar0 - .045; g = PG([(a, .60), (z, .70), (z - .02, .44 + .1 * (1 - k)), (a + .04, .50)]).buffer(-.012).buffer(.012, 5)
        patch(M('frame'), 'liner', s.B, g, .03, 0, depth=-.007); patch(M('frame'), 'trimgloss', s.B, g.difference(g.buffer(-.008)), .03, .006, depth=-.011)
        for i in range(1, 4): xx = a + (z - a) * i / 4; patch(M('frame'), 'trimgloss', s.B, box(xx - .003, 0, xx + .003, 2).intersection(g), .03, .004, depth=-.010)
    if st.get('lama'):  # persianas sobre el motor
        za, zb_ = s.Z(b['deck']) - .12, -s.L/2 + .26
        for i in range(7):
            zz = za + (zb_ - za) * i / 6; patch(M('trunk'), 'trim', s.C, box(0, zz - .030, xw * .46, zz + .012), .05, .010, lambda p: p[0] < .002, depth=-.011)
    if st.get('vestido'):  # guardabarros de plástico negro
        ar = unary_union([Point(Zs(zc), r).buffer(ra + .050, 48).difference(Point(Zs(zc), r).buffer(ra + .002, 48)) for zc, r, ra in ejes]).intersection(box(0, .24 + s.up, 99, 9)); patch(M('frame'), 'trim', s.B, ar, .04, .010, depth=-.009)
        patch(M('sill'), 'trim', s.B, region(saf1, sar0, None, sill_y - GAP).difference(arch), .06, .010, depth=-.009)
    for n_, m_ in (('grille', 'liner'), ('frame', 'liner'), ('head_l', 'reflector'), ('head_l', 'trimgloss')):  # nada asoma por encima del capot
        for V in (M(n_).d.get(m_) or [[]])[0]:
            k = V[:, 2] > s.zc; V[k, 1] = np.minimum(V[k, 1], s.Y(V[k, 0], V[k, 2]) - .014)
    if pick: cama(s, M, HB, S)
    for n in ('bumper_f', 'bumper_r', 'trunk', 'hood', 'roof', 'glass_f', 'glass_r', 'grille', 'sill'):
        if n in P: half(n)
    detalles.aplicar(s, M, locals())
    if st.get('era') == 80 or st.get('negro'):  # molduras y paragolpes de plástico
        for n in P: P[n].recolor('chrome', 'trim')
    f = P['frame']; ff = Mesh(); 
    for m, bb in list(f.d.items()): 
        k = Mesh(); k.d[m] = bb; ff.join(k if m == 'chrome' else k if False else k)
    fm = f.mirror(); P['frame'] = ff.join(solo(fm, ('jamb', 'inner', 'liner', 'trim', 'trimgloss') if st.get('toma') else ('jamb', 'inner', 'liner', 'trim')))
    for n in [k for k in P if k.endswith('_l')]: P[n[:-2] + '_r'] = P[n].mirror()
    pass
    interior(s, P); bajos(s, P)
    if s.up:  # más despeje: sube el piso, y lo de arriba queda en su lugar
        P['under'] = P['under'].moved(np.eye(3), (0, s.up, 0)); P['muffler'] = P['muffler'].moved(np.eye(3), (0, s.up, 0))
        for b_ in P['interior'].d.values():
            for V in b_[0]: V[:, 1] += s.up * np.clip(1.35 - (V[:, 1] - .2) / (b['belt'] - .2), 0, 1)
    return s, P

def solo(m, mats): o = Mesh(); o.d = {k: v for k, v in m.d.items() if k in mats}; return o

def cama(s, M, HB, S):
    b = s.b; z0, z1 = s.Z(b['deck']) - .04, -s.L/2 + .085; xi = s.W - .175; y1 = b['belt'] - .01; y0 = .60; m = M('frame')
    for c, sz in (((0, y0, (z0 + z1) / 2), (2 * xi, .03, z0 - z1)), ((0, (y0 + y1) / 2, z0), (2 * xi + .06, y1 - y0 + .02, .035)), ((xi, (y0 + y1) / 2, (z0 + z1) / 2), (.03, y1 - y0, z0 - z1))): rbox(m, 'paintin', c, sz, .008, 2)
    rbox(M('trunk'), 'paintin', (0, (y0 + y1) / 2 - .01, z1 + .01), (2 * xi, y1 - y0, .03), .008, 2)
    for i in range(-5, 6): rbox(m, 'paintin', (i * xi / 5.6, y0 + .018, (z0 + z1) / 2), (.05, .016, z0 - z1 - .04), .006, 2)
    rbox(m, 'paintin', (-xi, (y0 + y1) / 2, (z0 + z1) / 2), (.03, y1 - y0, z0 - z1), .008, 2)

def interior(s, P):
    m = P['interior'] = Mesh(); b = s.b; W = s.W; zs = s.Z(b['roof_a'] * .62 + b['roof_b'] * .38) if b['roof_b'] < .8 else s.Z(b['roof_a']) - .50; zfw = s.zc - .02; zback = s.Z(b['roof_b']) - .25; mod = s.mod; bz = b['belt']
    zback = max(zback, -s.L/2 + .22)
    if s.st.get('pickup'): zs = s.Z(b['deck']) + .42; zback = s.Z(b['deck']) + .06
    rbox(m, 'carpet', (0, .235, (zfw + zback) / 2), (2 * W - .28, .03, zfw - zback), .01, 2); rbox(m, 'carpet', (0, .30, (zfw + zback) / 2 - .1), (.24, .13, zfw - zback - .3), .05, 3)
    rbox(m, 'carpet', (0, .52, zback), (2 * W - .30, .55, .03), .01, 2)
    low = min(b['height'] - 1.17, .12)
    def seat(x, z, w=.50, head=True, k=1.0):
        h = b['height'] - .60 - .11; h = min(.60, h)
        rbox(m, 'seat', (x, .36 + low * .4, z + .02), (w, .15, .50), .06, 5, rot('x', -6))
        for sx in (-1, 1): rbox(m, 'seatside', (x + sx * w * .43, .40 + low * .4, z + .02), (.09, .16, .48), .042, 5, rot('x', -6))
        a = -16; c = np.array([x, .44 + low * .4 + h * .46, z - .25 - h * .13]); R_ = rot('x', a); rbox(m, 'seat', c, (w * .92, h, .13), .055, 5, R_)
        for sx in (-1, 1): rbox(m, 'seatside', c + R_ @ np.array([sx * w * .43, -.04, .035]), (.09, h * .82, .15), .042, 5, R_)
        if head: rbox(m, 'seat', c + R_ @ np.array([0, h * .5 + .08, .0]), (.25, .13, .09), .042, 5, R_)
    for sx in (-1, 1): seat(sx * W * .43, zs)
    if zs - zback > .75: rbox(m, 'seat', (0, .40, zback + .34), (2 * W - .40, .16, .46), .06, 5); rbox(m, 'seat', (0, .66, zback + .10), (2 * W - .44, .50, .13), .055, 5, rot('x', -18))
    # Tablero
    zd = zfw - .20; rbox(m, 'dash', (0, bz - .065, zd + .02), (2 * W - .26, .15, .42), .06, 6); rbox(m, 'dash', (0, bz - .20, zd - .06), (2 * W - .32, .20, .20), .05, 5)
    rbox(m, 'dash', (W * .43, bz - .005, zd - .13), (.36, .10, .16), .045, 5); rbox(m, 'trimgloss', (0, bz - .13, zd - .172), (.26, .15, .02), .008, 3); rbox(m, 'dash', (0, .40, zs + .20), (.20, .16, .60), .04, 4)
    for x in (-.075, .075):
        q = Mesh(); lathe(q, 'chrome', [(.046, 0), (.048, .006), (.043, .010), (.041, .004)], 28); lathe(q, 'gauge', [(1e-4, .003), (.042, .003)], 28); m.join(q.moved(aim([0, .25, -1]), (W * .43 + x, bz + .005, zd - .212)))
    c = np.array([W * .43, bz - .055, zd - .33]); ax = np.array([0, .42, -1.0]); ax /= np.linalg.norm(ax); A = aim(ax); t = np.linspace(0, 2 * np.pi, 41); path = np.c_[np.cos(t) * .178, 0 * t, np.sin(t) * .178] @ A.T + c; sweep(m, 'leather', path, circ(.0145, 10), up=ax, caps=False)
    q = Mesh(); lathe(q, 'leather', [(.055, -.02), (.058, .0), (.045, .014), (1e-4, .018)], 28); m.join(q.moved(A, c - ax * .012))
    for g in (0, 128, 180, 52)[:3]: d = np.array([np.cos(np.radians(g)), 0, np.sin(np.radians(g))]); p = np.array([c - ax * .010 + (A @ d) * r for r in (.04, .10, .175)]); sweep(m, 'alu' if not mod else 'leather', p, rrect(.030, .010, .004, 2), up=ax)
    sweep(m, 'trim', np.array([c, c - ax * .12, c - ax * .3]), circ(.022, 10), up=(1, 0, 0))
    q = Mesh(); lathe(q, 'leather', [(.012, 0), (.009, .10), (.024, .125), (.026, .145), (.016, .162), (1e-4, .166)], 24); lathe(q, 'dash', [(.055, -.005), (.03, .04), (.012, .06)], 24); m.join(q.moved(rot('x', -12), (0, .475, zs + .30)))
    for sx in (-1, 1):  # paneles de puerta
        rbox(m, 'doorcard', (sx * (W - .125), .52, zfw - .72), (.035, bz - .30, 1.10), .015, 3); rbox(m, 'dash', (sx * (W - .16), .60, zfw - .75), (.07, .05, .42), .022, 4)
    rbox(m, 'mirror', (0, b['height'] - .13, s.rf - .02), (.20, .055, .02), .008, 3)

def shrink(g, d):  # achica sin despegarse del centro del auto
    return g.union(sscale(g, -1, 1, origin=(0, 0))).buffer(.001).buffer(-d - .001).intersection(box(0, -9, 9, 9))

def bajos(s, P):
    """Piso, cardán, diferencial, tanque y escape: se ven con el auto en el elevador."""
    m = P['under'] = Mesh(); W = s.W; L = s.L; y = .205; zf = s.zc - .05; zr = -L/2 + .18; w = 2 * W - .24
    rbox(m, 'under', (0, y + .02, (zf + s.rz + s.Ra) / 2), (w, .02, zf - s.rz - s.Ra), .006, 2); rbox(m, 'under', (0, y + .09, (s.rz + s.Ra + zr) / 2), (2 * W - .92, .02, s.rz + s.Ra - zr), .006, 2)
    rbox(m, 'under', (0, .36, zr - .02), (W * 1.45, .28, .02), .006, 2)
    for sx in (-1, 1):
        rbox(m, 'chassis', (sx * (W * .52), y - .01, 0), (.07, .07, L - .75), .012, 2); rbox(m, 'chassis', (sx * (W - .16), y + .005, (s.fz + s.rz) / 2), (.08, .06, s.c['wheelbase'] - 2 * s.Ra - .02), .012, 2)
        rbox(m, 'paintin', (sx * (W - .475), .44, (s.L/2 - .14 + zf) / 2 + .02), (.03, .34, s.L/2 - .2 - zf), .008, 2)
    for z in (s.fz + .02, s.fz - .42, s.rz + .52, s.rz - .40): rbox(m, 'chassis', (0, y - .008, z), (W * 1.04, .055, .07), .012, 2)
    rbox(m, 'paintin', (0, .50, zf + .03), (2 * W - .30, .42, .02), .006, 2)   # torpedo
    rd = Mesh(); yr = min(.6625, float(s.Y(0., s.L/2 - .16)) - s.up - .035)  # radiador, siempre debajo del capot
    rbox(rd, 'trim', (0, yr - .20, s.L/2 - .20), (W * 1.05, .34, .045), .01, 2)
    for i in range(24): rbox(rd, 'alu', (0, yr - .3525 + i * .0135, s.L/2 - .172), (W * 1.0, .003, .008), .001, 1)
    rbox(rd, 'trim', (0, yr - .0175, s.L/2 - .20), (W * 1.0, .035, .06), .012, 3); m.join(rd)
    # batería, depósitos
    zb = zf + .24; rbox(m, 'battery', (-(W - .60), .60, zb), (.17, .17, .23), .012, 3)
    for k in (-.07, .07): lathe(q := Mesh(), 'chrome', [(.012, 0), (.012, .02), (1e-4, .021)], 14); m.join(q.moved(np.eye(3), (-(W - .60), .685, zb + k)))
    rbox(m, 'tank', (W - .60, .60, zb), (.13, .16, .15), .03, 4); lathe(q := Mesh(), 'trim', [(.026, 0), (.026, .022), (1e-4, .023)], 20); m.join(q.moved(np.eye(3), (W - .60, .68, zb)))
    # escape
    mid = s.c.get('mid'); ex = -W * .30; zt = -L/2 + .05; r = .026; path = [(ex * .55, .20, s.fz - .18), (ex, .165, s.fz - .50), (ex, .160, .1), (ex, .160, s.rz + .55), (ex, .20, s.rz + .22), (ex * 1.2, .36, s.rz), (ex * 1.4, .27, s.rz - .30), (-W * .56, .245, zt + .18), (-W * .56, .245, zt)]
    if mid: path = [(ex, .22, s.rz + .30)] + path[-5:]
    es = str(s.st.get('escape') or '')
    if not mid and es in ('lateral', 'lateral_negro', 'cortos', 'costado_atras', 'chimeneas', 'alto'): path = path[:4]  # sale por otro lado
    elif 'central' in es or es == 'tres': path = path[:-2] + [(0, .245, zt + .18), (0, .245, zt)]
    t = np.linspace(0, len(path) - 1, 70); cs = CubicSpline(np.arange(len(path)), np.array(path)); sweep(m, 'exhaust', cs(t), circ(r, 14))
    q = Mesh(); lathe(q, 'exhaust', [(.03, -.26), (.075, -.24), (.085, -.22), (.085, .22), (.075, .24), (.03, .26)], 28); P['muffler'] = q.moved(np.diag([1.25, .8, 1]) @ aim([0, 0, 1]), (ex, .165, .05))
    ztk = max(s.rz - s.Ra - .14 if -L/2 + .1 < s.rz - s.Ra - .4 else s.rz - .38, -L/2 + .34); rbox(m, 'tank', (W * .30, .255, ztk), (W * .85, .17, .36), .05, 5)
    lathe(q := Mesh(), 'steel', [(.012, 0), (.018, 0), (.018, .012), (1e-4, .012)], 6); m.join(q)

if __name__ == '__main__':
    out = os.path.join(ROOT, 'assets/autos'); os.makedirs(out, exist_ok=True)
    for id in sys.argv[1:] or CARS:
        s, P = build(id); save(P, f'{out}/{id}.glb')
        if id in ('tero', 'nandu', 'benteveo', 'churrinche', 'aguilucho', 'picaflor', 'hornero', 'calandria', 'chimango', 'cardenal', 'martineta', 'cascarudo', 'huron', 'coipo'):  # todo unido, para el tránsito
            a = Mesh(); [a.join(m) for n, m in P.items() if n not in ('under', 'muffler')]
            low = Mesh(); same = {'jamb': 'liner', 'inner': 'liner', 'headliner': 'liner', 'trimgloss': 'trim', 'carpet': 'liner', 'seatside': 'seat', 'doorcard': 'seat', 'leather': 'liner', 'dash': 'liner', 'gauge': 'liner', 'reverse': 'plate', 'mirror': 'chrome', 'alu': 'chrome', 'carbon': 'trim', 'steel': 'chrome', 'paintin': 'paint'}
            for k, v in a.d.items(): q = Mesh(); q.d[k] = v; low.join(q.recolor(k, same.get(k, k)))
            save({'auto': low}, f'{out}/t_{id}.glb')
        print(id, len(P), sum(m.tris() for m in P.values()), os.path.getsize(f'{out}/{id}.glb') // 1024, 'KB', flush=True)
