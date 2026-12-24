"""Le pack des bêta-testeurs (gants, effet, finisher) et les objets des nouveaux finishers : requin, soucoupe, tornade, poing."""
import math
import random
import bmesh
from outils import *
from outils import _objet
from gants import DOIGTS, doublure, manchette, poing
from passe import COTE, face


def gant_beta():
    """Un gant pas fini : la coque se défait en pixels, avec un ruban de chantier et la lettre bêta."""
    modele("GantBeta", 0.25)
    doublure("Coque", 0.95)
    poing("Coque")
    manchette("Coque", 0.22, 0.92, 1.16, 1.03)
    hasard = random.Random(7)
    for i, y in enumerate(DOIGTS):
        boite("Plaque", (0.56, 0.235, 0.2), (0.22, y, -0.47), 0.04, 2, haut=(0.92, 0.92))
        boite("Neon", (0.36, 0.07, 0.05), (0.24, y, -0.585), 0.01, 1)
        boite("Plaque", (0.14, 0.22, 0.24), (-0.6, y, -0.2), 0.03, 2)
        # les phalanges partent en cubes
        for k in range(3):
            t = 0.17 - k * 0.04
            boite("Pixel" if (i + k) % 2 else "Neon", (t, t, t), (0.06 + 0.17 * k + hasard.uniform(-0.05, 0.05), y + hasard.uniform(-0.05, 0.05), -0.7 - k * 0.17), 0.008, 1)
    # plaque du dos et lettre
    dos = [(-0.46, -0.32), (0.46, -0.32), (0.54, -0.2), (0.54, 0.24), (0.42, 0.36), (-0.42, 0.36), (-0.54, 0.24), (-0.54, -0.2)]
    plaque("Plaque", dos, 0.12, Matrix.Translation((0.59, 0, 0.0)) @ COTE, 0.03, 2)
    # lettre lue avec le poing en haut : droite = -y, haut = -z
    def lettre(u, v, l, h):
        boite("Signe", (0.07, l, h), (0.67, -u, -v), 0.012, 1)
    lettre(-0.13, -0.06, 0.09, 0.56)
    for v, l in ((0.2, 0.2), (0.02, 0.2), (-0.18, 0.22)):
        lettre(0.0, v, l, 0.08)
    lettre(0.12, 0.11, 0.08, 0.13)
    lettre(0.14, -0.08, 0.08, 0.14)
    # circuits sur les côtés
    for s in (-1, 1):
        for a, b in (((-0.4, 0.05), (-0.1, 0.05)), ((-0.1, 0.05), (0.05, -0.12)), ((0.05, -0.12), (0.36, -0.12))):
            trait("Neon", (a[0], s * 0.585, a[1]), (b[0], s * 0.585, b[1]), 0.026, 6)
        boule("Pixel", 0.06, (0.36, s * 0.585, -0.12), u=10, v=6)
    # ruban de chantier : carreaux jaunes et noirs penchés
    boite("Coque", (1.25, 1.25, 0.2), (0, 0, 0.42), 0.03, 2)
    para = [(-0.12, -0.095), (0.02, -0.095), (0.12, 0.095), (-0.02, 0.095)]
    for i in range(5):
        d = (i - 2) * 0.24
        for tour in range(4):
            plaque("Ruban", para, 0.05, pose(rz=90 * tour) @ Matrix.Translation((0.625, d, 0.42)) @ COTE, 0.006, 1)
    boite("Neon", (1.2, 1.2, 0.05), (0, 0, 0.58), 0.015, 1)
    # le haut du poignet se défait
    for i in range(34):
        a = i * 2.399
        c, s = math.cos(a), math.sin(a)
        k = 0.6 / max(abs(c), abs(s))
        h = hasard.random()
        t = 0.2 - 0.12 * h
        boite(("Coque", "Plaque", "Pixel", "Neon")[i % 4], (t, t, t), (c * k * (1 + 0.1 * h), s * k * (1 + 0.1 * h), 0.74 + 0.52 * h), 0.008, 1)


INVADER = ("..#.....#..", "...#...#...", "..#######..", ".##o###o##.", "###########", "#.#######.#", "#.#.....#.#", "...##.##...")


def bug():
    modele("ObjBug")
    c = 0.2
    for j, ligne in enumerate(INVADER):
        for i, s in enumerate(ligne):
            if s == ".":
                continue
            x, z = (i - 5) * c, (3.5 - j) * c
            boite("B" if s == "o" else "A", (c * 0.98, 0.42 if s == "o" else 0.34, c * 0.98), (x, 0, z), 0.012, 1)
            if (i * 7 + j * 3) % 5 == 0:  # l'image décalée d'un écran en panne
                boite("C", (c * 0.9, 0.1, c * 0.9), (x + 0.16, -0.24, z + 0.07), 0.01, 1)
    for x, z, t in ((-1.3, 0.5, 0.13), (1.32, -0.55, 0.15), (1.25, 0.72, 0.1), (-1.2, -0.8, 0.1)):
        boite("C", (t, t, t), (x, 0.1, z), 0.01, 1)


def pixel():
    modele("ObjPixel")
    boite("C", (0.5, 0.5, 0.5), (0, 0, 0, 20, 0, 45), 0.02, 1)
    for i in range(10):
        a = i / 10 * 2 * math.pi
        long = 1 if i % 2 == 0 else 0.72
        for k in range(3):
            t = (0.36 - 0.1 * k) * (1 if i % 2 == 0 else 0.8)
            d = (0.5 + 0.32 * k) * long
            boite("A" if (i + k) % 2 else "B", (t, t, t), (d * math.cos(a), 0.12 * (k % 2), d * math.sin(a)), 0.015, 1)


def _demi(matiere, r, etire, dessus, ou=(0, 0, 0), u=28, v=20):
    """Une moitié de boule pleine : la mâchoire du haut (y > 0) ou du bas."""
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=u, v_segments=v, radius=r)
    for s in bm.verts:
        s.co = Vector((s.co.x * etire[0], s.co.y * etire[1], s.co.z * etire[2]))
    n = (0, -1, 0) if dessus else (0, 1, 0)
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, 0), plane_no=n, clear_outer=True)
    bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary])
    return _objet(bm, matiere, ou if isinstance(ou, Matrix) else pose(*ou))


def requin():
    """Il sort du sol la gueule ouverte vers le ciel. La queue est en bas, le dos vers +y."""
    modele("ObjRequin")
    boule("A", 0.62, (0, 0, -0.55), (1, 1, 1.75), 28, 20)
    boule("B", 0.6, (0, -0.1, -0.5), (0.92, 0.95, 1.7), 28, 20)
    for haut, angle in ((True, -27), (False, 27)):
        m = pose(0, 0, 0.12) @ pose(rx=angle)
        # la tête : une demi-boule allongée vers le haut
        _demi("A" if haut else "B", 0.6, (1, 0.8 if haut else 0.62, 1.75), haut, m @ Matrix.Translation((0, 0, 0.12)))
        signe = 1 if haut else -1
        boule("Gueule", 0.5, m @ Matrix.Translation((0, -0.012 * signe, 0.2)), (1, 0.06, 1.72), 24, 12)
        for rang, (rx, rz, n, h) in enumerate(((0.53, 0.93, 15, 0.24), (0.44, 0.8, 12, 0.16))):
            for i in range(n):
                a = math.radians(-8 + 196 * i / (n - 1))
                pique("Dent", 0.065, h, m @ Matrix.Translation((rx * math.cos(a), 0, 0.12 + rz * math.sin(a))) @ pose(rx=90 * signe), 6)
        if haut:
            for s in (-1, 1):
                boule("Oeil", 0.1, m @ Matrix.Translation((s * 0.46, 0.27, 0.42)), u=14, v=10)
                boule("Dent", 0.035, m @ Matrix.Translation((s * 0.54, 0.31, 0.47)), u=8, v=6)
                boite("A", (0.26, 0.1, 0.1), m @ Matrix.Translation((s * 0.42, 0.36, 0.5)) @ pose(ry=s * 35), 0.03, 2)
    # aileron, nageoires, ouïes, queue
    aileron = [(0, -0.42), (0.62, -0.62), (0.5, -0.35), (0, 0.4)]
    plaque("A", aileron, 0.12, Matrix.Translation((0, 0.5, -0.55)) @ COTE, 0.04, 2)
    for s in (-1, 1):
        nage = [(0, -0.24), (0.8, -0.62), (0.62, -0.28), (0, 0.24)]
        pts = nage if s > 0 else [(-x, y) for x, y in reversed(nage)]
        plaque("A", pts, 0.11, Matrix.Translation((s * 0.45, 0, -0.4)) @ pose(rx=90), 0.04, 2)
        for k in range(3):
            boite("Oeil", (0.03, 0.03, 0.3), (s * 0.6, 0.1 - k * 0.11, -0.12, 0, s * -4, 0), 0.01, 1)
    trait("A", (0, 0, -1.35), (0, 0.08, -1.95), 0.3, 16, 0.12)
    for s in (-1, 1):
        plaque("A", [(-0.1, 0), (0.1, 0), (0.62 * s + 0.0, -0.55), (0.36 * s, -0.12)][::s], 0.1, Matrix.Translation((0, 0.08, -1.85)) @ pose(rx=90), 0.03, 2)


def ovni():
    modele("ObjOvni")
    tube("A", 0.55, 1.25, 0.26, (0, 0, -0.12), 44, 0.04)
    tube("A", 1.25, 0.5, 0.3, (0, 0, 0.16), 44, 0.04)
    anneau("A", 1.24, 0.07, (0, 0, 0.01), 44, 8)
    boule("C", 0.55, (0, 0, 0.28), (1, 1, 0.95), 28, 16)
    boule("B", 0.2, (0, 0, 0.38), (0.9, 0.9, 1.2), 14, 10)  # le pilote
    for i in range(12):
        a = i / 12 * 2 * math.pi
        boule("B", 0.095, (0.98 * math.cos(a), 0.98 * math.sin(a), 0.17), u=12, v=8)
    tube("B", 0.42, 0.5, 0.08, (0, 0, -0.28), 32, 0.02)
    for i in range(3):
        a = i / 3 * 2 * math.pi + 0.5
        trait("A", (0.62 * math.cos(a), 0.62 * math.sin(a), -0.2), (0.85 * math.cos(a), 0.85 * math.sin(a), -0.62), 0.05, 8)
        boule("A", 0.09, (0.85 * math.cos(a), 0.85 * math.sin(a), -0.64), u=10, v=6)
    trait("A", (0, 0, 0.78), (0, 0, 1.06), 0.03, 6)
    boule("B", 0.09, (0, 0, 1.1), u=10, v=8)


def tornade():
    modele("ObjTornade")
    for i in range(9):
        t = i / 8
        R = 0.12 + 0.95 * t ** 1.25
        anneau("A" if i % 2 else "B", R, 0.075 + 0.07 * t, (0.13 * math.sin(t * 7), 0.1 * math.cos(t * 6), -1.15 + 2.2 * t, 8 * math.sin(i), 7 * math.cos(i * 1.7), 0), 36, 8, (1, 1, 1.25))
    for i in range(7):
        a = i * 2.4
        boite("B", (0.13, 0.13, 0.13), (1.15 * math.cos(a), 1.0 * math.sin(a), -0.7 + i * 0.25, 20 * i, 30, 10), 0.02, 1)


def obj_poing():
    """Le poing divin, qui frappe vers le bas."""
    modele("ObjPoing")
    poing("A")
    manchette("A", 0.22, 0.72, 1.16, 1.05)
    for y in DOIGTS:
        boite("B", (0.6, 0.23, 0.12), (0.2, y, -0.52), 0.05, 3)
    for z, l in ((0.3, 1.24), (0.74, 1.32)):
        boite("B", (l, l, 0.11), (0, 0, z), 0.045, 3)
    plaque("C", etoile(0.3, 0.13, 4), 0.1, (0.61, 0, 0.02, 0, 90, 0), 0.02, 2)
    anneau("C", 1.02, 0.05, (0, 0, 0.62), 44, 8)
    plume = [(-0.07, 0), (0.07, 0), (0.095, 0.4), (0.05, 0.68), (-0.015, 0.8), (-0.075, 0.5)]
    for s in (-1, 1):
        for i in range(5):
            m = Matrix.Translation((0.1 - i * 0.03, s * 0.62, 0.52)) @ pose(rx=-s * (18 + i * 19)) @ COTE
            plaque("B", [(x * 1.5, y * (1.35 - i * 0.13)) for x, y in plume], 0.06, m, 0.018, 1)


TOUS = (gant_beta, bug, pixel, requin, ovni, tornade, obj_poing)

if __name__ == "__main__":
    pass
