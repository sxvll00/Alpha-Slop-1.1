# Genera las texturas PBR repetibles del pasillo (color, normal, rugosidad, metal) con ruido procedural.
# Uso: blender --background --factory-startup --python texturas.py -- <carpeta_salida> <material>
import bpy, numpy as np, os, sys
out, which = sys.argv[sys.argv.index("--") + 1:][:2]
os.makedirs(out, exist_ok=True)


def fnoise(n, beta, seed, sx=1.0, sy=1.0):
    """Ruido 1/f periódico (sin costuras). sx/sy estiran el ruido en cada eje."""
    r = np.random.default_rng(seed)
    fx = np.fft.fftfreq(n)[None, :] * n * sx
    fy = np.fft.fftfreq(n)[:, None] * n * sy
    f = np.sqrt(fx * fx + fy * fy)
    f[0, 0] = 1
    a = np.real(np.fft.ifft2(np.fft.fft2(r.standard_normal((n, n))) * f ** (-beta)))
    a = (a - a.mean()) / a.std()
    return a


def sm(a, lo, hi):
    t = np.clip((a - lo) / (hi - lo), 0, 1)
    return t * t * (3 - 2 * t)


def blur(a, s):
    n = a.shape[0]
    f = np.fft.fftfreq(n)
    g = np.exp(-2 * (np.pi * s) ** 2 * (f[None, :] ** 2 + f[:, None] ** 2))
    return np.real(np.fft.ifft2(np.fft.fft2(a) * g))


def col(*rgb):
    return np.array(rgb, dtype=float)[None, None, :] / 255


def mix(a, b, t):
    return a + (b - a) * t[..., None]


def save(name, arr, srgb):
    h, w = arr.shape[:2]
    if arr.ndim == 2:
        arr = np.repeat(arr[..., None], 3, 2)
    px = np.ones((h, w, 4), dtype=np.float32)
    px[..., :3] = np.clip(arr, 0, 1)
    im = bpy.data.images.new(name, w, h, alpha=False)
    im.colorspace_settings.name = "sRGB" if srgb else "Non-Color"
    im.pixels.foreach_set(px.ravel())
    im.filepath_raw = os.path.join(out, name + ".png")
    im.file_format = "PNG"
    im.save()


def finish(name, c, h, rough, metal, strength):
    """Oclusión de las hendiduras dentro del color + normal (OpenGL) a partir de la altura."""
    ao = np.clip(1 - 2.2 * np.clip(blur(h, 7) - h, 0, 1), 0.35, 1)
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    l = np.sqrt(dx * dx + dy * dy + 1)
    save(name + "_color", c * ao[..., None], True)
    save(name + "_normal", np.stack([-dx / l, -dy / l, 1 / l], -1) * 0.5 + 0.5, False)
    save(name + "_rough", rough, False)
    save(name + "_metal", metal, False)
    print("TEX", name, c.shape)


def madera():
    n = 1024
    y, x = np.mgrid[0:n, 0:n] / n
    planks = 4
    pid = np.floor(x * planks).astype(int)
    u = x * planks - pid
    c = np.zeros((n, n, 3)); h = np.zeros((n, n)); r = np.zeros((n, n))
    tones = [0.0, 0.35, 0.12, 0.5]
    for k in range(planks):
        warp = fnoise(n, 1.8, 10 + k, 1, 3) * 0.035
        rings = np.sin(2 * np.pi * (np.round(9 + k) * x + warp * 14 + 0.6 * np.sin(2 * np.pi * (y + k * .27)) * 0.5))
        fine = fnoise(n, 0.75, 30 + k, 0.12, 5)
        g = 0.5 + 0.28 * rings + 0.16 * fine
        m = pid == k
        base = mix(col(44, 28, 21), col(98, 64, 43), sm(g, 0.05, 1.0))
        base = mix(base, col(64, 40, 28) * np.ones((n, n, 1)), np.full((n, n), tones[k]))
        c[m] = base[m]
        h[m] = (0.5 + 0.10 * rings + 0.13 * fine)[m]
        r[m] = (0.66 + 0.10 * (1 - g))[m]
    gap = np.minimum(u, 1 - u) / planks * n
    edge = sm(gap, 0.5, 6)
    h = h * edge + (edge - 1) * 0.9
    wear = sm(fnoise(n, 1.7, 77), 0.7, 2.0) * 0.5
    c = mix(c, col(122, 92, 70) * np.ones((n, n, 1)), wear * 0.5)
    c *= (0.25 + 0.75 * edge)[..., None]
    finish("madera", c, h, np.clip(r + wear * 0.12, 0, 1), np.zeros((n, n)), 5)


def piedra():
    n = 1024
    y, x = np.mgrid[0:n, 0:n] / n
    rows, cols = 4, 2
    ry = np.floor(y * rows).astype(int)
    xs = (x + 0.25 * (ry % 2)) % 1
    cx = np.floor(xs * cols).astype(int)
    u, v = xs * cols - cx, y * rows - ry
    wob = fnoise(n, 1.4, 5) * 1.6
    d = np.minimum(np.minimum(u, 1 - u) * n / cols, np.minimum(v, 1 - v) * n / rows) + wob
    e = sm(d, 3, 15)
    cell = np.random.default_rng(3).uniform(-1, 1, (rows, cols))[ry, cx]
    big, mid, fine = fnoise(n, 1.7, 6), fnoise(n, 1.1, 7), fnoise(n, 0.4, 8)
    pits = sm(fnoise(n, 0.9, 9), 1.5, 2.6)
    crack = sm(0.045 - np.abs(fnoise(n, 1.6, 12)), 0, 0.045) * sm(fnoise(n, 1.8, 13), 0.5, 1.3)
    h = e * (0.8 + 0.05 * cell + 0.05 * big + 0.05 * mid + 0.022 * fine) - 0.22 * pits * e - 0.35 * crack * e
    g = np.clip(0.45 + 0.14 * cell + 0.10 * big + 0.09 * mid + 0.04 * fine, 0, 1)
    c = mix(col(50, 51, 57), col(112, 111, 115), g)
    moss = sm(1 - e + 0.25 * big, 0.55, 1.2)
    c = mix(c, col(36, 34, 40) * np.ones((n, n, 1)), np.clip(moss + crack * 0.8, 0, 1))
    finish("piedra", c, h, np.clip(0.78 - 0.08 * big * 0.4 + 0.1 * (1 - e), 0.55, 1), np.zeros((n, n)), 7)


def hormigon():
    n = 1024
    y, x = np.mgrid[0:n, 0:n] / n
    big, mid, fine = fnoise(n, 1.9, 21), fnoise(n, 1.2, 22), fnoise(n, 0.35, 23)
    streak = fnoise(n, 1.3, 24, 1, 7)
    jx = np.minimum(x, 1 - x) * n; jy = np.minimum(y, 1 - y) * n
    joint = sm(np.minimum(jx, jy), 1, 7)
    hole = np.ones((n, n))
    for hx in (0.2, 0.8):
        for hy in (0.25, 0.75):
            hole *= sm(np.hypot(x - hx, y - hy) * n, 11, 17)
    pits = sm(fnoise(n, 0.8, 25), 1.9, 2.8)
    crack = sm(0.03 - np.abs(fnoise(n, 1.7, 26)), 0, 0.03) * sm(fnoise(n, 1.9, 27), 0.6, 1.3)
    h = 0.7 + 0.035 * mid + 0.02 * fine - 0.22 * pits - 0.4 * (1 - joint) - 0.5 * (1 - hole) - 0.3 * crack
    g = np.clip(0.5 + 0.12 * big + 0.07 * mid + 0.03 * fine - 0.10 * np.clip(streak, 0, 3), 0, 1)
    c = mix(col(62, 62, 68), col(134, 131, 130), g)
    c = mix(c, col(42, 39, 44) * np.ones((n, n, 1)), np.clip((1 - joint) * .8 + (1 - hole) * .8 + crack * .7, 0, 1))
    finish("hormigon", c, h, np.clip(0.82 + 0.05 * mid, 0.65, 1), np.zeros((n, n)), 6)


def metal():
    n = 512
    big, mid = fnoise(n, 1.6, 41), fnoise(n, 1.0, 42)
    scr = fnoise(n, 0.6, 43, 0.15, 6)
    rust = sm(fnoise(n, 1.5, 44), 0.7, 1.9)
    h = 0.6 + 0.05 * mid + 0.025 * scr - 0.05 * rust
    c = mix(col(48, 48, 55), col(92, 92, 100), np.clip(0.45 + 0.13 * big + 0.1 * scr, 0, 1))
    c = mix(c, col(86, 48, 36) * np.ones((n, n, 1)), rust * 0.55)
    finish("metal", c, h, np.clip(0.50 + 0.06 * big + 0.32 * rust, 0.36, 1), np.clip(0.85 - rust * 0.8, 0, 1), 5)


def teja():
    n = 512
    big, mid, fine = fnoise(n, 1.7, 51), fnoise(n, 1.1, 52), fnoise(n, 0.4, 53)
    lich = sm(fnoise(n, 1.3, 54), 1.1, 2.0)
    h = 0.6 + 0.05 * mid + 0.03 * fine + 0.05 * lich
    c = mix(col(30, 31, 38), col(66, 68, 80), np.clip(0.45 + 0.14 * big + 0.1 * mid, 0, 1))
    c = mix(c, col(92, 94, 96) * np.ones((n, n, 1)), lich * 0.45)
    finish("teja", c, h, np.clip(0.6 + 0.08 * mid + .15 * lich, 0.45, 1), np.zeros((n, n)), 5)


def yeso():
    n = 512
    big, mid, fine = fnoise(n, 1.8, 61), fnoise(n, 1.1, 62), fnoise(n, 0.3, 63)
    streak = fnoise(n, 1.4, 64, 1, 6)
    h = 0.6 + 0.05 * mid + 0.03 * fine
    c = mix(col(128, 118, 108), col(190, 181, 168), np.clip(0.6 + 0.13 * big + 0.06 * mid - 0.1 * np.clip(streak, 0, 3), 0, 1))
    finish("yeso", c, h, np.full((n, n), 0.9), np.zeros((n, n)), 4)


globals()[which]()
