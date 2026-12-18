# Atlas 1024x1024 de papel y tela: pergaminos, talismanes, banderas y letreros propios de SLOP.
# Uso: blender --background --factory-startup --python atlas.py -- <salida.png>
# Celdas (x0, y0, x1, y1 en 0..1, origen abajo a la izquierda) usadas por kit.py en CELDAS.
import bpy, math, random, sys
out = sys.argv[sys.argv.index("--") + 1]
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
jp = bpy.data.fonts.load(r"C:\Windows\Fonts\YuGothB.ttc")
mats = {}


def mat(rgb):
    if rgb not in mats:
        m = bpy.data.materials.new(str(rgb)); m.use_nodes = True
        nt = m.node_tree; nt.nodes.clear()
        e = nt.nodes.new("ShaderNodeEmission")
        e.inputs[0].default_value = tuple((c / 255) ** 2.2 for c in rgb) + (1,)
        o = nt.nodes.new("ShaderNodeOutputMaterial"); nt.links.new(e.outputs[0], o.inputs[0])
        mats[rgb] = m
    return mats[rgb]


Z = [0.0]


def poly(pts, rgb):
    Z[0] += 0.0005
    me = bpy.data.meshes.new("p"); me.from_pydata([(x, y, Z[0]) for x, y in pts], [], [list(range(len(pts)))])
    ob = bpy.data.objects.new("p", me); me.materials.append(mat(rgb)); sc.collection.objects.link(ob)


def rect(x0, y0, x1, y1, rgb):
    poly([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], rgb)


def ring(cx, cy, r, w, rgb, n=48, a0=0, a1=360):
    for i in range(n):
        a, b = math.radians(a0 + (a1 - a0) * i / n), math.radians(a0 + (a1 - a0) * (i + 1) / n)
        poly([(cx + math.cos(a) * r, cy + math.sin(a) * r), (cx + math.cos(b) * r, cy + math.sin(b) * r),
              (cx + math.cos(b) * (r - w), cy + math.sin(b) * (r - w)), (cx + math.cos(a) * (r - w), cy + math.sin(a) * (r - w))], rgb)


def text(s, x, y, size, rgb):
    Z[0] += 0.0005
    cu = bpy.data.curves.new("t", "FONT"); cu.body = s; cu.font = jp; cu.size = size
    cu.align_x, cu.align_y = "CENTER", "CENTER"
    ob = bpy.data.objects.new("t", cu); ob.location = (x, y, Z[0]); cu.materials.append(mat(rgb)); sc.collection.objects.link(ob)


def emblema(cx, cy, r, rgb):
    """Emblema propio de SLOP: anillo abierto, dos garras que forman una S y tres puntas."""
    ring(cx, cy, r, r * 0.13, rgb, 40, 25, 155); ring(cx, cy, r, r * 0.13, rgb, 40, 205, 335)
    for s in (1, -1):
        n = 18; a = []; b = []
        for i in range(n + 1):
            t = i / n; ang = math.radians(-60 + 250 * t); rr = r * 0.31; w = r * 0.17 * math.sin(math.pi * min(1, 0.12 + t * .88)) + 0.0004
            px, py = math.cos(ang) * rr, r * 0.30 + math.sin(ang) * rr
            nx, ny = math.cos(ang), math.sin(ang)
            a.append((cx + s * (px + nx * w / 2), cy + s * (py + ny * w / 2))); b.append((cx + s * (px - nx * w / 2), cy + s * (py - ny * w / 2)))
        for i in range(n):
            poly([a[i], a[i + 1], b[i + 1], b[i]], rgb)
    for ang in (0, 180):
        c, s_ = math.cos(math.radians(ang)), math.sin(math.radians(ang))
        poly([(cx + c * r * 1.15, cy), (cx + c * r * 0.68, cy + r * 0.13), (cx + c * r * 0.68, cy - r * 0.13)], rgb)


def mancha(x0, y0, x1, y1, seed, rgb, n):
    rnd = random.Random(seed)
    for _ in range(n):
        x, y, r = rnd.uniform(x0, x1), rnd.uniform(y0, y1), rnd.uniform(0.002, 0.007)
        x, y = min(max(x, x0 + r), x1 - r), min(max(y, y0 + r), y1 - r)
        poly([(x + math.cos(k) * r * rnd.uniform(.5, 1), y + math.sin(k) * r * rnd.uniform(.5, 1)) for k in [i * 0.785 for i in range(8)]], rgb)


TINTA, ROJO, PAPEL, CARBON, VIOLETA, HUESO = (30, 24, 28), (128, 26, 32), (206, 192, 162), (34, 32, 38), (92, 58, 138), (214, 208, 196)
# 1-2 pergaminos (0.25 x 0.5 cada uno)
for k, (kan, sub) in enumerate((("封", "SLOP"), ("速", "CORRE"))):
    x = k * 0.25
    rect(x, .5, x + .25, 1, (74, 34, 38) if k == 0 else (44, 40, 62)); mancha(x, .5, x + .25, 1, k, (62, 30, 34) if k == 0 else (38, 34, 54), 50)
    rect(x + .03, .56, x + .22, .94, PAPEL); mancha(x + .03, .56, x + .22, .94, 5 + k, (192, 175, 143), 60)
    text(kan, x + .125, .80, .20, TINTA); emblema(x + .125, .648, .036, ROJO); text(sub, x + .125, .585, .030, TINTA)
# 3-4 banderas
for k, (bg, sp, fg) in enumerate((((96, 22, 28), (84, 18, 25), HUESO), (CARBON, (42, 39, 48), (150, 112, 196)))):
    x = .5 + k * .25
    rect(x, .5, x + .25, 1, bg); mancha(x, .5, x + .25, 1, 20 + k, sp, 80)
    rect(x, .965, x + .25, .975, fg); rect(x, .525, x + .25, .535, fg)
    emblema(x + .125, .85, .075, fg)
    for i, ch in enumerate("SLOP"):
        text(ch, x + .125, .735 - i * .052, .058, fg)
# 5-8 talismanes (0.125 x 0.25)
for k, kan in enumerate("守力走封"):
    x = k * .125
    rect(x, .25, x + .125, .5, PAPEL); mancha(x, .25, x + .125, .5, 40 + k, (188, 171, 139), 45)
    col = ROJO if k % 2 == 0 else TINTA
    rect(x + .012, .262, x + .113, .268, col); rect(x + .012, .482, x + .113, .488, col)
    rect(x + .012, .262, x + .017, .488, col); rect(x + .108, .262, x + .113, .488, col)
    emblema(x + .0625, .444, .027, col); text(kan, x + .0625, .365, .085, col)
    for i in range(3):
        poly([(x + .035, .318 - i * .016), (x + .09, .324 - i * .016), (x + .09, .318 - i * .016), (x + .035, .312 - i * .016)], col)
# 9 letrero de entrada (0.5 x 0.25)
rect(.5, .25, 1, .5, CARBON); mancha(.5, .25, 1, .5, 60, (44, 41, 48), 120)
rect(.515, .265, .985, .270, (150, 118, 74)); rect(.515, .480, .985, .485, (150, 118, 74))
emblema(.575, .375, .047, (176, 142, 92)); emblema(.925, .375, .047, (176, 142, 92)); text("SLOP", .75, .385, .125, HUESO); text("修 練 場", .75, .297, .038, (176, 142, 92))
# 10-11 señales de preparación (0.5 x 0.125)
rect(0, .125, .5, .25, (96, 22, 28)); mancha(0, .125, .5, .25, 61, (84, 18, 25), 80); text("PREPÁRATE", .27, .187, .066, HUESO); emblema(.052, .187, .036, HUESO)
rect(.5, .125, 1, .25, CARBON); mancha(.5, .125, 1, .25, 62, (44, 41, 48), 80); text("A CORRER", .70, .187, .062, HUESO)
for i in range(3):
    x = .865 + i * .035
    poly([(x, .155), (x + .018, .155), (x + .042, .187), (x + .018, .219), (x, .219), (x + .024, .187)], (160, 124, 208))
# 12 cuerda / 13 papel liso / 14 rojo liso
for i in range(16):
    a = i / 16 * .5
    poly([(a, 0), (a + .020, 0), (a + .032, .125), (a + .012, .125)], (176, 150, 104)) if a + .032 < .5 else None
Z0 = Z[0]
rect(.5, 0, .75, .125, PAPEL); mancha(.5, 0, .75, .125, 63, (192, 175, 143), 40); rect(.75, 0, 1, .125, (104, 26, 30)); mancha(.75, 0, 1, .125, 64, (88, 20, 26), 50)
w = sc.world = bpy.data.worlds.new("w"); w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (.36, .26, .13, 1)
cam = bpy.data.cameras.new("c"); cam.type = "ORTHO"; cam.ortho_scale = 1
co = bpy.data.objects.new("c", cam); co.location = (.5, .5, 5); sc.collection.objects.link(co); sc.camera = co
sc.render.resolution_x = sc.render.resolution_y = 1024
sc.view_settings.view_transform = "Standard"
sc.render.engine = "BLENDER_WORKBENCH" if False else [e for e in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT") if e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items.keys()][0] if any(e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items.keys() for e in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT")) else "CYCLES"
sc.render.filepath = out
bpy.ops.render.render(write_still=True)
print("ATLAS OK", sc.render.engine)
