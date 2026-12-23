"""Le décor du lobby. Posé sur z = 0, devant vers +y."""
import math
from outils import *
from caisses import FACE, devant


def pyramide():
    """Le fond d'une zone de match : une pyramide à degrés collée au mur, fendue par la lumière."""
    modele("DecorPyramide")
    n = 7
    for i in range(n):
        l, h, p = 32 * (1 - i / (n + 0.6)), 3.5, 7.2 * (1 - i / (n + 1.5))
        z = i * h
        boite("Noir", (l, p, h), (0, p / 2, z + h / 2), 0.25, 2, haut=(0.965, 0.95), decale=(0, -p * 0.025))
        boite("Neon", (l * 0.97, 0.3, 0.28), (0, p * 0.975, z + h - 0.35), 0.06, 1)
        for s in (-1, 1):
            boite("Neon", (0.3, p * 0.95, 0.28), (s * l * 0.485, p * 0.475, z + h - 0.35), 0.06, 1)
            # des blocs gravés dans chaque degré
            for k in range(3):
                x = s * l * (0.17 + 0.13 * k)
                boite("Pierre", (l * 0.1, 0.4, h * 0.45), (x, p * 0.985, z + h * 0.42), 0.1, 2)
    # le capstone : une petite pyramide qui flotte
    tube("Pierre", 2.1, 0.02, 2.6, (0, 1.9, 27.4, 0, 0, 45), 4, 0.05, 1)
    tube("Neon", 2.35, 2.35, 0.25, (0, 1.9, 25.6, 0, 0, 45), 4, 0.05, 1)


def plateforme():
    """La plateforme d'une équipe : un octogone à trois étages avec des rainures de lumière. 11 de large, 1,2 de haut."""
    modele("DecorPlateforme")
    for r, h, z in ((6.0, 0.5, 0.25), (5.5, 0.4, 0.68), (5.1, 0.3, 1.0)):
        tube("Noir", r, r * 0.97, h, (0, 0, z, 0, 0, 22.5), 8, 0.08, 2)
    tube("Neon", 5.72, 5.72, 0.14, (0, 0, 0.5, 0, 0, 22.5), 8, 0.03, 1)
    tube("Neon", 5.28, 5.28, 0.14, (0, 0, 0.88, 0, 0, 22.5), 8, 0.03, 1)
    for R, r in ((4.2, 0.12), (2.0, 0.1)):
        anneau("Neon", R, r, (0, 0, 1.15), 8 if R > 3 else 32, 8)
    for i in range(8):
        a = math.radians(i * 45 + 22.5)
        boite("Pierre", (1.7, 0.7, 0.36), pose(math.sin(a) * 3.1, math.cos(a) * 3.1, 1.04, 0, 0, -i * 45 - 22.5), 0.08, 2)
        boite("Pierre", (1.2, 0.9, 0.7), pose(math.sin(a) * 5.65, math.cos(a) * 5.65, 0.4, 0, 0, -i * 45 - 22.5), 0.1, 2, haut=(0.8, 0.6))


def obelisque():
    """Un émetteur de laser : obélisque noir, bagues de métal, tête lumineuse. 6 de haut."""
    modele("DecorObelisque")
    boite("Pierre", (1.7, 1.7, 0.5), (0, 0, 0.25), 0.1, 2, haut=(0.9, 0.9))
    boite("Noir", (1.2, 1.2, 4), (0, 0, 2.5), 0.08, 2, haut=(0.66, 0.66))
    for i, z in enumerate((1.3, 2.6, 3.9)):
        k = 1.2 - z * 0.1
        boite("Pierre", (k + 0.12, k + 0.12, 0.24), (0, 0, z), 0.05, 2)
    for rz in range(4):
        boite("Neon", (0.16, 0.1, 2.9), pose(rz=rz * 90) @ pose(0, 0.5, 2.6, 2.9), 0.03, 1)
    tube("Pierre", 0.62, 0.5, 0.3, (0, 0, 4.6, 0, 0, 45), 4, 0.04, 1)
    tube("Neon", 0.5, 0.02, 1.0, (0, 0, 5.3, 0, 0, 45), 4)


def socle():
    """Le présentoir d'une caisse. 14 de large, 2 de haut."""
    modele("DecorSocle")
    for r, h, z in ((7, 0.6, 0.3), (6.2, 0.6, 0.85), (5.2, 0.7, 1.45)):
        tube("Noir", r, r * 0.96, h, (0, 0, z), 12, 0.1, 2)
    tube("Neon", 6.5, 6.5, 0.18, (0, 0, 0.6), 12, 0.03, 1)
    tube("Neon", 5.5, 5.5, 0.18, (0, 0, 1.15), 12, 0.03, 1)
    anneau("Neon", 4.5, 0.13, (0, 0, 1.8), 48, 8)
    for i in range(4):
        a = math.radians(i * 90 + 45)
        m = pose(math.sin(a) * 6.1, math.cos(a) * 6.1, 0, 0, 0, -i * 90 - 45)
        boite("Pierre", (1.5, 1.5, 3.4), m @ Matrix.Translation((0, 0, 1.7)), 0.12, 2, haut=(0.45, 0.45), decale=(0, -0.3))
        boule("Neon", 0.34, m @ Matrix.Translation((0, -0.3, 3.7)), (1, 1, 1.3), 14, 10)


def canape():
    """13 de large, coussins bien rembourrés."""
    modele("DecorCanape")
    boite("Tissu", (13, 4, 1.1), (0, 0, 0.85), 0.25, 3)
    for i in range(3):
        boite("Coussin", (3.7, 3.2, 0.95), ((i - 1) * 3.75, 0.35, 1.75), 0.34, 5)
        boite("Coussin", (3.6, 1.1, 2.6), ((i - 1) * 3.75, -1.35, 3.1, 10, 0, 0), 0.4, 5)
    boite("Tissu", (13, 1, 3.6), (0, -1.9, 2.3, 6, 0, 0), 0.35, 4)
    for s in (-1, 1):
        boite("Tissu", (1.4, 4.2, 2.5), (s * 6.2, 0, 1.7), 0.5, 5)
        boite("Vif", (1.6, 1.6, 0.5), (s * 4.4, 0.2, 2.9, 62, s * 12, s * 10), 0.2, 4)
        for t in (-1, 1):
            tube("Metal", 0.22, 0.16, 0.5, (s * 5.8, t * 1.5, 0.2), 12)
    boite("Neon", (12.4, 0.12, 0.14), (0, 1.98, 0.42), 0.04, 1)


def table():
    modele("DecorTable")
    tube("Noir", 1.9, 1.2, 1.2, (0, 0, 0.6), 24, 0.06)
    tube("Noir", 3.1, 3.1, 0.3, (0, 0, 1.45), 40, 0.08)
    tube("Neon", 3.18, 3.18, 0.1, (0, 0, 1.45), 40, 0.02)
    anneau("Neon", 1.25, 0.08, (0, 0, 0.2), 24, 8)
    # deux canettes et une manette
    for x, y in ((-1.6, 0.8), (1.3, -1.4)):
        tube("Vif", 0.26, 0.26, 0.8, (x, y, 2.0), 16, 0.05)
    boite("Vif", (1.1, 0.55, 0.22), (0.6, 0.9, 1.72, 0, 0, 25), 0.1, 3)


def borne():
    """Borne d'arcade avec le vrai profil. 4,4 de large, 9 de haut. L'écran est ajouté dans le jeu."""
    modele("DecorBorne")
    profil = [(-2, 0), (1.7, 0), (1.9, 3.2), (2.4, 3.9), (1.0, 4.4), (0.4, 7.2), (1.8, 7.6), (1.8, 9), (-2, 9)]
    cote = Matrix(((0, 0, 1, 0), (1, 0, 0, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
    for s in (-1, 1):
        plaque("Vif", profil, 0.3, Matrix.Translation((s * 2.1, 0, 0)) @ cote, 0.05, 2)
        grand = [(y * 1.02, z * 1.008) for y, z in profil]
        plaque("Neon", grand, 0.1, Matrix.Translation((s * 2.1, 0, -0.03)) @ cote, 0.0, 1)
    dedans = [(-1.9, 0.1), (1.45, 0.1), (1.6, 3.1), (2.15, 3.8), (0.85, 4.3), (0.2, 7.3), (1.6, 7.7), (1.6, 8.9), (-1.9, 8.9)]
    plaque("Noir", dedans, 4, Matrix.Translation((0, 0, 0)) @ cote, 0.03, 1)
    boite("Neon", (3.6, 0.12, 1.0), (0, 1.64, 8.3), 0.04, 1)
    trait("Metal", (-1.1, 1.75, 4.0), (-1.1, 1.85, 4.7), 0.08, 10)
    boule("Rouge", 0.24, (-1.1, 1.87, 4.8), u=14, v=10)
    for i in range(6):
        tube("Rouge" if i % 2 else "Neon", 0.19, 0.17, 0.16, (0.1 + (i % 3) * 0.55, 1.75 - (i // 3) * 0.42, 4.1 + (i // 3) * 0.15, -20, 0, 0), 14, 0.03)
    for x in (-0.6, 0.6):
        boite("Metal", (0.8, 0.1, 1.1), (x, 1.62, 1.7), 0.05, 2)
        boite("Rouge", (0.12, 0.06, 0.4), (x, 1.68, 1.9), 0.02, 1)


def sac():
    """Sac de frappe suspendu : l'origine est le bas du sac, 9,4 de haut avec les chaînes."""
    modele("DecorSac")
    tube("Cuir", 1.35, 1.4, 6, (0, 0, 3.1), 28, 0.35, 5)
    for z in (0.9, 3.1, 5.3):
        tube("Noir", 1.46, 1.46, 0.42, (0, 0, z), 28, 0.06)
    for i in range(4):
        a = math.radians(i * 90 + 45)
        p, q = (math.cos(a) * 1.15, math.sin(a) * 1.15, 6.0), (0, 0, 7.8)
        for k in range(7):
            t = (k + 0.5) / 7
            c = [p[j] + (q[j] - p[j]) * t for j in range(3)]
            anneau("Metal", 0.13, 0.04, (*c, 90 * (k % 2), 35, math.degrees(a)), 10, 6, (1, 1, 1))
    for k in range(6):
        anneau("Metal", 0.17, 0.05, (0, 0, 7.95 + k * 0.27, 90, 0, 90 * (k % 2)), 12, 6)
    plaque("Vif", etoile(0.8, 0.36), 0.1, Matrix.Translation((0, 1.4, 3.1)) @ FACE, 0.02, 1)


def enceinte():
    """Un mur de son de concert. 5 x 4 x 9."""
    modele("DecorEnceinte")
    boite("Noir", (5, 4, 9), (0, 0, 4.5), 0.18, 3)
    for z, r in ((2.4, 1.75), (6, 1.35)):
        anneau("Metal", r, 0.16, (0, 2.0, z, 90, 0, 0), 36, 8)
        tube("Pierre", r * 0.92, r * 0.4, 0.5, (0, 1.85, z, 90, 0, 0), 32)
        boule("Neon", r * 0.32, (0, 1.85, z), (1, 0.6, 1), 20, 12)
        anneau("Neon", r * 1.16, 0.06, (0, 2.02, z, 90, 0, 0), 36, 6)
    for x in (-1.3, 0, 1.3):
        tube("Metal", 0.38, 0.3, 0.2, (x, 2.02, 8.1, -90, 0, 0), 18, 0.03)
    for s in (-1, 1):
        for t in (-1, 1):
            boite("Metal", (0.6, 0.6, 0.5), (s * 2.3, t * 1.8, 0.2), 0.1, 2)
            boite("Metal", (0.6, 0.6, 0.5), (s * 2.3, t * 1.8, 8.85), 0.1, 2)


def poteau():
    """Coin de ring matelassé. 6,5 de haut."""
    modele("DecorPoteau")
    tube("Metal", 0.42, 0.42, 6.4, (0, 0, 3.2), 16, 0.05)
    boite("Vif", (1.5, 1.5, 4.4), (0, 0, 3.6), 0.4, 5)
    boule("Metal", 0.55, (0, 0, 6.5), u=18, v=12)
    tube("Metal", 0.8, 0.7, 0.3, (0, 0, 0.15), 18, 0.05)


TOUS = (pyramide, plateforme, obelisque, socle, canape, table, borne, sac, enceinte, poteau)
