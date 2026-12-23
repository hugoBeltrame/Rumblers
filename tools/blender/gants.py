"""Les gants (main droite). La main de Roblox est un bloc de 1 x 1 x 0,3 centré sur l'origine, le bras monte vers +z.
Les phalanges sont en bas (−z), le dos de la main vers +x, le pouce devant (+y).
Chaque gant est coupé au poignet (coupe) : les pièces au-dessus s'appellent « Poignet_... » et suivent l'avant-bras,
sinon la peau traverse dès que le poignet se plie."""
import math
from outils import *

DOIGTS = (-0.405, -0.135, 0.135, 0.405)
BAS = pose(0, 0, 0, rx=180)  # pointe vers le bas


def poing(matiere, doigts=None, g=0.0, dos=True):
    """La forme commune : paume, quatre doigts repliés et pouce. g : épaisseur en plus."""
    boite(matiere, (1.12 + g, 1.14 + g, 0.62), (0, 0, 0.02), 0.13, 4)
    d = doigts or matiere
    for i, y in enumerate(DOIGTS):
        long = (0.0, 0.03, 0.02, -0.03)[3 - i]
        boite(d, (1.02 + g, 0.275, 0.36), (-0.02, y, -0.33 - long), 0.11, 4)
        boite(d, (0.2, 0.26, 0.42), (-0.56 - g / 2, y, -0.16), 0.08, 3)
    boite(d, (0.36, 0.24, 0.62), (-0.2, 0.62 + g / 2, -0.12, 0, 18, 0), 0.1, 4)
    boite(d, (0.32, 0.26, 0.3), (-0.34, 0.63 + g / 2, -0.36, 0, 50, 0), 0.1, 4)


def manchette(matiere, bas=0.28, haut=0.78, l=1.2, evase=1.0, biseau=0.07):
    boite(matiere, (l, l, haut - bas), (0, 0, (bas + haut) / 2), biseau, 3, haut=(evase, evase))


def doublure(matiere, haut, l=1.11):
    """Un étui fermé autour de l'avant-bras, sous le reste du poignet : la peau ne peut pas dépasser."""
    boite("Poignet_" + matiere, (l, l, haut - 0.08), (0, 0, (haut + 0.08) / 2), 0.05, 3)


def laiton():
    """Poing américain sur des bandages."""
    modele("GantLaiton", 0.19)
    doublure("Tissu", 0.84)
    poing("Tissu")
    for i in range(6):  # les bandes, un peu de travers
        z = 0.2 + i * 0.12
        boite("Tissu", (1.13 + 0.02 * (i % 2), 1.13 + 0.02 * (i % 2), 0.13), (0, 0, z, 2.5 * (-1) ** i, 3 * (-1) ** i, 0), 0.04, 2)
    for i in range(2):
        boite("Bande", (1.17, 1.17, 0.09), (0, 0, 0.34 + i * 0.34, 4, -5, 0), 0.03, 2)
    # quatre anneaux fondus dans une barre, au ras des phalanges
    for y in DOIGTS:
        anneau("Metal", 0.175, 0.062, (0.36, y, -0.5, 0, 0, 0), 22, 8, etire=(1, 0.86, 1.5))
        boite("Metal", (0.5, 0.21, 0.13), (0.1, y, -0.58), 0.05, 3)
        boule("Metal", 0.1, (0.1, y, -0.63), (1.7, 0.95, 0.8), 14, 8)
    boite("Metal", (0.2, 1.12, 0.17), (0.1, 0, -0.53), 0.06, 3)
    boite("Metal", (0.17, 1.02, 0.17), (0.62, 0, -0.3), 0.06, 3)
    for y in (-0.42, 0.42):
        boite("Metal", (0.3, 0.13, 0.13), (0.5, y, -0.43, 0, 40, 0), 0.04, 2)
    boite("Metal", (0.07, 0.62, 0.34), (0.6, 0, 0.02), 0.03, 2)
    plaque("Gemme", etoile(0.13, 0.06), 0.05, (0.655, 0, 0.02, 0, 90, 0), 0.01, 1)
    for y in DOIGTS:
        pique("Pointes", 0.085, 0.26, (0.1, y, -0.66, 180, 0, 0), 10)


def tactique():
    """Gants de combat façon jeu de tir : coque aux phalanges, coutures, et trois motifs au choix."""
    modele("GantTactique", 0.25)
    doublure("Tissu", 0.84)
    poing("Tissu", "Doigts")
    manchette("Tissu", 0.22, 0.86, 1.15)
    boite("Doigts", (1.2, 1.2, 0.2), (0, 0, 0.5), 0.05, 3)
    boite("Coque", (0.12, 0.46, 0.17), (0.6, 0, 0.5), 0.04, 2)
    # la coque des phalanges
    boite("Coque", (0.5, 1.08, 0.14), (0.28, 0, -0.5, 0, -12, 0), 0.06, 3)
    for y in DOIGTS:
        boite("Coque", (0.4, 0.21, 0.13), (0.24, y, -0.57, 0, -8, 0), 0.05, 3)
    for y in (-0.3, 0, 0.3):
        boite("Coque", (0.08, 0.2, 0.26), (0.6, y, -0.25, 0, 6, 0), 0.035, 2)
    for z in (0.28, 0.72):
        boite("Coque", (1.175, 1.175, 0.035), (0, 0, z), 0.01, 1)
    # motifs, en léger relief sur le dos de la main et le dessus du poignet
    def au_dos(points, y=0, z=0, m="MotifA", e=0.05):
        plaque(m, points, e, Matrix.Translation((0.575, y, z)) @ Matrix(((0, 0, 1, 0), (1, 0, 0, 0), (0, 1, 0, 0), (0, 0, 0, 1))), 0.012, 1)
        plaque(m, points, e, Matrix.Translation((0, 0.582, z)) @ Matrix(((-1, 0, 0, 0), (0, 0, 1, 0), (0, 1, 0, 0), (0, 0, 0, 1))), 0.012, 1)
    eclair = [(-0.05, 0.42), (0.2, 0.42), (0.08, 0.14), (0.26, 0.14), (-0.14, -0.3), (-0.02, 0.02), (-0.2, 0.02)]
    au_dos([(x * 0.75, y * 0.75) for x, y in eclair], 0, 0.02, "MotifA")
    for i in range(4):  # griffures de tigre
        s = 1 if i % 2 else -1
        au_dos([(s * 0.5, 0.05), (s * 0.5, -0.07), (s * 0.02, 0.0)][::s], 0, 0.42 - i * 0.17, "MotifB")
    for r in range(4):  # nid d'abeille
        for c in range(4 - r % 2):
            au_dos(polygone(0.105, 6, 30), 0, 0, "MotifC") if False else plaque(
                "MotifC", polygone(0.105, 6, 30), 0.05,
                Matrix.Translation((0.575, (c - (3 - r % 2) / 2) * 0.23, 0.42 - r * 0.2)) @ Matrix(((0, 0, 1, 0), (1, 0, 0, 0), (0, 1, 0, 0), (0, 0, 0, 1))), 0.012, 1)
            plaque(
                "MotifC", polygone(0.105, 6, 30), 0.05,
                Matrix.Translation(((c - (3 - r % 2) / 2) * 0.23, 0.582, 0.42 - r * 0.2)) @ Matrix(((-1, 0, 0, 0), (0, 0, 1, 0), (0, 1, 0, 0), (0, 0, 0, 1))), 0.012, 1)


def punk():
    """Mitaine en cuir cloutée, pleine de piques."""
    modele("GantPunk", 0.31)
    doublure("Cuir", 0.93)
    poing("Cuir", "Peau")
    boite("Cuir", (1.18, 1.2, 0.5), (0, 0, 0.1), 0.1, 3)
    manchette("Cuir", 0.3, 0.95, 1.17)
    for z in (0.44, 0.76):
        boite("Sangle", (1.25, 1.25, 0.17), (0, 0, z), 0.04, 2)
        # boucle
        for dy in (-0.14, 0.14):
            boite("Metal", (0.06, 0.05, 0.24), (0.64, dy, z), 0.02, 2)
        for dz in (-0.1, 0.1):
            boite("Metal", (0.06, 0.32, 0.05), (0.64, 0, z + dz), 0.02, 2)
    # piques sur les phalanges et le dos, clous sur les sangles
    for y in DOIGTS:
        tube("Metal", 0.12, 0.1, 0.06, (0.18, y, -0.53), 12)
        pique("Metal", 0.095, 0.36, (0.18, y, -0.55, 180, 0, 0), 12)
    for y in (-0.3, 0, 0.3):
        pique("Metal", 0.085, 0.27, (0.57, y, 0.06, 0, 90, 0), 12)
    for z in (0.44, 0.76):
        for a in range(3):
            for s, (x, y, rx, ry) in enumerate(((0, 0.62, -90, 0), (-0.62, 0, 0, -90), (0, -0.62, 90, 0))):
                d = (a - 1) * 0.36
                pique("Metal", 0.075, 0.2, (x or d, y or d, z, rx, ry, 0), 10)
        for d in (-0.4, 0.4):
            pique("Metal", 0.075, 0.2, (0.62, d, z, 0, 90, 0), 10)
    # une petite chaîne
    for i in range(7):
        t = i / 6
        anneau("Metal", 0.065, 0.02, (0.68, -0.42 + t * 0.84, 0.3 - 0.13 * math.sin(t * math.pi), 90 * (i % 2), 90, 0), 12, 6, (1, 1.4, 1))


def cyber():
    """Gantelet de robot : plaques, articulations et lignes de lumière."""
    modele("GantCyber", 0.25)
    doublure("Joint", 0.97, 1.1)
    boite("Joint", (1.06, 1.08, 0.6), (0, 0, 0.02), 0.08, 2)
    for i, y in enumerate(DOIGTS):
        boite("Joint", (0.96, 0.21, 0.3), (-0.02, y, -0.33), 0.05, 2)
        boite("Plaque", (0.56, 0.25, 0.24), (0.24, y, -0.43), 0.05, 2, haut=(0.9, 0.9))
        boite("Plaque", (0.22, 0.24, 0.3), (-0.54, y, -0.2), 0.05, 2)
        boite("Neon", (0.34, 0.07, 0.05), (0.26, y, -0.56), 0.015, 1)
    boite("Plaque", (0.36, 0.22, 0.56), (-0.18, 0.62, -0.12, 0, 18, 0), 0.06, 2)
    dos = [(-0.5, -0.24), (0.5, -0.24), (0.56, 0.0), (0.34, 0.34), (-0.34, 0.34), (-0.56, 0.0)]
    plaque("Plaque", dos, 0.16, Matrix.Translation((0.6, 0, 0.02)) @ Matrix(((0, 0, 1, 0), (1, 0, 0, 0), (0, 1, 0, 0), (0, 0, 0, 1))), 0.05, 2)
    tube("Joint", 0.2, 0.2, 0.1, (0.67, 0, 0.05, 0, 90, 0), 24, 0.02)
    tube("Neon", 0.14, 0.14, 0.14, (0.67, 0, 0.05, 0, 90, 0), 24, 0.02)
    anneau("Plaque", 0.21, 0.035, (0.71, 0, 0.05, 0, 90, 0), 24, 8)
    for z, l in ((0.46, 1.24), (0.86, 1.3)):
        boite("Plaque", (l, l, 0.27), (0, 0, z), 0.08, 3, haut=(1.04, 1.04))
    boite("Neon", (1.12, 1.12, 0.07), (0, 0, 0.655), 0.02, 1)
    for s in (-1, 1):
        trait("Joint", (0.62, s * 0.4, 0.22), (0.68, s * 0.4, 0.85), 0.055, 12)
        # ailerons
        boite("Plaque", (0.5, 0.07, 0.4), (0.3, s * 0.68, 0.86, 0, -25, 0), 0.025, 2, haut=(0.4, 1), decale=(0.12, 0))


def boxe():
    """Gant de boxe rebondi."""
    modele("GantBoxe", 0.25)
    doublure("Manche", 0.88)
    boule("Cuir", 0.76, (0.02, 0, -0.14), (0.96, 0.94, 0.84), 32, 20)
    boite("Cuir", (1.24, 1.26, 0.62), (0, 0, 0.02), 0.28, 6)
    boule("Cuir", 0.3, (-0.3, 0.62, -0.02), (0.95, 0.8, 1.35), 20, 14)
    boite("Bord", (1.22, 1.22, 0.1), (0, 0, 0.33), 0.045, 3)
    manchette("Manche", 0.36, 0.9, 1.2, 1.05, 0.1)
    boite("Bord", (1.3, 1.3, 0.09), (0, 0, 0.9), 0.04, 3)
    for i in range(4):  # lacets, côté paume
        z = 0.42 + i * 0.12
        trait("Bord", (-0.62, -0.2, z), (-0.62, 0.2, z + 0.06), 0.03, 8)
        trait("Bord", (-0.62, 0.2, z), (-0.62, -0.2, z + 0.06), 0.03, 8)
    plaque("Logo", etoile(0.27, 0.12), 0.07, (0.72, 0, -0.12, 0, 90, 0), 0.015, 1)
    plaque("Logo", etoile(0.2, 0.09), 0.07, (0.625, 0, 0.63, 0, 90, 0), 0.015, 1)


def dragon():
    """PREMIUM : gantelet de dragon, écailles, cornes et griffes."""
    modele("GantDragon", 0.25)
    doublure("Peau", 0.97)
    poing("Peau")
    boite("Peau", (1.12, 1.12, 0.75), (0, 0, 0.6), 0.1, 3)
    # rangées d'écailles qui se chevauchent sur trois côtés
    ecaille = [(-0.15, 0.13), (-0.15, -0.02), (0, -0.19), (0.15, -0.02), (0.15, 0.13)]
    for r in range(6):
        z = 0.88 - r * 0.2
        for c in range(4):
            d = (c - 1.5) * 0.28 + (0.07 if r % 2 else -0.07)
            pivots = (
                pose(0.6, d, z, 0, 0, 90) @ pose(rx=78),
                pose(-d, 0.61, z, 0, 0, 180) @ pose(rx=78),
                pose(d, -0.61, z) @ pose(rx=78),
            )
            for p in pivots[: 3 if r < 4 else 1]:
                plaque("Ecailles", ecaille, 0.07, p, 0.025, 1)
    for y in DOIGTS:  # griffes recourbées
        boite("Ecailles", (0.62, 0.25, 0.2), (0.2, y, -0.46), 0.08, 3)
        trait("Corne", (0.12, y, -0.52), (0.2, y, -0.74), 0.1, 10, 0.07)
        trait("Corne", (0.2, y, -0.73), (0.1, y, -1.0), 0.07, 10, 0.006)
    for s in (-1, 1):  # cornes le long du poignet
        trait("Corne", (0.52, s * 0.4, 0.6), (0.86, s * 0.52, 0.82), 0.13, 12, 0.09)
        trait("Corne", (0.85, s * 0.515, 0.81), (0.96, s * 0.6, 1.24), 0.09, 12, 0.008)
    for i, z in enumerate((0.42, 0.14)):
        pique("Corne", 0.1, 0.34 - i * 0.06, (0.62, 0, z, 0, 60, 0), 10)
    boite("Corne", (1.24, 1.24, 0.1), (0, 0, 1.0), 0.04, 2)
    # l'œil
    boule("Lueur", 0.15, (0.66, 0, -0.12), (0.6, 1.25, 0.85), 18, 12)
    anneau("Corne", 0.16, 0.04, (0.69, 0, -0.12, 0, 90, 0), 24, 8, (0.85, 1.25, 1))


def ange():
    """PREMIUM : gantelet céleste, avec des ailes."""
    modele("GantAnge", 0.25)
    doublure("Blanc", 0.98)
    poing("Blanc")
    manchette("Blanc", 0.22, 1.0, 1.14, 1.08)
    for y in DOIGTS:
        boite("Or", (0.6, 0.235, 0.13), (0.2, y, -0.5), 0.055, 3)
        boule("Lueur", 0.07, (0.2, y, -0.57), (1.5, 1, 0.7), 12, 8)
    for z, l in ((0.3, 1.22), (0.98, 1.32)):
        boite("Or", (l, l, 0.1), (0, 0, z), 0.045, 3)
    # l'aile : des plumes en éventail de chaque côté du dos de la main
    plume = [(-0.07, 0), (0.07, 0), (0.095, 0.4), (0.05, 0.68), (-0.015, 0.8), (-0.075, 0.5)]
    for s in (-1, 1):
        for i in range(5):
            a = 12 + i * 21
            t = 1.3 - i * 0.14
            m = pose(0.6 + i * 0.018, s * 0.34, 0.42) @ pose(rx=-s * a) @ Matrix(((0, 0, 1, 0), (1, 0, 0, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
            pts = [(x * t * 1.25, y * t) for x, y in plume]
            plaque("Plumes" if i % 2 == 0 else "Or", pts, 0.05, m, 0.018, 1)
        boule("Or", 0.12, (0.63, s * 0.33, 0.42), (0.7, 1, 1), 16, 10)
    plaque("Or", etoile(0.27, 0.12, 4), 0.1, (0.62, 0, 0.06, 0, 90, 0), 0.02, 2)
    boule("Lueur", 0.12, (0.67, 0, 0.06), (0.7, 1, 1), 18, 12)
    anneau("Lueur", 0.86, 0.035, (0, 0, 0.66), 44, 8)  # l'auréole


def cristal():
    """PREMIUM : la roche éclate en cristaux."""
    modele("GantCristal", 0.2)
    doublure("Roche", 0.92)
    poing("Roche")
    boite("Roche", (1.16, 1.16, 0.75), (0, 0, 0.55), 0.09, 2, haut=(1.05, 1.05))
    def eclat(m, r, h, ou):
        p = ou if isinstance(ou, Matrix) else pose(*ou)
        tube(m, r, r * 0.82, h * 0.62, p @ Matrix.Translation((0, 0, h * 0.31)), 6)
        tube(m, r * 0.82, 0.004, h * 0.38, p @ Matrix.Translation((0, 0, h * 0.81)), 6)
    for i, y in enumerate(DOIGTS):
        eclat("Cristal", 0.12, 0.42, (0.16, y, -0.45, 180, 0, 0))
        eclat("Lueur", 0.055, 0.26, (0.4, y + 0.05, -0.42, 180, -25, 0))
    grappe = [
        (0, 0.3, 0.15, 0.62, 0, 62), (0.28, 0.42, 0.12, 0.5, -26, 50), (-0.28, 0.42, 0.12, 0.52, 26, 50), (0.12, 0.7, 0.14, 0.66, -12, 34),
        (-0.16, 0.72, 0.12, 0.56, 14, 38), (0.34, 0.12, 0.1, 0.36, -30, 78), (-0.34, 0.1, 0.1, 0.36, 30, 78),
    ]
    for i, (y, z, r, h, rx, ry) in enumerate(grappe):
        eclat("Cristal" if i % 3 else "Lueur", r, h, (0.5, y, z, rx, ry, 0))
    for i in range(4):
        eclat("Cristal", 0.09, 0.3, (-0.3 + i * 0.2, 0.52, 0.35 + 0.18 * (i % 2), -60, 0, 0))
        eclat("Cristal", 0.09, 0.3, (-0.3 + i * 0.2, -0.52, 0.35 + 0.18 * (i % 2), 60, 0, 0))
    boite("Metal", (1.26, 1.26, 0.1), (0, 0, 0.95), 0.03, 2)
    boite("Metal", (1.22, 1.22, 0.08), (0, 0, 0.24), 0.03, 2)
    # fissures lumineuses
    for y0, z0, y1, z1 in ((-0.4, -0.1, -0.05, 0.05), (-0.05, 0.05, 0.12, -0.16), (0.12, -0.16, 0.42, -0.04)):
        trait("Lueur", (0.565, y0, z0), (0.565, y1, z1), 0.028, 6)


TOUS = (laiton, tactique, punk, cyber, boxe, dragon, ange, cristal)
