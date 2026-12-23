"""Les six caisses. Posées sur z = 0, devant vers +y. « Corps_ » ne bouge pas, « Couvercle_ » s'ouvre.
CHARNIERES : le point autour duquel le couvercle tourne (0 = il se soulève)."""
import math
from outils import *

CHARNIERES = {}
FACE = Matrix(((-1, 0, 0, 0), (0, 0, 1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))  # une plaque collée sur la face avant
DOS_ = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))


def devant(m, points, e, x, y, z, biseau=0.03):
    plaque(m, points, e, Matrix.Translation((x, y, z)) @ FACE, biseau, 2)


def laiton():
    """Vieux coffre d'atelier en bois, coins et ferrures en laiton, un poing américain sur la face."""
    modele("CaisseLaiton")
    CHARNIERES["CaisseLaiton"] = (0, -1.4, 2)
    for i in range(4):
        boite("Corps_Bois", (4, 2.8, 0.47), (0, 0, 0.27 + i * 0.49), 0.05, 2)
    boite("Corps_Noir", (3.9, 2.7, 1.9), (0, 0, 1), 0.02, 1)
    for i in range(3):
        boite("Couvercle_Bois", (4, 0.9, 0.5), (0, (i - 1) * 0.93, 2.3 + (0.14 if i == 1 else 0)), 0.08, 2)
    for s in (-1, 1):
        for t in (-1, 1):
            boite("Corps_Metal", (0.42, 0.42, 2.06), (s * 1.87, t * 1.27, 1.0), 0.05, 2)
            boite("Couvercle_Metal", (0.44, 0.44, 0.68), (s * 1.87, t * 1.27, 2.34), 0.06, 2)
            for z in (0.3, 1.6):
                boule("Corps_Metal", 0.09, (s * 1.87, t * 1.49, z), u=10, v=6)
        boite("Couvercle_Metal", (0.3, 2.9, 0.12), (s * 1.0, 0, 2.66), 0.04, 2)
        boite("Couvercle_Metal", (0.3, 0.12, 0.7), (s * 1.0, 1.44, 2.35), 0.04, 2)
        anneau("Corps_Metal", 0.3, 0.07, (s * 2.1, 0, 1.2, 0, 90, 0), 20, 8)
    # le poing américain en relief
    for i in range(4):
        anneau("Corps_Metal", 0.23, 0.075, (-0.6 + i * 0.4, 1.5, 1.35, 90, 0, 0), 20, 8)
    boite("Corps_Metal", (1.4, 0.14, 0.24), (0, 1.5, 0.82), 0.07, 3)
    for s in (-1, 1):
        boite("Corps_Metal", (0.18, 0.14, 0.4), (s * 0.45, 1.5, 1.02), 0.05, 2)
    boite("Couvercle_Metal", (0.6, 0.16, 0.5), (0, 1.48, 2.1), 0.06, 2)


def tactique():
    """Caisse militaire : nervures, grosses attaches, bande lumineuse."""
    modele("CaisseTactique")
    CHARNIERES["CaisseTactique"] = (0, -1.4, 1.75)
    boite("Corps_Coque", (4.4, 2.8, 1.75), (0, 0, 0.88), 0.16, 3)
    boite("Couvercle_Coque", (4.4, 2.8, 0.85), (0, 0, 2.18), 0.16, 3, haut=(0.94, 0.9))
    for x in (-1.6, -0.8, 0, 0.8, 1.6):
        boite("Corps_Coque", (0.3, 2.98, 1.4), (x, 0, 0.8), 0.06, 2)
        boite("Couvercle_Coque", (0.3, 2.7, 0.9), (x, 0, 2.24), 0.06, 2, haut=(1, 0.95))
    boite("Corps_Noir", (4.5, 2.9, 0.12), (0, 0, 1.68), 0.03, 1)
    for x in (-1.2, 1.2):
        boite("Couvercle_Noir", (0.55, 0.2, 0.55), (x, 1.5, 1.85), 0.06, 2)
        boite("Corps_Noir", (0.7, 0.18, 0.5), (x, 1.5, 1.35), 0.06, 2)
    for s in (-1, 1):
        for t in (-1, 1):
            boite("Corps_Noir", (0.5, 0.5, 0.35), (s * 2.05, t * 1.25, 0.18), 0.08, 2)
        trait("Corps_Noir", (s * 2.4, -0.5, 1.1), (s * 2.4, 0.5, 1.1), 0.09, 10)
        for t in (-0.5, 0.5):
            trait("Corps_Noir", (s * 2.15, t, 1.1), (s * 2.42, t, 1.1), 0.09, 10)
        boite("Corps_Neon", (0.06, 1.8, 0.1), (s * 2.22, 0, 0.6), 0.02, 1)
    boite("Corps_Neon", (3.6, 0.06, 0.1), (0, 1.51, 0.45), 0.02, 1)
    # une cible
    anneau("Corps_Neon", 0.42, 0.05, (0, 1.52, 1.08, 90, 0, 0), 28, 8)
    for a in range(4):
        dx, dz = math.cos(a * math.pi / 2), math.sin(a * math.pi / 2)
        trait("Corps_Neon", (dx * 0.25, 1.52, 1.08 + dz * 0.25), (dx * 0.58, 1.52, 1.08 + dz * 0.58), 0.04, 6)


def punk():
    """Caisse de concert noire cloutée, pleine de piques, avec un crâne à crête."""
    modele("CaissePunk")
    CHARNIERES["CaissePunk"] = (0, -1.4, 2)
    boite("Corps_Cuir", (4, 2.8, 2), (0, 0, 1), 0.1, 3)
    boite("Couvercle_Cuir", (4, 2.8, 0.7), (0, 0, 2.36), 0.1, 3, haut=(0.92, 0.88))
    for z in (0.12, 1.9):
        boite("Corps_Sangle", (4.12, 2.92, 0.2), (0, 0, z), 0.04, 2)
    boite("Couvercle_Sangle", (4.12, 2.92, 0.18), (0, 0, 2.14), 0.04, 2)
    for i in range(9):
        x = -1.8 + i * 0.45
        pique("Couvercle_Metal", 0.12, 0.5 + 0.35 * math.sin(i / 8 * math.pi), (x, 0, 2.68), 10)
        if i % 2 == 0:
            for s in (-1, 1):
                pique("Couvercle_Metal", 0.1, 0.32, (x, s * 0.75, 2.68, -s * 15, 0, 0), 10)
        pique("Corps_Metal", 0.09, 0.24, (x, 1.42, 0.12, -90, 0, 0), 8)
        pique("Corps_Metal", 0.09, 0.24, (x, 1.42, 1.9, -90, 0, 0), 8)
    for s in (-1, 1):
        for y in (-0.8, 0, 0.8):
            pique("Corps_Metal", 0.16, 0.5, (s * 1.98, y, 1.05, 0, s * 90, 0), 12)
        # chaînes
        for i in range(8):
            t = i / 7
            anneau("Corps_Metal", 0.13, 0.04, (s * (0.75 + t * 1.1), 1.5, 1.6 - 0.45 * math.sin(t * math.pi), 90 * (i % 2) + 90, 0, 0), 12, 6, (1.3, 1, 1))
    # le crâne
    boule("Corps_Os", 0.5, (0, 1.42, 1.15), (1, 0.42, 0.9), 20, 14)
    boite("Corps_Os", (0.56, 0.36, 0.34), (0, 1.46, 0.68), 0.08, 3)
    for s in (-1, 1):
        boule("Corps_Neon", 0.14, (s * 0.2, 1.6, 1.12), (1, 0.6, 1.1), 14, 10)
    for x in (-0.14, 0, 0.14):
        boite("Corps_Cuir", (0.035, 0.1, 0.2), (x, 1.62, 0.62), 0.01, 1)
    for i in range(5):
        a = (i - 2) * 20
        pique("Corps_Neon", 0.09, 0.42, (math.sin(math.radians(a)) * 0.44, 1.46, 1.15 + math.cos(math.radians(a)) * 0.4, 0, a, 0), 8)


def cyber():
    """Capsule hexagonale : le haut se soulève et tourne."""
    modele("CaisseCyber")
    CHARNIERES["CaisseCyber"] = (0, 0, 0)
    def hexa(m, r1, r2, h, z, b=0.06):
        tube(m, r1, r2, h, (0, 0, z, 0, 0, 30), 6, b, 2)
    hexa("Corps_Plaque", 2.1, 1.95, 0.5, 0.25)
    hexa("Corps_Joint", 1.75, 1.75, 1.3, 1.1)
    hexa("Corps_Neon", 1.82, 1.82, 0.1, 0.58, 0.02)
    hexa("Corps_Neon", 1.82, 1.82, 0.1, 1.62, 0.02)
    hexa("Couvercle_Plaque", 1.98, 1.7, 0.5, 1.98)
    hexa("Couvercle_Joint", 1.5, 1.2, 0.3, 2.35)
    hexa("Couvercle_Neon", 1.36, 1.36, 0.1, 2.42, 0.02)
    hexa("Couvercle_Plaque", 1.15, 0.8, 0.35, 2.62)
    boule("Couvercle_Neon", 0.42, (0, 0, 2.82), (1, 1, 0.7), 20, 12)
    for i in range(6):
        a = math.radians(i * 60)
        m = pose(math.sin(a) * 1.53, math.cos(a) * 1.53, 1.1, 0, 0, -i * 60)
        boite("Corps_Plaque", (1.1, 0.2, 0.86), m, 0.06, 2)
        boite("Corps_Neon", (0.12, 0.08, 0.6), m @ Matrix.Translation((0, 0.12, 0)), 0.02, 1)
        b = a + math.radians(30)
        c = pose(math.sin(b) * 1.86, math.cos(b) * 1.86, 0.95, 0, 0, -i * 60 - 30)
        boite("Corps_Joint", (0.26, 0.36, 1.9), c, 0.06, 2)
        boite("Couvercle_Plaque", (0.3, 0.7, 0.3), pose(math.sin(b) * 1.62, math.cos(b) * 1.62, 2.22, 0, 0, -i * 60 - 30), 0.06, 2)


def spectacle():
    """La boîte à surprise des finishers et des effets : ronde comme un tambour, étoilée, avec un gros nœud."""
    modele("CaisseSpectacle")
    CHARNIERES["CaisseSpectacle"] = (0, 0, 0)
    tube("Corps_Satin", 1.75, 1.9, 1.9, (0, 0, 0.98), 40, 0.05)
    for z, r in ((0.14, 1.86), (1.86, 2.0)):
        tube("Corps_Or", r, r, 0.24, (0, 0, z), 40, 0.05)
    n = 10
    for i in range(n):  # zigzag de tambour et étoiles
        a, b, c = (math.radians((i + k) * 360 / n) for k in (0, 0.5, 1))
        P = lambda t, z, r=1.93: (math.sin(t) * r, math.cos(t) * r, z)
        trait("Corps_Or", P(a, 1.7, 1.95), P(b, 0.3, 1.82), 0.05, 8)
        trait("Corps_Or", P(b, 0.3, 1.82), P(c, 1.7, 1.95), 0.05, 8)
        m = pose(math.sin(a) * 1.86, math.cos(a) * 1.86, 0.78, 0, 0, -math.degrees(a)) @ FACE
        plaque("Corps_Neon", etoile(0.27, 0.12), 0.1, m, 0.02, 1)
    tube("Couvercle_Satin", 2.08, 1.95, 0.42, (0, 0, 2.2), 40, 0.08)
    tube("Couvercle_Or", 2.12, 2.12, 0.14, (0, 0, 2.05), 40, 0.04)
    tube("Couvercle_Or", 0.4, 0.3, 0.3, (0, 0, 2.5), 20, 0.05)
    for i in range(6):  # les boucles du nœud
        a = i * 60
        anneau("Couvercle_Neon", 0.42, 0.11, pose(math.sin(math.radians(a)) * 0.5, math.cos(math.radians(a)) * 0.5, 2.75, 0, 0, -a) @ pose(rx=55), 20, 8, (0.75, 1.15, 1))
    boule("Couvercle_Neon", 0.26, (0, 0, 2.86))


def premium():
    """PREMIUM : coffre royal, ailes d'or, couronne et cristaux."""
    modele("CaissePremium")
    CHARNIERES["CaissePremium"] = (0, -1.45, 1.9)
    boite("Corps_Email", (4.2, 2.8, 1.75), (0, 0, 0.98), 0.12, 3, haut=(1.04, 1.04))
    for z, k in ((0.14, 1.0), (1.84, 1.05)):
        boite("Corps_Or", (4.4 * k, 3.0 * k, 0.24), (0, 0, z), 0.07, 3)
    # couvercle bombé
    n = 8
    prof = [(math.cos(i / n * math.pi) * 1.46, math.sin(i / n * math.pi) * 0.95) for i in range(n + 1)]
    tourne = Matrix(((0, 0, 1, 0), (1, 0, 0, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
    plaque("Couvercle_Email", prof, 4.1, Matrix.Translation((0, 0, 1.98)) @ tourne, 0.02, 1)
    large = [(x * 1.06, z * 1.08) for x, z in prof]
    for x in (-2.05, -0.72, 0.72, 2.05):
        plaque("Couvercle_Or", large, 0.26, Matrix.Translation((x, 0, 1.98)) @ tourne, 0.04, 2)
    for s in (-1, 1):
        for t in (-1, 1):
            boite("Corps_Or", (0.4, 0.4, 1.9), (s * 2.08, t * 1.38, 1.0), 0.08, 3, haut=(1.05, 1.05))
            boule("Corps_Or", 0.3, (s * 2.05, t * 1.35, 0.12), (1, 1, 0.7))
        # une aile de chaque côté
        plume = [(-0.13, 0), (0.13, 0), (0.18, 0.75), (0.09, 1.3), (-0.03, 1.5), (-0.14, 0.95)]
        for i in range(6):
            m = pose(s * 2.3, 0.35 - i * 0.05, 1.05) @ pose(ry=s * (14 + i * 17)) @ Matrix(((s, 0, 0, 0), (0, 0, 1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
            k = 1.35 - i * 0.13
            plaque("Corps_Plumes" if i % 2 == 0 else "Corps_Or", [(x * k, y * k) for x, y in plume][::1 if s > 0 else -1], 0.08, m, 0.02, 1)
    # le blason
    devant("Corps_Or", [(-0.62, 0.55), (-0.62, -0.1), (0, -0.72), (0.62, -0.1), (0.62, 0.55), (0, 0.78)][::1], 0.16, 0, 1.5, 1.0)
    tube("Corps_Lueur", 0.34, 0.1, 0.24, (0, 1.68, 1.02, -90, 0, 0), 6)
    for i in range(5):  # la couronne
        a = (i - 2) * 0.42
        pique("Couvercle_Or", 0.16, 0.75 - abs(i - 2) * 0.12, (a, 0, 2.94 - abs(i - 2) * 0.02), 4)
        boule("Couvercle_Lueur", 0.1, (a, 0, 3.7 - abs(i - 2) * 0.13), u=12, v=8)
    boite("Couvercle_Or", (2.1, 0.4, 0.24), (0, 0, 2.95), 0.06, 2)
    for i in range(5):  # cristaux au pied
        for s in (-1, 1):
            x = s * (0.95 + (i % 3) * 0.33)
            pique("Corps_Lueur", 0.13, 0.5 + 0.12 * (i % 2), (x, 1.5 + 0.1 * (i // 3), 0.15, -18 - 8 * (i % 3), s * 12, 0), 6)


TOUS = (laiton, tactique, punk, cyber, spectacle, premium)
