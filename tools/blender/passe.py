"""Le passe de combat et les titres : gants du fauve et du roi, caisse des titres, et un objet 3D par finisher et par effet.
Les objets (« Obj... ») sont centrés sur l'origine, environ 2,4 de haut, devant vers +y. Matières A, B, C : couleurs dans Cosmetics."""
import math
from outils import *
from gants import DOIGTS, doublure, manchette, poing
from caisses import CHARNIERES, devant

FACE = Matrix(((-1, 0, 0, 0), (0, 0, 1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))  # une plaque dressée, tournée vers +y
COTE = Matrix(((0, 0, 1, 0), (1, 0, 0, 0), (0, 1, 0, 0), (0, 0, 0, 1)))  # une plaque sur le dos de la main (+x)


def face(m, points, e, x=0, y=0, z=0, tourne=0, biseau=0.05, seg=2):
    plaque(m, points, e, Matrix.Translation((x, y, z)) @ FACE @ pose(rz=tourne), biseau, seg)


def rond(rx, rz, n=24, x=0, z=0):
    return [(x + rx * math.cos(i / n * 2 * math.pi), z + rz * math.sin(i / n * 2 * math.pi)) for i in range(n)]


# ---------------------------------------------------------------- gants

def fauve():
    """La patte du fauve : fourrure en mèches, coussinets et longues griffes courbes."""
    modele("GantFauve", 0.25)
    doublure("Fourrure", 0.95)
    poing("Fourrure", "Fourrure", 0.06)
    boule("Fourrure", 0.62, (0.05, 0, -0.08), (0.98, 1.02, 0.95), 24, 16)
    manchette("Fourrure", 0.24, 0.78, 1.18, 1.06, 0.12)
    for r, (z, n) in enumerate(((0.4, 14), (0.66, 16), (0.92, 18))):  # trois rangs de mèches qui pointent vers le poing
        for i in range(n):
            a = (i + r * 0.5) / n * 2 * math.pi
            c, s = math.cos(a), math.sin(a)
            k = 0.6 / max(abs(c), abs(s)) * (0.93 if abs(abs(c) - abs(s)) < 0.35 else 1)
            m = Matrix.Translation((c * k, s * k, z)) @ pose(rz=math.degrees(a)) @ pose(ry=152 - r * 4)
            tube("Meche" if (i + r) % 3 == 0 else "Fourrure", 0.14, 0.008, 0.42, m @ Matrix.Translation((0, 0, 0.16)), 6)
    for y in DOIGTS:  # doigts ronds, coussinets et griffes
        boule("Fourrure", 0.19, (0.3, y, -0.44), (1.35, 0.78, 0.95), 14, 10)
        boule("Coussin", 0.1, (-0.45, y, -0.42), (1.1, 1, 0.9), 12, 8)
        trait("Griffe", (0.42, y, -0.5), (0.62, y, -0.72), 0.082, 10, 0.066)
        trait("Griffe", (0.612, y, -0.71), (0.6, y, -0.98), 0.066, 10, 0.036)
        trait("Griffe", (0.6, y, -0.975), (0.47, y, -1.16), 0.036, 10, 0.004)
    for i in range(3):  # rayures sur le dos de la main
        s = 0.42 - i * 0.07
        plaque("Raie", [(-s, 0.09), (0, -0.05), (s, 0.09), (0, 0.05)], 0.07, Matrix.Translation((0.665 - i * 0.03, 0, 0.12 + i * 0.2)) @ COTE, 0.012, 1)
    anneau("Bague", 0.67, 0.07, (0, 0, 1.02), 36, 10)
    for i in range(4):
        a = i * math.pi / 2
        pique("Griffe", 0.07, 0.26, (0.7 * math.cos(a), 0.7 * math.sin(a), 1.0, 180, 0, 0), 8)


def roi():
    """Le gantelet du roi du ring : plaques d'or, hermine au poignet, couronne et gros joyau."""
    modele("GantRoi", 0.25)
    doublure("Velours", 0.98)
    poing("Velours")
    for i, y in enumerate(DOIGTS):  # chevalières sur chaque phalange
        boite("Or", (0.62, 0.25, 0.2), (0.2, y, -0.46), 0.07, 3)
        boite("Or", (0.2, 0.25, 0.3), (0.52, y, -0.28), 0.06, 2)
        tube("Joyau" if i % 2 else "Lueur", 0.09, 0.05, 0.1, (0.16, y, -0.6, 180, 0, 0), 6)
        pique("Or", 0.055, 0.17, (0.42, y, -0.54, 180, 20, 0), 8)
    # l'écu sur le dos de la main, avec le joyau
    ecu = [(-0.4, 0.3), (-0.42, -0.05), (-0.24, -0.3), (0, -0.42), (0.24, -0.3), (0.42, -0.05), (0.4, 0.3), (0.2, 0.24), (0, 0.36), (-0.2, 0.24)][::-1]
    plaque("Or", ecu, 0.16, Matrix.Translation((0.6, 0, 0.0)) @ COTE, 0.05, 3)
    plaque("Velours", [(x * 0.78, y * 0.78) for x, y in ecu], 0.19, Matrix.Translation((0.61, 0, 0.0)) @ COTE, 0.02, 1)
    tube("Lueur", 0.2, 0.1, 0.12, (0.74, 0, -0.02, 0, 90, 0), 8)
    anneau("Or", 0.2, 0.04, (0.7, 0, -0.02, 0, 90, 0), 24, 8)
    # l'hermine
    boite("Hermine", (1.42, 1.42, 0.27), (0, 0, 0.36), 0.12, 4)
    for i in range(4):
        for d in (-0.42, 0, 0.42):
            boule("Tache", 0.055, pose(rz=i * 90) @ pose(0.7, d, 0.36 + (0.05 if d else -0.05)), (0.5, 0.7, 1.4), 8, 6)
    # la couronne : le bandeau, huit pointes, les perles et les joyaux
    tube("Or", 0.82, 0.88, 0.3, (0, 0, 0.72), 32, 0.03)
    anneau("Or", 0.83, 0.05, (0, 0, 0.58), 36, 8)
    for i in range(8):
        a = i / 8 * 360
        m = pose(rz=a) @ pose(0.87, 0, 0.84, 0, 9, 0)
        grand = i % 2 == 0
        h = 0.44 if grand else 0.28
        plaque("Or", [(-0.26, 0), (0.26, 0), (0.035, h), (-0.035, h)], 0.08, m @ COTE, 0.02, 1)
        boule("Lueur" if grand else "Or", 0.07 if grand else 0.055, m @ Matrix.Translation((0, 0, h + 0.04)), u=12, v=8)
        boule("Joyau", 0.07, pose(rz=a) @ pose(0.85, 0, 0.73), (0.7, 1, 1.25), 12, 8)


# ---------------------------------------------------------------- la caisse des titres

def titres():
    """Une plaque de star : coffre de théâtre, ampoules tout autour et grosse étoile sur le couvercle."""
    modele("CaisseTitres")
    CHARNIERES["CaisseTitres"] = (0, -1.35, 1.95)
    boite("Corps_Email", (4.3, 2.6, 1.8), (0, 0, 1.02), 0.12, 3)
    boite("Corps_Or", (4.5, 2.8, 0.26), (0, 0, 0.14), 0.06, 2)
    boite("Corps_Or", (4.46, 2.76, 0.16), (0, 0, 1.9), 0.05, 2)
    boite("Corps_Creme", (3.4, 0.12, 0.98), (0, 1.32, 1.02), 0.04, 2)
    for x in (-1.75, 1.75):
        boite("Corps_Or", (0.1, 0.18, 1.16), (x, 1.32, 1.02), 0.03, 2)
    for z in (0.47, 1.57):
        boite("Corps_Or", (3.6, 0.18, 0.1), (0, 1.32, z), 0.03, 2)
    for i in range(9):  # les ampoules du cadre
        for z in (0.47, 1.57):
            boule("Corps_Neon", 0.085, (-1.6 + i * 0.4, 1.44, z), u=12, v=8)
    for s in (-1, 1):
        for z in (0.75, 1.02, 1.29):
            boule("Corps_Neon", 0.085, (s * 1.75, 1.44, z), u=12, v=8)
        for y in (-0.8, 0, 0.8):
            boite("Corps_Or", (0.1, 0.16, 1.5), (s * 2.17, y, 1.02), 0.03, 2)
    for x, r in ((-1.0, 0.2), (0, 0.32), (1.0, 0.2)):  # trois étoiles sur la plaque
        devant("Corps_Email", etoile(r, r * 0.45), 0.1, x, 1.4, 1.02, 0.02)
    boite("Couvercle_Email", (4.3, 2.6, 0.42), (0, 0, 2.2), 0.12, 3, haut=(0.9, 0.86))
    boite("Couvercle_Or", (3.3, 1.7, 0.16), (0, 0, 2.46), 0.05, 2, haut=(0.92, 0.88))
    face("Couvercle_Or", etoile(0.92, 0.42), 0.34, 0, 0, 3.22, 0, 0.08, 3)
    face("Couvercle_Neon", etoile(0.62, 0.28), 0.44, 0, 0, 3.22, 0, 0.04, 2)
    for s in (-1, 1):
        for i in range(3):
            trait("Couvercle_Or", (s * 0.7, 0, 2.5), (s * (1.05 + i * 0.28), 0, 3.3 - i * 0.28), 0.05, 8)
            boule("Couvercle_Neon", 0.1, (s * (1.05 + i * 0.28), 0, 3.3 - i * 0.28), u=12, v=8)


# ---------------------------------------------------------------- un objet par finisher

def pouf():
    modele("ObjPouf")
    for x, y, z, r in ((0, 0, 0, 0.75), (0.7, 0, 0.1, 0.52), (-0.72, 0.05, 0, 0.5), (0.3, 0.1, 0.62, 0.5), (-0.38, 0, 0.58, 0.46), (0.42, 0.25, -0.5, 0.46), (-0.4, 0.2, -0.52, 0.5)):
        boule("A", r, (x, y, z), u=20, v=14)
    for x, z, r in ((1.2, 0.85, 0.2), (-1.2, 0.75, 0.17), (1.15, -0.75, 0.15), (-1.1, -0.85, 0.2)):
        boule("B", r, (x, 0, z), u=14, v=10)


def pieces():
    modele("ObjPieces")
    for i, (x, y) in enumerate(((0, 0), (0.72, 0.3), (-0.7, 0.35))):
        for k in range((5, 3, 2)[i]):
            m = pose(x + 0.04 * (-1) ** k, y, -1.0 + k * 0.2)
            tube("A", 0.46, 0.46, 0.17, m, 28, 0.03)
            anneau("B", 0.4, 0.035, m @ pose(z=0.085), 28, 6)
    m = pose(0.02, 0.1, 0.65, 82, 0, 14)
    tube("A", 0.62, 0.62, 0.17, m, 36, 0.04)
    for s in (-1, 1):
        anneau("B", 0.52, 0.04, m @ pose(z=s * 0.085), 36, 6)
        plaque("B", etoile(0.34, 0.15), 0.08, m @ pose(z=s * 0.085), 0.02, 1)


def artifice():
    modele("ObjArtifice")
    tube("A", 0.34, 0.34, 1.15, (0, 0, -0.1), 24, 0.03)
    tube("B", 0.46, 0.02, 0.62, (0, 0, 0.78), 24)
    for z in (-0.5, -0.1, 0.3):
        anneau("C", 0.345, 0.05, (0, 0, z), 28, 8)
    for i in range(3):
        plaque("B", [(0.3, -0.62), (0.72, -0.95), (0.72, -0.55), (0.3, -0.1)], 0.08, pose(rz=i * 120) @ pose(rx=90), 0.02, 1)
    pique("C", 0.24, 0.55, (0, 0, -0.66, 180, 0, 0), 12)
    for x, z, r in ((0.95, 0.75, 0.26), (-0.95, 0.35, 0.22), (-0.6, 1.05, 0.18), (0.9, -0.1, 0.16)):
        face("C", etoile(r, r * 0.42), 0.1, x, 0, z, 12, 0.02, 1)


ECLAIR = [(-0.1, 1.3), (0.62, 1.3), (0.26, 0.36), (0.74, 0.36), (-0.42, -1.35), (-0.1, -0.16), (-0.6, -0.16)][::-1]


def foudre():
    modele("ObjFoudre")
    face("A", ECLAIR, 0.4, 0, 0, 0, 0, 0.09, 3)
    face("B", [(x * 0.62 + 0.02, y * 0.7) for x, y in ECLAIR], 0.5, 0, 0, 0.02, 0, 0.04, 2)
    for x, z, a, k in ((1.02, 0.5, -24, 0.32), (-0.98, 0.1, 20, 0.28)):
        face("B", [(px * k, py * k) for px, py in ECLAIR], 0.18, x, 0, z, a, 0.03, 1)


def prisme(m, r, h, ou):
    p = ou if isinstance(ou, Matrix) else pose(*ou)
    tube(m, r * 0.8, r, h * 0.7, p @ Matrix.Translation((0, 0, h * 0.35)), 6)
    tube(m, r, 0.004, h * 0.3, p @ Matrix.Translation((0, 0, h * 0.85)), 6)


def glace():
    modele("ObjGlace")
    boule("B", 0.95, (0, 0, -1.02), (1.15, 1.0, 0.26), 20, 10)
    for i, (x, y, r, h, rx, ry) in enumerate(((0, 0, 0.42, 2.3, 0, 0), (0.45, 0.1, 0.3, 1.5, 0, 24), (-0.45, 0.05, 0.32, 1.65, 0, -22), (0.1, 0.45, 0.24, 1.05, -28, 8), (-0.1, -0.42, 0.26, 1.2, 26, -6), (0.72, 0, 0.18, 0.85, 0, 44), (-0.72, 0, 0.18, 0.8, 0, -44))):
        prisme("A" if i % 3 else "C", r, h, (x, y, -1.05, rx, ry, 0))


def trounoir():
    modele("ObjTrouNoir")
    boule("B", 0.72, (0, 0, 0), u=28, v=18)
    for R, r, e in ((1.0, 0.1, 0.35), (1.22, 0.07, 0.3), (0.84, 0.05, 0.5)):
        anneau("A", R, r, (0, 0, 0, 68, 14, 0), 48, 8, (1, 1, e))
    anneau("C", 0.79, 0.045, (0, 0, 0, 0, 0, 0), 44, 8)
    for i in range(7):
        a = i * 2.4
        d = 1.1 + 0.05 * i
        boule("C", 0.05 + 0.02 * (i % 3), pose(rx=68, ry=14) @ pose(d * math.cos(a), d * math.sin(a), 0.12 * (-1) ** i), u=10, v=6)


def meteore():
    modele("ObjMeteore")
    boule("C", 0.72, (0.25, 0, -0.5), (1, 0.95, 0.95), 9, 7)
    for x, y, z, r in ((0.7, 0.35, -0.3, 0.2), (0.1, 0.6, -0.65, 0.24), (0.5, 0.3, -0.98, 0.18), (-0.25, 0.42, -0.35, 0.18)):
        boule("A", r, (x, y, z), u=12, v=8)
    for i, (dx, dy, l, r) in enumerate(((0, 0, 2.2, 0.5), (0.3, 0.1, 1.7, 0.32), (-0.32, 0.05, 1.8, 0.34), (0.05, 0.36, 1.5, 0.28), (0.0, -0.36, 1.5, 0.28))):
        trait("A" if i else "B", (0.2 + dx, dy, -0.35), (-0.45 * l / 1.6 + dx * 1.3, dy * 1.2, -0.35 + l), r, 12, 0.01)


def couronne(z=0.0, k=1.0, a="A", b="B", c="C"):
    tube(a, 0.92 * k, 1.02 * k, 0.55 * k, (0, 0, z - 0.45 * k), 40, 0.04)
    for dz, r in ((-0.7, 0.96), (-0.2, 1.05)):
        anneau(a, r * k, 0.08 * k, (0, 0, z + dz * k), 44, 8)
    for i in range(8):
        t = i * 45
        grand = i % 2 == 0
        h = (0.95 if grand else 0.6) * k
        m = pose(rz=t) @ pose(1.02 * k, 0, z - 0.2 * k, 0, 8, 0)
        plaque(a, [(-0.36 * k, 0), (0.36 * k, 0), (0.05 * k, h), (-0.05 * k, h)], 0.1 * k, m @ COTE, 0.03, 1)
        boule(b if grand else c, (0.15 if grand else 0.11) * k, m @ Matrix.Translation((0, 0, h + 0.08 * k)), u=14, v=10)
        boule(b if i % 2 else c, 0.12 * k, pose(rz=t) @ pose(1.0 * k, 0, z - 0.45 * k), (0.6, 1, 1.2), 12, 8)


def obj_couronne():
    modele("ObjCouronne")
    couronne(0.0, 0.95)


def griffes():
    modele("ObjGriffes")
    for i in range(3):  # trois lacérations en croissant
        x = (i - 1) * 0.72
        k = (0.85, 1.05, 0.85)[i]
        ext = [(0.34 * math.cos(t) - 0.1, 1.2 * math.sin(t)) for t in [(-90 + j * 18) * math.pi / 180 for j in range(11)]]
        inter = [(0.1 * math.cos(t) - 0.1, 1.2 * math.sin(t)) for t in [(90 - j * 18) * math.pi / 180 for j in range(1, 10)]]
        points = [(px * k, pz * k) for px, pz in ext + inter]
        face("A", points, 0.3, x, 0, 0, -18, 0.03, 1)
        face("B", [(px * 0.55 + 0.05, pz * 0.72) for px, pz in points], 0.4, x, 0, 0, -18, 0.015, 1)


def confettis():
    modele("ObjConfettis")
    m = pose(-0.35, 0, -0.45, 0, 32, 0)
    tube("A", 0.12, 0.6, 1.4, m, 28, 0.03)
    anneau("B", 0.6, 0.07, m @ pose(z=0.7), 32, 8)
    for z, r in ((-0.35, 0.26), (0.05, 0.4), (0.4, 0.52)):
        anneau("C", r, 0.045, m @ pose(z=z), 28, 6)
    for i in range(16):
        a = i * 2.39
        d = 0.35 + (i % 5) * 0.2
        p = (0.35 + d * math.cos(a) * 0.62 + (i % 5) * 0.09, 0.45 * math.sin(a * 1.7), 0.45 + (i % 6) * 0.17 + 0.2 * math.sin(a))
        if i % 4 == 0:
            boule("BCA"[i // 4 % 3], 0.09, p, u=10, v=6)
        else:
            boite("ABC"[i % 3], (0.22, 0.14, 0.04), (*p, i * 37, i * 53, i * 71), 0.01, 1)
    for k, m2 in enumerate(("B", "C")):  # serpentins
        s = 1 if k else -1
        pts = [(0.15 + t * 0.12, s * 0.15 + 0.14 * math.cos(t * 1.5), 0.2 + t * 0.12 + 0.14 * math.sin(t * 1.5)) for t in range(9)]
        for p, q in zip(pts, pts[1:]):
            trait(m2, p, q, 0.04, 6)


# ---------------------------------------------------------------- un objet par effet de coup

def menthe():
    modele("ObjMenthe")
    feuille = [(0, -1.0), (0.3, -0.75), (0.42, -0.62), (0.52, -0.3), (0.62, -0.2), (0.58, 0.15), (0.6, 0.28), (0.42, 0.6), (0.36, 0.78), (0, 1.15)]
    pts = feuille + [(-x, y) for x, y in feuille[-2:0:-1]]
    for x, z, a, k in ((0, 0.15, 0, 1.0), (0.68, -0.35, -52, 0.72), (-0.68, -0.35, 52, 0.72)):
        face("A", [(px * k, py * k) for px, py in pts], 0.2, x, 0, z, a, 0.06, 3)
        n = [(-0.045, -0.95), (0.045, -0.95), (0.012, 1.0), (-0.012, 1.0)]
        face("B", [(px * k, py * k) for px, py in n], 0.28, x, 0, z, a, 0.01, 1)
        for i in range(3):
            for s in (-1, 1):
                b = [(0, -0.5 + i * 0.4), (s * 0.4 * (1 - i * 0.2), -0.24 + i * 0.4), (0, -0.42 + i * 0.4)]
                face("B", [(px * k, py * k) for px, py in (b if s > 0 else b[::-1])], 0.26, x, 0, z, a, 0.0, 1)


def bonbon():
    modele("ObjBonbon")
    boule("A", 0.72, (0, 0, 0), u=32, v=20)
    for i in range(6):  # la spirale du sucre
        pts = [(0.735 * math.sin(p) * math.cos(i * math.pi / 3 + p * 0.9), 0.735 * math.cos(p), 0.735 * math.sin(p) * math.sin(i * math.pi / 3 + p * 0.9)) for p in [j / 12 * math.pi for j in range(1, 12)]]
        for a, b in zip(pts, pts[1:]):
            trait("B", a, b, 0.07, 6)
    for s in (-1, 1):
        m = pose(s * 0.66, 0, 0, 0, s * 90, 0)
        tube("B", 0.15, 0.62, 0.62, m @ pose(z=0.3), 9)
        anneau("A", 0.2, 0.07, m @ pose(z=0.02), 20, 8)


def flamme():
    modele("ObjFlamme")
    ext = [(0, -1.1), (0.55, -0.95), (0.85, -0.45), (0.78, 0.05), (0.55, 0.42), (0.5, 0.1), (0.36, 0.55), (0.1, 1.3), (-0.12, 0.72), (-0.4, 0.4), (-0.5, 0.72), (-0.75, 0.2), (-0.86, -0.4), (-0.55, -0.95)]
    face("A", ext, 0.5, 0, 0, 0, 0, 0.14, 4)
    face("B", [(x * 0.62, y * 0.6 - 0.3) for x, y in ext], 0.66, 0, 0, 0, 0, 0.08, 3)
    face("C", [(x * 0.32, y * 0.32 - 0.55) for x, y in ext], 0.78, 0, 0, 0, 0, 0.05, 2)


def flocon():
    modele("ObjFlocon")
    for i in range(6):
        m = pose(ry=i * 60)
        boite("A", (0.17, 0.2, 1.15), m @ pose(z=0.6), 0.05, 2)
        for z, l in ((0.55, 0.46), (0.88, 0.32)):
            for s in (-1, 1):
                boite("A", (0.12, 0.16, l), m @ pose(z=z) @ pose(ry=s * 55) @ pose(z=l / 2), 0.04, 2)
        boule("B", 0.12, m @ pose(z=1.2), u=12, v=8)
    tube("B", 0.3, 0.3, 0.32, (0, 0, 0, 90, 0, 0), 6, 0.05)


def plasma():
    modele("ObjPlasma")
    boule("B", 0.5, (0, 0, 0), u=24, v=16)
    for i in range(3):
        anneau("A", 1.08, 0.06, (0, 0, 0, 90 + i * 8, i * 60 + 15, 0), 48, 8, (1, 0.45, 1))
        a = i * 2.1
        boule("C", 0.15, pose(rx=90 + i * 8, ry=i * 60 + 15) @ pose(1.08 * math.cos(a), 0.486 * math.sin(a), 0), u=14, v=10)
    for i in range(10):
        a, b = i * 2.4, math.asin(-0.9 + 1.8 * i / 9)
        d = Vector((math.cos(a) * math.cos(b), math.sin(a) * math.cos(b), math.sin(b)))
        trait("A", d * 0.42, d * 0.82, 0.09, 6, 0.004)


def obj_etoile():
    modele("ObjEtoile")
    face("A", etoile(1.1, 0.5), 0.46, 0, 0, 0, 0, 0.14, 4)
    face("B", etoile(0.68, 0.31), 0.58, 0, 0, 0, 0, 0.06, 2)
    for x, z, r in ((1.05, 0.95, 0.24), (-1.1, 0.8, 0.18), (0.98, -0.85, 0.2), (-1.0, -0.7, 0.26)):
        face("B", etoile(r, r * 0.3, 4), 0.12, x, 0, z, 0, 0.015, 1)


def arc():
    modele("ObjArc")
    for i in range(5):
        r = 1.145 - i * 0.16
        for j in range(24):
            t = (j + 0.5) / 24 * math.pi
            boite("Bande" + "12345"[i], (0.158, 0.42, (r + 0.08) * math.pi / 24 * 1.02), pose(r * math.cos(t), 0, -0.45 + r * math.sin(t), 0, -math.degrees(t), 0), 0, 1)
    for s in (-1, 1):
        for dx, dz, r in ((0, 0, 0.36), (0.3, -0.06, 0.27), (-0.3, -0.06, 0.27), (0.08, 0.2, 0.26)):
            boule("B", r, (s * 0.9 + dx, 0.02, -0.55 + dz), u=16, v=10)


def blason():
    """Effet « Sang bleu » du passe : un écu avec une petite couronne."""
    modele("ObjBlason")
    demi = [(0, -1.15), (0.42, -0.85), (0.78, -0.35), (0.86, 0.45), (0.45, 0.36), (0, 0.55)]
    pts = demi + [(-x, y) for x, y in demi[-2:0:-1]]
    face("A", pts, 0.32, 0, 0, -0.1, 0, 0.08, 3)
    face("B", [(x * 0.78, y * 0.78 - 0.04) for x, y in pts], 0.42, 0, 0, -0.1, 0, 0.03, 2)
    face("A", etoile(0.42, 0.18, 4), 0.54, 0, 0, -0.3, 0, 0.03, 2)
    for i in (-1, 0, 1):
        face("A", [(-0.2, 0), (0.2, 0), (0.0, 0.5 if i == 0 else 0.38)], 0.2, i * 0.34, 0, 0.62, -i * 8, 0.03, 1)
        boule("B", 0.1, (i * 0.4, 0, 1.18 if i == 0 else 1.03), u=12, v=8)
    boite("A", (1.1, 0.26, 0.16), (0, 0, 0.62), 0.04, 2)


def patte():
    """Effet « Instinct » du passe : l'empreinte du fauve."""
    modele("ObjPatte")
    face("A", [(0, -0.95), (0.4, -1.0), (0.78, -0.75), (0.72, -0.3), (0.4, 0.05), (0, 0.18), (-0.4, 0.05), (-0.72, -0.3), (-0.78, -0.75), (-0.4, -1.0)], 0.4, 0, 0, 0, 0, 0.14, 4)
    for x, z, a in ((-0.85, 0.2, 24), (-0.32, 0.66, 8), (0.32, 0.66, -8), (0.85, 0.2, -24)):
        face("A", rond(0.24, 0.34, 18), 0.36, x, 0, z, a, 0.1, 3)
        r = math.radians(a)
        pique("B", 0.12, 0.42, (x - math.sin(r) * 0.36, 0, z + math.cos(r) * 0.36, 0, -a, 0), 10)


def titre():
    """La plaque d'un titre : le texte est écrit dessus par le jeu, sur la partie « Ecran »."""
    modele("ObjTitre")
    boite("Ecran", (3.3, 0.14, 0.86), (0, 0, 0), 0.03, 1)
    for z in (-0.52, 0.52):
        boite("A", (3.6, 0.26, 0.13), (0, 0, z), 0.04, 2)
    for x in (-1.75, 1.75):
        boite("A", (0.13, 0.26, 1.16), (x, 0, 0), 0.04, 2)
        face("B", etoile(0.3, 0.13), 0.36, x, 0, 0, 0, 0.03, 2)
    face("A", etoile(0.42, 0.19), 0.3, 0, 0, 0.82, 0, 0.05, 2)
    for s in (-1, 1):
        for i in range(3):
            face("B", [(-0.09, 0), (0.09, 0), (0.0, 0.42 - i * 0.08)], 0.12, s * (0.52 + i * 0.3), 0, 0.58, -s * (16 + i * 12), 0.015, 1)
    boite("A", (0.5, 0.4, 0.3), (0, 0, -0.72), 0.05, 2)
    tube("A", 0.75, 0.6, 0.16, (0, 0, -0.94), 32, 0.04)


TOUS = (
    fauve, roi, titres, pouf, pieces, artifice, foudre, glace, trounoir, meteore, obj_couronne, griffes, confettis,
    menthe, bonbon, flamme, flocon, plasma, obj_etoile, arc, blason, patte, titre,
)
