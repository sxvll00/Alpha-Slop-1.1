# Kit modular del Pasillo Dojo de SLOP. Crea las piezas, las exporta a GLB y monta una vista previa.
# Ejes de trabajo: los de Roblox (X derecha, Y arriba, Z hacia el lobby), 1 unidad = 1 stud.
# Cada pieza es un conjunto de mallas, una por material: "<Pieza>__<material>".
# Uso: blender --background --factory-startup --python kit.py -- <raiz> export|render:<vista>[,<vista>...]
import bpy, bmesh, math, os, sys, json, random
from mathutils import Vector, Matrix
root, mode = sys.argv[sys.argv.index("--") + 1:][:2]
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
TEX = os.path.join(root, "texturas")
TILE = {"madera": 7, "piedra": 12, "hormigon": 10, "metal": 5, "teja": 6, "yeso": 8, "papel": 1, "energia": 4, "luz": 4}
CELDAS = {"perg0": (0, .5, .25, 1), "perg1": (.25, .5, .5, 1), "band0": (.5, .5, .75, 1), "band1": (.75, .5, 1, 1),
          "tal0": (0, .25, .125, .5), "tal1": (.125, .25, .25, .5), "tal2": (.25, .25, .375, .5), "tal3": (.375, .25, .5, .5),
          "letrero": (.5, .25, 1, .5), "prep": (0, .125, .5, .25), "salida": (.5, .125, 1, .25), "cuerda": (.01, .01, .45, .115),
          "liso": (.51, .01, .74, .115), "rojo": (.76, .01, .99, .115)}
B = {}  # (pieza, material) -> bmesh


def to_b(v):
    return Vector((v[0], -v[2], v[1]))


def bm_of(a, m):
    if (a, m) not in B:
        b = bmesh.new(); b.loops.layers.uv.new("UVMap"); B[(a, m)] = b
    return B[(a, m)]


def add(a, m, verts, faces, grain=None, uvs=None, smooth=False):
    """Añade caras con UV en escala real (proyección por caja). grain = eje de la veta."""
    b = bm_of(a, m); uv = b.loops.layers.uv.active
    vs = [b.verts.new(to_b(v)) for v in verts]
    t = TILE[m]; off = (random.random() if m in ("madera", "metal", "yeso") else 0, random.random() if m == "madera" else 0)
    g = Vector(grain).normalized() if grain is not None else None
    for fi, f in enumerate(faces):
        p = [Vector(verts[i]) for i in f]
        n = Vector((0, 0, 0))
        for i in range(len(p)):
            n += (p[i] - p[0]).cross(p[(i + 1) % len(p)] - p[0])
        if n.length < 1e-9:
            continue
        n.normalize()
        try:
            face = b.faces.new([vs[i] for i in f])
        except ValueError:
            continue
        face.smooth = smooth
        if uvs:
            for l, c in zip(face.loops, uvs[fi]):
                l[uv].uv = c
            continue
        vdir = g if g is not None else Vector((0, 1, 0))
        if abs(n.dot(vdir)) > 0.9:
            vdir = Vector((0, 0, 1)) if abs(n.z) < 0.9 else Vector((1, 0, 0))
        vdir = (vdir - n * vdir.dot(n)).normalized(); udir = vdir.cross(n)
        for l, q in zip(face.loops, p):
            l[uv].uv = (q.dot(udir) / t + off[0], q.dot(vdir) / t + off[1])


def rotm(rot):
    r = [math.radians(k) for k in (rot or (0, 0, 0))]
    return Matrix.Rotation(r[1], 3, "Y") @ Matrix.Rotation(r[0], 3, "X") @ Matrix.Rotation(r[2], 3, "Z")


def box(a, m, c, s, rot=None, bev=0.08, grain="auto"):
    """Caja con los cantos biselados."""
    R = rotm(rot); c = Vector(c); h = [k / 2 for k in s]; bv = min(bev, min(h) * 0.6)
    verts, idx = [], {}
    for ax in range(3):
        for sg in (-1, 1):
            o1, o2 = [k for k in range(3) if k != ax]
            for s1 in (-1, 1):
                for s2 in (-1, 1):
                    v = [0, 0, 0]; v[ax] = sg * h[ax]; v[o1] = s1 * (h[o1] - bv); v[o2] = s2 * (h[o2] - bv)
                    k = [0, 0, 0]; k[ax] = sg; k[o1] = s1; k[o2] = s2
                    idx[(ax, tuple(k))] = len(verts); verts.append(c + R @ Vector(v))
    F = []

    def put(ids, outdir):
        p = [verts[i] for i in ids]; n = (p[1] - p[0]).cross(p[2] - p[0])
        F.append(ids if n.dot(R @ Vector(outdir)) > 0 else ids[::-1])
    for ax in range(3):
        o1, o2 = [k for k in range(3) if k != ax]
        for sg in (-1, 1):
            q = []
            for s1, s2 in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                k = [0, 0, 0]; k[ax] = sg; k[o1] = s1; k[o2] = s2; q.append(idx[(ax, tuple(k))])
            d = [0, 0, 0]; d[ax] = sg; put(q, d)
        for s1 in (-1, 1):
            for s2 in (-1, 1):
                k0 = [0, 0, 0]; k0[ax] = -1; k0[o1] = s1; k0[o2] = s2; k1 = list(k0); k1[ax] = 1
                d = [0, 0, 0]; d[o1] = s1; d[o2] = s2
                put([idx[(o1, tuple(k0))], idx[(o1, tuple(k1))], idx[(o2, tuple(k1))], idx[(o2, tuple(k0))]], d)
    for x in (-1, 1):
        for y in (-1, 1):
            for z in (-1, 1):
                put([idx[(k, (x, y, z))] for k in range(3)], (x, y, z))
    if grain == "auto":
        g = [0, 0, 0]; g[max(range(3), key=lambda k: s[k])] = 1; grain = R @ Vector(g)
    add(a, m, verts, F, grain if m in ("madera", "metal") else None)


def lathe(a, m, c, prof, seg=16, rot=None, phase=0, smooth=True):
    """Sólido de revolución: prof = [(radio, altura), ...] de abajo a arriba."""
    R = rotm(rot); c = Vector(c); V, F = [], []
    for r, y in prof:
        for i in range(seg):
            t = 2 * math.pi * (i + phase) / seg; V.append(c + R @ Vector((math.cos(t) * r, y, math.sin(t) * r)))
    for k in range(len(prof) - 1):
        for i in range(seg):
            j = (i + 1) % seg
            F.append([k * seg + i, (k + 1) * seg + i, (k + 1) * seg + j, k * seg + j])
    F.append(list(range(seg))); F.append([(len(prof) - 1) * seg + i for i in range(seg)][::-1])
    add(a, m, V, F, R @ Vector((0, 1, 0)), smooth=smooth)


def sweep(a, m, path, w, h, bevel=True, up=(0, 1, 0), taper=None):
    """Barra de sección rectangular (w x h) que sigue una curva."""
    P = [Vector(p) for p in path]; V, F = [], []; k = min(w, h) * 0.14 if bevel else 0
    sec = [(-w / 2 + k, -h / 2), (w / 2 - k, -h / 2), (w / 2, -h / 2 + k), (w / 2, h / 2 - k), (w / 2 - k, h / 2), (-w / 2 + k, h / 2), (-w / 2, h / 2 - k), (-w / 2, -h / 2 + k)] if bevel else \
          [(-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2)]
    n = len(sec)
    for i, p in enumerate(P):
        d = (P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]).normalized()
        side = d.cross(Vector(up)).normalized(); u = side.cross(d); s = taper(i / (len(P) - 1)) if taper else 1
        V += [p + side * x * s + u * y * s for x, y in sec]
    for i in range(len(P) - 1):
        for j in range(n):
            q = (j + 1) % n; F.append([i * n + j, i * n + q, (i + 1) * n + q, (i + 1) * n + j])
    F.append(list(range(n))[::-1]); F.append([(len(P) - 1) * n + j for j in range(n)])
    add(a, m, V, F, P[-1] - P[0])


def tube(a, m, path, r, seg=8, cell=None, closed=False, twist=0):
    P = [Vector(p) for p in path]; N = len(P); V, F, U = [], [], []
    for i, p in enumerate(P):
        d = ((P[(i + 1) % N] - P[i - 1]) if closed else (P[min(i + 1, N - 1)] - P[max(i - 1, 0)])).normalized()
        ref = Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((1, 0, 0)); s = d.cross(ref).normalized(); u = s.cross(d)
        rr = r(i / max(1, N - 1)) if callable(r) else r
        for j in range(seg):
            t = 2 * math.pi * j / seg + twist * i; bump = 1 + (0.16 * math.cos(3 * 2 * math.pi * j / seg) if twist else 0)
            V.append(p + (s * math.cos(t) + u * math.sin(t)) * rr * bump)
    for i in range(N if closed else N - 1):
        for j in range(seg):
            q, n = (j + 1) % seg, (i + 1) % N
            F.append([i * seg + j, i * seg + q, n * seg + q, n * seg + j])
            if cell:
                x0, y0, x1, y1 = CELDAS[cell]; f0, f1 = (i % 8) / 8, (i % 8 + 1) / 8
                U.append([(x0 + (x1 - x0) * f0, y0 + (y1 - y0) * j / seg), (x0 + (x1 - x0) * f0, y0 + (y1 - y0) * (j + 1) / seg),
                          (x0 + (x1 - x0) * f1, y0 + (y1 - y0) * (j + 1) / seg), (x0 + (x1 - x0) * f1, y0 + (y1 - y0) * j / seg)])
    if not closed and not cell:
        F.append(list(range(seg))[::-1]); F.append([(N - 1) * seg + j for j in range(seg)])
    add(a, m, V, F, uvs=U if cell else None, smooth=True)


def hoja(a, cell, c, w, h, rot=None, seg=6, wave=0.0, double=True):
    """Hoja de papel o tela (dos caras) con el dibujo de una celda del atlas."""
    R = rotm(rot); c = Vector(c); x0, y0, x1, y1 = CELDAS[cell]; V, F, U = [], [], []
    for k in range(seg + 1):
        t = k / seg; z = math.sin(t * 5.5) * wave * (1 - t * 0.2)
        V += [c + R @ Vector((-w / 2, h / 2 - t * h, z)), c + R @ Vector((w / 2, h / 2 - t * h, z))]
    base = len(V); e = R @ Vector((0, 0, -0.03)); V += [v + e for v in V]
    for k in range(seg):
        v0, v1 = y1 + (y0 - y1) * k / seg, y1 + (y0 - y1) * (k + 1) / seg; i = k * 2
        F.append([i + 2, i + 3, i + 1, i]); U.append([(x0, v1), (x1, v1), (x1, v0), (x0, v0)])
        if double:
            F.append([base + i, base + i + 1, base + i + 3, base + i + 2]); U.append([(x1, v0), (x0, v0), (x0, v1), (x1, v1)])
    add(a, "papel", V, F, uvs=U)


def cinta(a, m, pts, w, depth, z=0.0):
    """Trazo plano con relieve en el plano XY (para símbolos). pts = [(x, y, ancho)]."""
    V, F = [], []; n = len(pts)
    for i, (x, y, k) in enumerate(pts):
        a0, a1 = pts[max(i - 1, 0)], pts[min(i + 1, n - 1)]; d = Vector((a1[0] - a0[0], a1[1] - a0[1], 0)).normalized(); q = Vector((-d.y, d.x, 0)) * w * k / 2
        for zz in (z, z + depth):
            V += [Vector((x, y, zz)) - q, Vector((x, y, zz)) + q]
    for i in range(n - 1):
        o, p = i * 4, i * 4 + 4
        F += [[o + 2, p + 2, p + 3, o + 3], [o, o + 1, p + 1, p], [o, p, p + 2, o + 2], [o + 1, o + 3, p + 3, p + 1]]
    F += [[0, 2, 3, 1], [n * 4 - 4, n * 4 - 3, n * 4 - 1, n * 4 - 2]]
    add(a, m, V, F)


def arco(r, a0, a1, n=24, k=1.0):
    return [(math.cos(math.radians(a0 + (a1 - a0) * i / n)) * r, math.sin(math.radians(a0 + (a1 - a0) * i / n)) * r, k) for i in range(n + 1)]


def simbolo(a, m, r, depth, z=0.0):
    """Emblema de SLOP en relieve (el mismo dibujo que el atlas)."""
    cinta(a, m, arco(r * .93, 25, 155), r * .13, depth, z); cinta(a, m, arco(r * .93, 205, 335), r * .13, depth, z)
    for s in (1, -1):
        p = []
        for i in range(19):
            t = i / 18; g = math.radians(-60 + 250 * t)
            p.append((s * math.cos(g) * r * .31, s * (r * .30 + math.sin(g) * r * .31), max(.06, math.sin(math.pi * min(1, .12 + t * .88)))))
        cinta(a, m, p, r * .18, depth, z)
        cinta(a, m, [(s * r * .68, 0, 1), (s * r * 1.16, 0, .04)], r * .26, depth, z)


random.seed(7)
# ===================================================================== ARQUITECTURA
def muro():  # 20 de largo (Z), 21 de alto; mira a +X desde el muro
    A = "ModuloMuro"
    box(A, "piedra", (.8, 1.5, 0), (1.6, 3, 20), bev=.2); box(A, "piedra", (.65, 3.25, 0), (1.3, .5, 20), bev=.12)
    box(A, "hormigon", (.2, 12, 0), (.4, 18, 20), bev=.02)
    for z in (-5, 5):
        box(A, "yeso", (.45, 10.2, z), (.2, 11.6, 7.6), bev=.02)
        for y, t in ((4.2, .8), (16.2, .8)):
            box(A, "madera", (.75, y, z), (.8, t, 9), bev=.1)
        for s in (-1, 1):
            box(A, "madera", (.75, 10.2, z + s * 4.15), (.8, 11.2, .7), bev=.1)
        for k in range(-2, 3):  # celosía
            box(A, "madera", (.65, 10.2, z + k * 1.35), (.3, 11.2, .2), bev=.04)
        for y in (6.4, 8.2, 13.6):
            box(A, "madera", (.72, y, z), (.26, .2, 7.6), bev=.04)
    box(A, "hormigon", (.5, 18.2, 0), (1, 1.6, 20), bev=.12); box(A, "madera", (.95, 19.7, 0), (1.9, 1.4, 20), bev=.15)
    box(A, "madera", (.7, 20.7, 0), (1.4, .6, 20), bev=.1); box(A, "madera", (.5, 21.6, 0), (1, 1.3, 20), bev=.1)
    for k in range(-4, 5):
        box(A, "madera", (1.5, 20.65, k * 2.2), (1.7, .5, .5), bev=.06)


def alto():  # tramo superior, de y=0 a 34 (se coloca sobre la galería)
    A = "ModuloAlto"
    box(A, "hormigon", (.2, 17, 0), (.4, 34, 20), bev=.02)
    for y, h, d in ((.6, 1.2, 1.1), (17, .9, .9), (22.4, .9, .9), (33, 1.6, 1.5)):
        box(A, "madera", (d / 2, y, 0), (d, h, 20), bev=.12)
    for z in (-9.6, -3.2, 3.2, 9.6):
        box(A, "madera", (.5, 17, z), (1, 33, .8), bev=.1)
    for z in (-6.4, 0, 6.4):  # ventanas de papel con luz tenue
        box(A, "luz", (.3, 19.7, z), (.3, 4.4, 5.4), bev=.02)
        for k in (-1.35, 0, 1.35):
            box(A, "madera", (.55, 19.7, z + k), (.2, 4.4, .16), bev=.03)
        box(A, "madera", (.55, 19.7, z), (.22, .16, 5.4), bev=.03)


def columna():
    A = "Columna"
    box(A, "piedra", (0, .5, 0), (4.4, 1, 4.4), bev=.2); lathe(A, "piedra", (0, 1, 0), [(2, 0), (2.1, .5), (1.9, 1.1), (1.65, 1.5)], 16)
    lathe(A, "madera", (0, 2.4, 0), [(1.45, 0), (1.52, 5), (1.45, 11), (1.3, 15.2)], 16)
    for y in (3.2, 9.6, 16.2):
        lathe(A, "metal", (0, y, 0), [(1.56, 0), (1.68, .12), (1.68, .68), (1.52, .8)], 16)
    for i in range(6):
        t = i / 6 * 2 * math.pi; box(A, "metal", (math.cos(t) * 1.68, 10, math.sin(t) * 1.68), (.26, .26, .26), (0, -math.degrees(t), 0), .07)
    for y, w in ((17.6, 2.8), (18.7, 3.8), (19.9, 5.0)):  # ménsula escalonada (tokyō)
        box(A, "madera", (0, y, 0), (1.5, .9, w), bev=.16); box(A, "madera", (0, y, 0), (w * .8, .9, 1.5), bev=.16)
        for s in (-1, 1):
            box(A, "madera", (0, y + .55, s * (w / 2 - .5)), (1.1, .5, 1.1), bev=.12)


def viga():  # cercha de techo, 88 de luz; origen en el eje de la viga
    A = "VigaTecho"
    n = 16
    box(A, "madera", (0, 0, 0), (88, 2.6, 2.2), bev=.28)
    sweep(A, "madera", [(-43 + 86 * i / n, -3.6 - 3.2 * (abs(i / n - .5) * 2) ** 2.2, 0) for i in range(n + 1)], 1.5, 1.7, up=(0, 1, 0))
    for x in (-36, -24, -12, 0, 12, 24, 36):
        box(A, "madera", (x, -2.3, 0), (1.2, 3, 1.3), bev=.14)
    for s in (-1, 1):
        box(A, "metal", (s * 12, 0, 0), (1.4, 2.9, 2.5), bev=.1); box(A, "metal", (s * 30, 0, 0), (1.4, 2.9, 2.5), bev=.1)
        for k, w in enumerate((7, 4.6, 2.4)):
            box(A, "madera", (s * (44 - w / 2), -2.2 - k * 1.7, 0), (w, 1.5, 1.9), bev=.2)
        box(A, "madera", (s * 39.5, -7.2, 0), (1.3, 12, 1.2), (0, 0, s * -42), .14)


def techo():
    A = "TechoLateral"  # 20 (Z) x 23 (X); x=0 en el muro
    box(A, "madera", (11.5, .15, 0), (23, .3, 20), bev=.02, grain=(0, 0, 1))
    for x in (.8, 6, 11.5, 17, 22.4):
        box(A, "madera", (x, -.45, 0), (.8, 1, 20), bev=.1)
    for z in (-6, 0, 6):
        box(A, "madera", (11.5, -.3, z), (22.6, .6, .5), bev=.07)
    A = "TechoCentral"  # celosía por la que entra la luz (42 x 20)
    for x in (-20.6, -10.3, 0, 10.3, 20.6):
        box(A, "madera", (x, 0, 0), (.9, 1.2, 20), bev=.12)
    for k in range(10):
        box(A, "madera", (0, .5, -9 + k * 2), (42, .35, .55), bev=.06)


def suelo():
    A = "SueloLateral"  # 20 (Z) x 26 (X), centrado
    box(A, "piedra", (0, .05, 0), (26, .1, 20), bev=.01)
    for x in (-12.6, 12.6):
        box(A, "metal", (x, .1, 0), (.5, .14, 20), bev=.04)
    A = "SueloCentral"  # 20 x 38: losas sueltas, ninguna igual
    r = random.Random(4); box(A, "hormigon", (0, .02, 0), (38, .04, 20), bev=.005)
    for i in range(6):
        for j in range(4):
            w = 6.2; x = -19 + 6.333 * (i + .5); z = -10 + 5 * (j + .5)
            box(A, "piedra" if (i + j) % 3 else "hormigon", (x, .06 + r.uniform(0, .03), z), (w - r.uniform(.05, .18), .12, 4.86 - r.uniform(0, .12)), (0, r.uniform(-.25, .25), 0), .05)


def puerta():
    A = "GranPuerta"; n = 28
    cur = lambda x, y, k: [(-x + 2 * x * i / n, y + k * (abs(i / n - .5) * 2) ** 3, 0) for i in range(n + 1)]
    for s in (-1, 1):
        X = s * 46
        box(A, "piedra", (X, 1.2, 0), (9.4, 2.4, 9.4), bev=.35); box(A, "piedra", (X, 3, 0), (7.8, 1.4, 7.8), bev=.3)
        lathe(A, "madera", (X, 3.6, 0), [(2.95, 0), (2.85, 14), (2.6, 30), (2.45, 41)], 20)
        for y in (4.2, 15, 31.5):
            lathe(A, "metal", (X, y, 0), [(2.95, 0), (3.2, .25), (3.2, 1.5), (2.9, 1.75)], 20)
        for i in range(8):
            t = i / 8 * 2 * math.pi; box(A, "metal", (X + math.cos(t) * 3.2, 15.9, math.sin(t) * 3.2), (.45, .45, .45), (0, -math.degrees(t), 0), .12)
        for z in (-8.5, 8.5):  # pilares de apoyo
            box(A, "piedra", (X, .9, z), (4.4, 1.8, 4.4), bev=.25); lathe(A, "madera", (X, 1.7, z), [(1.35, 0), (1.25, 12), (1.15, 20)], 14)
            lathe(A, "metal", (X, 20, z), [(1.35, 0), (1.5, .2), (1.5, 1), (1.2, 1.3)], 14)
        for y in (8, 17.5):
            box(A, "madera", (X, y, 0), (1.3, 1.7, 22), bev=.2)
        box(A, "madera", (X, 22.6, 0), (2.6, .8, 22), bev=.15)
        for q in (-1, 1):
            box(A, "teja", (X + q * 1.6, 23.6, 0), (3.9, .5, 23), (0, 0, q * -24), .1)
        box(A, "teja", (X, 24.6, 0), (.9, .8, 23.4), bev=.15)
        for y, w in ((43.2, 7), (44.4, 10)):
            box(A, "madera", (X, y, 0), (w, 1, 2), bev=.18); box(A, "madera", (X, y, 0), (2, 1, w), bev=.18)
    box(A, "madera", (0, 33.4, 0), (106, 3.4, 2.4), bev=.35)
    for s in (-1, 1):
        box(A, "madera", (s * 50.4, 33.4, 0), (1.2, 5, 3), bev=.2)
        for x in (9.5, 27):
            box(A, "madera", (s * x, 38.6, 0), (1.7, 7.2, 1.7), bev=.2)
            box(A, "metal", (s * x, 35.4, 0), (2.1, .7, 2.6), bev=.1)
    sweep(A, "madera", cur(54, 43.6, 2.2), 3.4, 3); sweep(A, "madera", cur(56, 46.6, 2.8), 5.4, 2)
    for i in range(36):  # canecillos
        x = -52.5 + 105 * i / 35; box(A, "madera", (x, 48 + 2.9 * (abs(x) / 56) ** 3, 0), (.7, .8, 10.4), bev=.1)
    for q in (-1, 1):  # faldones de teja curvos
        V, F = [], []
        for i in range(n + 1):
            x, y, _ = cur(57.5, 0, 3.4)[i]
            V += [(x, y + 53, 0), (x, y + 50.2, q * 3.4), (x, y + 48.5, q * 7), (x, y + 47.9, q * 7), (x, y + 49.6, q * 3.4), (x, y + 52, 0)]
        for i in range(n):
            o, p = i * 6, i * 6 + 6
            for k in range(5):
                f = [o + k, p + k, p + k + 1, o + k + 1]; F.append(f if q > 0 else f[::-1])
        for o in (0, n * 6):
            f = [o + k for k in range(6)]; F.append(f if (o == 0) == (q > 0) else f[::-1])
        add(A, "teja", V, F)
        for i in range(59):
            x = -56.5 + 113 * i / 58; y = 3.4 * (abs(x) / 57.5) ** 3
            sweep(A, "teja", [(x, y + 53.1, q * .2), (x, y + 50.4, q * 3.4), (x, y + 48.7, q * 7.15)], .62, .5, False)
            lathe(A, "teja", (x, y + 48.6, q * 7.1), [(.52, 0), (.52, .3)], 8, (q * 90, 0, 0), smooth=False)
    sweep(A, "teja", cur(58.5, 53.7, 3.5), 1.7, 1.7)
    for s in (-1, 1):  # remates en garra
        sweep(A, "metal", [(s * (55.5 + 6 * t), 57 + 6.5 * t ** 1.6, 0) for t in [i / 8 for i in range(9)]], 1.5, 2.2, taper=lambda t: 1.05 - t * .95)
    box(A, "madera", (0, 39, .4), (15, 8.6, 1.4), bev=.25); box(A, "metal", (0, 39, 1.2), (13.6, 7.2, .3), bev=.1)
    # cuerda trenzada y tiras de papel
    tube(A, "papel", [(-42.5 + 85 * i / 48, 31.6 - 2.4 * (1 - ((i / 48 - .5) * 2) ** 2), 1.9) for i in range(49)], lambda t: .55 + .65 * math.sin(math.pi * t), 9, "cuerda", twist=.55)
    for x in (-30, -18, 18, 30):
        y = 31.6 - 2.4 * (1 - (x / 42.5) ** 2) - 1.2
        for k in range(3):
            hoja(A, "liso", (x + (k % 2) * .55, y - .8 - k * 1.35, 2.1), 1.5, 1.6, (0, 0, 14 if k % 2 else -14), 1)


def marco():  # transición: marco octogonal de hormigón y metal con ranura de energía (88 x 44)
    A = "MarcoEnergia"; w, h, c = 42.6, 43.5, 11
    P = [(-w, 0), (-w, h - c), (-w + c, h), (w - c, h), (w, h - c), (w, 0)]
    for (x0, y0), (x1, y1) in zip(P, P[1:]):
        L = math.hypot(x1 - x0, y1 - y0); g = math.degrees(math.atan2(y1 - y0, x1 - x0)); mx, my = (x0 + x1) / 2, (y0 + y1) / 2
        box(A, "hormigon", (mx, my, 0), (L + 1.1, 3.4, 3.2), (0, 0, g), .3)
        q = Vector((math.sin(math.radians(g)), -math.cos(math.radians(g)), 0)); o = Vector((mx, my, 0))
        for z in (-1.25, 1.25):
            box(A, "metal", o + q * 1.75 + Vector((0, 0, z)), (L - .6, .5, .8), (0, 0, g), .08)
        box(A, "energia", o + q * 1.72, (L - 1.4, .22, .5), (0, 0, g), .03); box(A, "energia", o + Vector((0, 0, 1.62)), (L * .72, .22, .12), (0, 0, g), .02)
    for x, y in P[1:-1]:
        box(A, "metal", (x, y, 0), (4.2, 4.2, 4), (0, 0, 45), .35)
    for s in (-1, 1):
        box(A, "piedra", (s * w, 1.3, 0), (6, 2.6, 6), bev=.35)


# ===================================================================== DECORACIÓN
def faroles():
    A = "FarolPiedra"
    box(A, "piedra", (0, .4, 0), (3.6, .8, 3.6), bev=.15); lathe(A, "piedra", (0, .8, 0), [(1.5, 0), (1.3, .5), (.75, .9), (.7, 3.8), (1.0, 4.2), (1.75, 4.8), (1.75, 5.2)], 6, smooth=False)
    for i in range(6):
        t = (i + 0) / 6 * 2 * math.pi; box(A, "piedra", (math.cos(t) * 1.2, 6.5, math.sin(t) * 1.2), (.35, 2.6, .35), (0, -math.degrees(t), 0), .05)
    lathe(A, "luz", (0, 5.3, 0), [(.95, 0), (.95, 2.3)], 6, smooth=False)
    lathe(A, "piedra", (0, 7.7, 0), [(2.5, 0), (2.6, .35), (1.5, 1.1), (.6, 1.6)], 6, smooth=False); lathe(A, "piedra", (0, 9.2, 0), [(.4, 0), (.7, .5), (.5, 1), (.05, 1.5)], 8)
    A = "FarolColgante"  # origen arriba, en el gancho
    tube(A, "metal", [(0, 0, 0), (0, -4, 0)], .09, 6); lathe(A, "madera", (0, -5, 0), [(1.9, 0), (1.75, .35), (.5, 1)], 4, phase=.5, smooth=False)
    for x in (-1, 1):
        for z in (-1, 1):
            box(A, "madera", (x * 1.05, -7, z * 1.05), (.24, 4, .24), bev=.04)
    for y in (-5.2, -7.6, -8.9):
        for s in (-1, 1):
            box(A, "madera", (0, y, s * 1.05), (2.3, .2, .2), bev=.03); box(A, "madera", (s * 1.05, y, 0), (.2, .2, 2.3), bev=.03)
    box(A, "luz", (0, -7, 0), (1.8, 3.5, 1.8), bev=.1); box(A, "madera", (0, -9.1, 0), (2.5, .3, 2.5), bev=.06)
    tube(A, "papel", [(0, -9.2, 0), (0, -11.2, 0)], lambda t: .14 + .2 * t, 7, "rojo")


def papeles():
    for k in (0, 1):
        A = "Pergamino%d" % (k + 1)  # origen en la varilla superior
        hoja(A, "perg%d" % k, (0, -5, 0), 4.6, 9.2, seg=8, wave=.10)
        for y in (-.3, -9.7):
            lathe(A, "madera", (-2.7, y, 0), [(.16, 0), (.26, .1), (.26, .35), (.17, .45), (.17, 4.95), (.26, 5.05), (.26, 5.3), (.16, 5.4)], 8, (0, 0, -90))
        A = "Bandera%d" % (k + 1)  # estandarte con mástil, origen en el suelo
        hoja(A, "band%d" % k, (0, 10.6, .1), 4.4, 8.8, seg=10, wave=.16)
        lathe(A, "madera", (-2.5, 0, 0), [(.26, 0), (.2, 15.6)], 8); lathe(A, "metal", (-2.5, 15.5, 0), [(.3, 0), (.36, .3), (.05, 1.3)], 8)
        box(A, "madera", (-.2, 15.1, .1), (5.2, .26, .26), bev=.05); box(A, "piedra", (-2.5, .45, 0), (2.2, .9, 2.2), bev=.18)
    for k in range(4):
        hoja("Talisman%d" % (k + 1), "tal%d" % k, (0, 0, 0), 1.3, 2.6, seg=4, wave=.05)
    for n, cell, w, h in (("CartelSlop", "letrero", 13, 6.5), ("CartelPrepara", "prep", 12, 3), ("CartelSalida", "salida", 24, 6)):
        hoja(n, cell, (0, 0, .42), w, h, seg=1, double=False); box(n, "madera", (0, 0, 0), (w + .3, h + .3, .7), bev=.1)
        for s in (-1, 1):
            box(n, "madera", (0, s * (h / 2 + .25), .2), (w + 1.6, .6, 1.1), bev=.12); box(n, "metal", (s * (w / 2 + .25), 0, .2), (.5, h + .9, 1), bev=.08)


def varios():
    A = "Emblema"; simbolo(A, "energia", 3, .16, .55); lathe(A, "metal", (0, 0, 0), [(3.9, 0), (3.9, .35), (3.5, .5)], 32, (90, 0, 0)); tube(A, "metal", [(math.cos(i / 32 * 2 * math.pi) * 3.8, math.sin(i / 32 * 2 * math.pi) * 3.8, .4) for i in range(32)], .28, 6, closed=True)
    A = "Sello"  # sello de suelo tumbado en el plano XY (se gira al colocarlo)
    r = random.Random(9)
    for i in range(6):
        cinta(A, "energia", arco(9.6, i * 60 + 4, i * 60 + 56, 8), .34, .06)
    cinta(A, "energia", arco(7.7, 0, 360, 48), .16, .06)
    for i in range(24):  # glifos propios hechos de trazos
        g = math.radians(i * 15); ca, sa = math.cos(g), math.sin(g)
        for _ in range(3):
            p = [(8.1 + r.random() * 1.1, r.uniform(-.55, .55)) for _ in range(2)]
            cinta(A, "energia", [(u * ca - v * sa, u * sa + v * ca, 1) for u, v in p], .13, .06)
    t = [(math.cos(math.radians(90 + k * 360 * 3 / 7)) * 7.5, math.sin(math.radians(90 + k * 360 * 3 / 7)) * 7.5, 1) for k in range(8)]  # estrella de siete puntas
    for u, v in zip(t, t[1:]):
        cinta(A, "energia", [u, v], .12, .06)
    simbolo(A, "energia", 3, .06)
    A = "Cristal"
    r = random.Random(3)
    for i in range(7):
        g = i * 2.4; d = 0 if i == 0 else r.uniform(.8, 1.7); h = 5.2 if i == 0 else r.uniform(1.6, 3.4); w = h * .17
        lathe(A, "energia", (math.cos(g) * d, .2, math.sin(g) * d), [(w * .7, 0), (w, h * .62), (.02, h)], 6, (math.sin(g) * d * 14, 0, -math.cos(g) * d * 14), smooth=False)
    for i in range(6):
        g = i * 1.05; box(A, "piedra", (math.cos(g) * 1.6, .35, math.sin(g) * 1.6), (1.5, .9, 1.3), (r.uniform(-20, 20), i * 40, 10), .22)
    A = "Cadena"  # 12 de largo, origen arriba
    for i in range(11):
        y = -.55 - i * 1.08; pts = []
        for k in range(12):
            g = k / 12 * 2 * math.pi; u, v = math.cos(g) * .42, math.sin(g) * .72; pts.append((u, y + v, 0) if i % 2 else (0, y + v, u))
        tube(A, "metal", pts, .15, 6, closed=True)
    A = "SoporteArmas"
    for s in (-1, 1):
        box(A, "madera", (s * 3.6, 3, 0), (.6, 6, .6), bev=.09); box(A, "madera", (s * 3.6, .25, 0), (.8, .5, 3), bev=.1)
        for y in (2, 3.6, 5.2):
            box(A, "madera", (s * 3.6, y, .55), (.5, .35, .9), bev=.06)
    box(A, "madera", (0, 1, 0), (7.2, .45, .4), bev=.07)
    for y in (2, 3.6, 5.2):  # espadas de madera
        sweep(A, "madera", [(-4.8 + 9.6 * t, y + .45 - .5 * (t - .5) ** 2, .65) for t in [i / 8 for i in range(9)]], .3, .42)
        lathe(A, "metal", (-2.6, y + .42, .65), [(.5, 0), (.5, .12)], 10, (0, 0, 90))
    A = "PosteGolpeo"
    box(A, "piedra", (0, .4, 0), (3.2, .8, 3.2), bev=.18); lathe(A, "madera", (0, .7, 0), [(.85, 0), (.8, 7)], 12)
    tube(A, "papel", [(math.cos(k * .7) * .88, 3.6 + k * .042, math.sin(k * .7) * .88) for k in range(62)], .17, 5, "cuerda")
    for y, g in ((6.2, 0), (5.4, 120), (2.6, 240)):
        t = math.radians(g); lathe(A, "madera", (math.cos(t) * .5, y, math.sin(t) * .5), [(.26, 0), (.18, 2.5)], 8, (0, -g, -90))
    A = "Conducto"  # línea de energía para el muro, 20 de largo
    box(A, "metal", (.35, 0, 0), (.7, 1.1, 20), bev=.12); box(A, "energia", (.72, 0, 0), (.1, .26, 19.4), bev=.02)
    for z in (-8, 0, 8):
        box(A, "metal", (.45, 0, z), (1, 1.5, .8), bev=.12)


def estatua():  # guardián original: bestia sentada con máscara lisa, tres cuernos y collar
    A = "Guardian"; me = bpy.data.metaballs.new("g"); me.resolution = .3; me.threshold = .12; ob = bpy.data.objects.new("g", me); sc.collection.objects.link(ob)
    for x, y, z, r in ((0, 3.4, -1.3, 2.9), (0, 5.4, -.4, 2.5), (0, 7.4, .4, 2.2), (0, 9.9, .9, 2.0), (0, 9.3, 2.0, 1.35), (0, 11, .3, 1.5), (-1.7, 2.2, -1.0, 2.0), (1.7, 2.2, -1.0, 2.0), (-1.9, .9, .9, 1.2), (1.9, .9, .9, 1.2),
                       (-1.25, 5.6, 1.2, 1.3), (1.25, 5.6, 1.2, 1.3), (-1.3, 3.9, 1.8, 1.05), (1.3, 3.9, 1.8, 1.05), (-1.3, 2.3, 2.1, 1.0), (1.3, 2.3, 2.1, 1.0), (-1.3, .9, 2.5, 1.15), (1.3, .9, 2.5, 1.15), (-1.8, 8.6, -.4, 1.2), (1.8, 8.6, -.4, 1.2),
                       (0, 2, -3.6, 1.3), (.6, 3.6, -4.4, 1.1), (.9, 5.4, -4.4, 1.0), (.5, 7, -3.9, .8)):
        e = me.elements.new(); e.co = to_b((x, y, z)); e.radius = r * 1.12
    dg = bpy.context.evaluated_depsgraph_get(); m = bpy.data.meshes.new_from_object(ob.evaluated_get(dg)); bpy.data.objects.remove(ob)
    o2 = bpy.data.objects.new("g2", m); sc.collection.objects.link(o2); d = o2.modifiers.new("d", "DECIMATE"); d.ratio = min(1, 2600 / max(1, sum(len(p.vertices) - 2 for p in m.polygons)))
    m2 = bpy.data.meshes.new_from_object(o2.evaluated_get(bpy.context.evaluated_depsgraph_get())); bpy.data.objects.remove(o2)
    add(A, "piedra", [(v.co.x, v.co.z + 1.6, -v.co.y) for v in m2.vertices], [list(p.vertices) for p in m2.polygons], smooth=True)
    box(A, "piedra", (0, .8, -.6), (8, 1.6, 10), bev=.3); box(A, "hormigon", (0, 1.75, -.6), (7.2, .4, 9.2), bev=.1)
    lathe(A, "metal", (0, 11.4, 2.35), [(1.75, 0), (1.6, .45), (.9, .9), (.1, 1.1)], 8, (78, 0, 0), smooth=False)
    for s in (-1, 1):
        box(A, "energia", (s * .62, 11.75, 3.28), (.75, .2, .2), (0, 0, s * 18), .04)
        tube(A, "metal", [(s * (.9 + 1.7 * t), 12.9 + 3 * t - .6 * t * t, .6 - 1.6 * t) for t in [i / 7 for i in range(8)]], lambda t: .5 * (1 - t) + .04, 8)
    tube(A, "metal", [(0, 13.1 + 2.8 * t, 1.4 - 1.5 * t * t) for t in [i / 7 for i in range(8)]], lambda t: .42 * (1 - t) + .04, 8)
    tube(A, "papel", [(math.cos(k / 24 * 2 * math.pi) * 2.1, 9.4 - math.sin(k / 24 * 2 * math.pi) * .9, .55 + math.sin(k / 24 * 2 * math.pi) * 1.9) for k in range(24)], .34, 7, "cuerda", closed=True, twist=.5)
    hoja(A, "tal0", (0, 7, 3.0), 1.2, 2.4, (-8, 0, 0), 2)


for f in (muro, alto, columna, viga, techo, suelo, puerta, marco, faroles, papeles, varios, estatua):
    f()

# ===================================================================== MATERIALES Y OBJETOS
COL = {"energia": (.30, .12, .75), "luz": (1, .55, .24)}


def material(m):
    M = bpy.data.materials.new(m); M.use_nodes = True; nt = M.node_tree; b = nt.nodes["Principled BSDF"]
    if m in COL:
        b.inputs["Base Color"].default_value = COL[m] + (1,); b.inputs["Emission Color"].default_value = COL[m] + (1,); b.inputs["Emission Strength"].default_value = 2.2 if m == "energia" else 1.6
        return M
    def img(s, cs):
        n = nt.nodes.new("ShaderNodeTexImage"); n.image = bpy.data.images.load(os.path.join(TEX, m + "_" + s + ".png")); n.image.colorspace_settings.name = cs; return n
    nt.links.new(img("color", "sRGB").outputs[0], b.inputs["Base Color"])
    if m == "papel":
        b.inputs["Roughness"].default_value = .95
    else:
        nt.links.new(img("rough", "Non-Color").outputs[0], b.inputs["Roughness"]); nt.links.new(img("metal", "Non-Color").outputs[0], b.inputs["Metallic"])
        k = nt.nodes.new("ShaderNodeNormalMap"); nt.links.new(img("normal", "Non-Color").outputs[0], k.inputs["Color"]); nt.links.new(k.outputs[0], b.inputs["Normal"])
    return M


M = {m: material(m) for m in TILE}; PIEZAS = {}; tris = {}
for (a, m), b in B.items():
    me = bpy.data.meshes.new(a + "__" + m); bmesh.ops.triangulate(b, faces=b.faces[:]); b.to_mesh(me); tris[a + "__" + m] = len(me.polygons); b.free()
    me.materials.append(M[m]); PIEZAS.setdefault(a, []).append(me)
import distribucion
COLOCADO = distribucion.generar()
used = {}
for c in COLOCADO:
    used[c["p"]] = used.get(c["p"], 0) + 1
if mode == "export":
    os.makedirs(os.path.join(root, "modelos"), exist_ok=True); total = 0; medidas = {}
    for a, ms in PIEZAS.items():
        obs = []
        for me in ms:
            o = bpy.data.objects.new(me.name, me); sc.collection.objects.link(o); obs.append(o)
            xs = [(v.co.x, v.co.z, -v.co.y) for v in me.vertices]; lo = [min(p[k] for p in xs) for k in range(3)]; hi = [max(p[k] for p in xs) for k in range(3)]
            medidas.setdefault(a, {})[me.name.split("__")[1]] = {"s": [round(h - l, 4) for l, h in zip(lo, hi)], "c": [round((h + l) / 2, 4) for l, h in zip(lo, hi)]}
        for o in sc.objects:
            o.select_set(o in obs)
        me_mats = [me.materials[0] for me in ms]
        for me in ms:
            me.materials.clear()
        bpy.ops.export_scene.gltf(filepath=os.path.join(root, "modelos", a + ".glb"), export_format="GLB", use_selection=True, export_yup=True, export_materials="NONE", export_animations=False)
        for me, q in zip(ms, me_mats):
            me.materials.append(q)
        t = sum(tris[me.name] for me in ms); total += t * used.get(a, 0)
        print("PIEZA %-15s tris=%-6d max_malla=%-6d usos=%-3d" % (a, t, max(tris[me.name] for me in ms), used.get(a, 0)))
        for o in obs:
            bpy.data.objects.remove(o)
    json.dump({"medidas": medidas, "colocado": COLOCADO, "luces": distribucion.luces()}, open(os.path.join(root, "pasillo.json"), "w"))
    print("TOTAL triangulos colocados", total, "mallas", sum(len(PIEZAS[c["p"]]) for c in COLOCADO)); sys.exit()

# ===================================================================== VISTA PREVIA
E = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))
for c in COLOCADO:
    R = rotm((c.get("rx", 0), c.get("ry", 0), 0)); RB = (E @ R @ E.transposed()).to_4x4(); s = c.get("s", 1)
    for me in PIEZAS[c["p"]]:
        o = bpy.data.objects.new(me.name, me); o.matrix_world = Matrix.Translation(to_b((c["x"], c["y"], c["z"]))) @ RB @ Matrix.Scale(s, 4); sc.collection.objects.link(o)
for p, colr, rng, br in distribucion.luces():
    l = bpy.data.lights.new("l", "POINT"); l.color = [k / 255 for k in colr]; l.energy = br * rng * rng * 1.6; l.shadow_soft_size = .8; l.use_custom_distance = True if hasattr(l, "use_custom_distance") else False
    o = bpy.data.objects.new("l", l); o.location = to_b(p); sc.collection.objects.link(o)
w = sc.world = bpy.data.worlds.new("w"); w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.23, .30, .46, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .55
su = bpy.data.lights.new("s", "SUN"); su.energy = 1.3; su.color = (.75, .83, 1); so = bpy.data.objects.new("s", su); so.rotation_euler = (math.radians(35), math.radians(20), 0); sc.collection.objects.link(so)
g = bpy.data.meshes.new("g"); g.from_pydata([to_b(v) for v in ((-200, -.1, 0), (200, -.1, 0), (200, -.1, -120), (-200, -.1, -120))], [], [[0, 1, 2, 3]]); sc.collection.objects.link(bpy.data.objects.new("g", g))
VISTAS = {"entrada": ((6, 13, -38), (0, 27, -125), 24), "pasillo": ((4, 16, -126), (0, 15, -230), 22), "carrera": ((-6, 14, -205), (3, 13, -300), 22), "transicion": ((0, 16, -272), (0, 17, -340), 20),
          "muro": ((-12, 9, -196), (-45, 11, -214), 30), "prepara": ((18, 9, -96), (-20, 9, -124), 22), "piezas": ((20, 8, -100), (34, 7, -112), 30)}
sc.render.engine = "CYCLES"; pr = bpy.context.preferences.addons["cycles"].preferences
for t in ("OPTIX", "CUDA"):
    try:
        pr.compute_device_type = t; pr.get_devices(); [setattr(d, "use", d.type == t) for d in pr.devices]; sc.cycles.device = "GPU"; break
    except Exception:
        pass
sc.cycles.samples = 48; sc.cycles.use_denoising = True; sc.render.resolution_x, sc.render.resolution_y = 1280, 720; sc.view_settings.view_transform = "AgX"
cam = bpy.data.cameras.new("c"); co = bpy.data.objects.new("c", cam); sc.collection.objects.link(co); sc.camera = co; cam.clip_end = 2000
os.makedirs(os.path.join(root, "previas"), exist_ok=True)
for v in mode.split(":")[1].split(","):
    p, t, lens = VISTAS[v]; co.location = to_b(p); co.rotation_euler = (to_b(t) - to_b(p)).to_track_quat("-Z", "Y").to_euler(); cam.lens = lens
    sc.render.filepath = os.path.join(root, "previas", v + ".png"); bpy.ops.render.render(write_still=True); print("RENDER", v)
