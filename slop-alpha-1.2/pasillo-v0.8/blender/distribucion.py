# Dónde va cada pieza (X relativo al centro del pasillo, Y, Z del mundo). Lo usan la vista previa de Blender y Roblox.
# Medidas fijas del juego: pasillo de 90 de ancho, muros de 60, empieza en Z=-120 y la zona 1 acaba en Z=-340.
# La montura ocupa |X| < 40 por debajo de Y=20: ahí no se coloca nada que sobresalga del suelo.
# El borde de montarse (Z=-114, |X| < 18) y la cámara de montarse (X hasta 29, Z de -95 a -127) quedan libres.
Z0, Z1 = -120, -340
MUROS = [Z0 - 10 - 20 * i for i in range(11)]
CALIDO, FRIO, VIOLETA, ROJO = (255, 176, 104), (150, 180, 255), (150, 92, 255), (214, 66, 66)


def generar():
    L = []

    def put(p, x, y, z, ry=0, **k):
        L.append(dict(p=p, x=round(x, 3), y=round(y, 3), z=round(z, 3), ry=ry, **k))
    # --- Zona 1: entrada
    put("GranPuerta", 0, 0, -117)
    put("Emblema", 0, 39, -115.4)
    for s in (-1, 1):
        put("FarolColgante", s * 34, 31.6, -116)
        put("FarolColgante", s * 22, 31.6, -116)
    put("CartelSlop", 0, 24, -113.6)
    # --- Zona 3: preparación (a los lados del borde, sin tapar a quien se monta)
    for s in (-1, 1):
        put("SoporteArmas", s * 41.7, 0, -131, -s * 90, s=.9)
        put("PosteGolpeo", s * 41.9, 0, -150.5, 180 if s < 0 else 0, s=.8)
        put("CartelPrepara", s * 41.9, 27, -125, -s * 90)
    put("Sello", 0, .22, -140, 0, rx=-90, s=.8, g=1)
    # --- Zona 2: pasillo principal
    for i, z in enumerate(MUROS):
        for s in (-1, 1):
            r = 0 if s < 0 else 180
            put("ModuloMuro", s * 45, 0, z, r)
            put("ModuloAlto", s * 45, 22, z, r)
            put("Conducto", s * 43.65, 18.2, z, r)
            put("SueloLateral", s * 32, .05, z)
            put("TechoLateral", s * 45, 57, z, r)
        put("SueloCentral", 0, .05, z)
        put("TechoCentral", 0, 57, z)
    for i in range(12):
        z = Z0 - 1.2 - i * 19.75
        for s in (-1, 1):
            put("Columna", s * 42.9, 0, z)
        if i % 2 == 0 or i == 11:
            put("VigaTecho", 0, 54.5, z)
        if i % 2 == 0 and i > 0:
            for s in (-1, 1):
                put("FarolColgante", s * 30, 51, z, s=1.35)
    for i, z in enumerate(MUROS[1:10]):  # pergaminos y talismanes alternos en las celosías
        for s in (-1, 1):
            r = -s * 90
            if i % 2 == 0:
                put("Pergamino%d" % (1 if (i // 2 + (s > 0)) % 2 == 0 else 2), s * 43.75, 15, z - 5, r)
            else:
                for k in range(3):
                    put("Talisman%d" % ((i + k) % 4 + 1), s * 43.7, 10.4 + (k % 2) * .7, z + 3.4 + k * 1.7, r)
    for s in (-1, 1):
        for z in (-160.7, -239.7):
            put("Cadena", s * 39.4, 52, z); put("Cadena", s * 35.5, 52, z)
        for z in (-200.5, -279.5):
            put("Emblema", s * 43.9, 14.6, z - 10, -s * 90, s=.8)
        put("Cristal", s * 41.8, 0, -250.5, 20); put("Cristal", s * 41.8, 0, -290.4, 70, s=1.15)
    put("Sello", 0, .22, -232, 0, rx=-90, s=1.25, g=1)
    # --- Zona 4: transición, los marcos se juntan según te acercas a la salida
    for z in (-298, -312, -323.5, -332.5):
        put("MarcoEnergia", 0, 0, z)
    put("CartelSalida", 0, 37.6, -296)
    for z in (-305, -328):
        put("Sello", 0, .22, z, 0, rx=-90, s=1.0, g=1)
    return L


def luces():
    """(posición, color, alcance, brillo). Pocas y sin sombras: cálidas al principio, frías y violetas al final."""
    R = []
    for s in (-1, 1):
        R += [((s * 33, 12, -138), CALIDO, 24, .7), ((s * 28, 24, -114), CALIDO, 26, .8)]
    R.append(((0, 36, -110), VIOLETA, 24, 1.0))
    for i in range(2, 11, 2):
        z = Z0 - 1.2 - i * 19.75
        for s in (-1, 1):
            R.append(((s * 27, 25, z), CALIDO if i < 8 else FRIO, 56, 1.0 if i < 8 else 1.2))
    for z in (-150, -190, -232, -270):
        R.append(((0, 46, z), FRIO, 52, .6))
    R += [((0, 4, -232), VIOLETA, 24, .8), ((0, 20, -305), VIOLETA, 40, 1.3), ((0, 20, -328), FRIO, 46, 1.9)]
    return R
