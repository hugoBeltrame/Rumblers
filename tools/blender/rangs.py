"""Les logos des rangs : de vraies images, rendues en 3D. Le milieu reste vide pour le numéro de division.
Lancer : blender -b --factory-startup --python tools/blender/rangs.py -- <dossier> [taille] [noms...]"""
import math
import os
import sys

import bmesh
import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mathutils import Matrix, Vector
import outils
from outils import *

FACE = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))  # une plaque dressée, tournée vers −y (la caméra)


def plaque(m, points, e, ou, biseau, seg):
    """Comme outils.plaque, mais le biseau est fait à la main : sur une forme en étoile, celui de Blender se plie."""
    bm = bmesh.new()
    n = len(points)
    aire = sum(points[i][0] * points[(i + 1) % n][1] - points[(i + 1) % n][0] * points[i][1] for i in range(n))
    pts = [Vector(p) for p in (points if aire > 0 else points[::-1])]

    def contour(d):
        sortie = []
        for i in range(n):
            a, b, c = pts[i - 1], pts[i], pts[(i + 1) % n]
            u, v = (b - a).normalized(), (c - b).normalized()
            nu, nv = Vector((-u.y, u.x)), Vector((-v.y, v.x))
            m2 = (nu + nv).normalized()
            sortie.append(b + m2 * d / max(0.45, m2.dot(nu)))
        return sortie
    rangees = []
    for k in range(seg + 1):
        t = k / seg * math.pi / 2
        rangees.append((contour(biseau * (1 - math.sin(t))), e / 2 - biseau * (1 - math.cos(t))))
    anneaux = [[bm.verts.new((p.x, p.y, z)) for p in c] for c, z in rangees]
    anneaux.append([bm.verts.new((p.x, p.y, -e / 2)) for p in pts])
    for h, b in zip(anneaux, anneaux[1:]):
        for i in range(n):
            bm.faces.new((b[i], b[(i + 1) % n], h[(i + 1) % n], h[i]))
    devant = bm.faces.new(anneaux[0])
    bm.normal_update()  # sans ça, une forme creuse est mal découpée
    bmesh.ops.triangulate(bm, faces=[devant], ngon_method="EAR_CLIP")
    return outils._objet(bm, m, ou, lisse=False)


def face(m, points, e, x=0, y=0, z=0, tourne=0, biseau=0.04, seg=3):
    """y négatif : plus près de nous."""
    plaque(m, points, e, Matrix.Translation((x, y, z)) @ FACE @ pose(rz=tourne), biseau, seg)


def sym(points):
    """Complète une moitié droite (x ≥ 0), donnée de bas en haut."""
    return points + [(-x, y) for x, y in reversed(points) if x > 1e-6]


def taille(points, k):
    cy = sum(p[1] for p in points) / len(points)
    return [(x * k, cy + (y - cy) * k) for x, y in points]


def bouclier(forme, bord="Metal", fond="Fond", e=0.34, biseau=0.09):
    face(bord, forme, e, biseau=biseau, seg=4)
    face("Clair", taille(forme, 0.86), 0.1, y=-e / 2, biseau=min(0.03, biseau / 3))
    face(fond, taille(forme, 0.79), 0.14, y=-e / 2 - 0.02, biseau=min(0.03, biseau / 3))


def deux(f):
    for s in (-1, 1):
        f(s)


def lame(m, s, x, z, long, large, tourne, y=0.12, e=0.12):
    """Une plume ou une lame qui part vers le côté s."""
    pts = [(0, -large * 0.5), (long * 0.62, -large * 0.62), (long, 0.02), (long * 0.55, large * 0.5), (0, large * 0.42)]
    if s < 0:
        pts = [(-a, b) for a, b in reversed(pts)]
    face(m, pts, e, s * x, y, z, s * tourne, 0.035, 2)


def aile(s, n, long, x=0.62, z=0.25, base=8, pas=17, m=("Metal", "Clair"), large=0.34):
    for i in range(n):
        lame(m[i % 2], s, x - i * 0.03, z + i * 0.1, long * (1 - 0.1 * i), large, base + i * pas, 0.1 + i * 0.05)


def gemme(x, z, r, y=-0.2, m="Gemme", cotes=6, haut=1.25):
    p = Matrix.Translation((x, y, z)) @ FACE @ Matrix.Diagonal((1, haut, 1, 1))
    tube(m, r, r * 0.55, r * 0.6, p @ Matrix.Translation((0, 0, r * 0.3)), cotes)
    tube("Metal", r * 1.32, r * 1.18, r * 0.35, p, cotes, 0.02)


def cristal(m, x, z, r, h, tourne, y=0.1):
    p = Matrix.Translation((x, y, z)) @ Matrix.Rotation(math.radians(tourne), 4, "Y")
    tube(m, r * 0.7, r, h * 0.55, p @ Matrix.Translation((0, 0, h * 0.27)), 6)
    tube(m, r, 0.004, h * 0.45, p @ Matrix.Translation((0, 0, h * 0.77)), 6)


def couronne(z, k, m="Metal"):
    pts = [(-0.62, 0), (0.62, 0), (0.8, 0.62), (0.42, 0.34), (0, 0.86), (-0.42, 0.34), (-0.8, 0.62)]
    face(m, [(x * k, y * k) for x, y in pts], 0.24, 0, -0.12, z, 0, 0.05, 3)
    face("Clair", [(-0.6 * k, 0), (0.6 * k, 0), (0.62 * k, 0.13 * k), (-0.62 * k, 0.13 * k)], 0.32, 0, -0.12, z + 0.03, 0, 0.03, 2)
    for x, y in ((0.8, 0.66), (0, 0.92), (-0.8, 0.66)):
        boule("Gemme", 0.1 * k, (x * k, -0.14, z + y * k), u=18, v=12)
    gemme(0, z + 0.3 * k, 0.12 * k, -0.26)


def laurier(s, m="Clair", R=1.18):
    for i in range(8):
        a = math.radians(-78 + i * 19)
        x, z = R * math.cos(a), R * math.sin(a) - 0.05
        feuille = [(0, 0), (0.13, 0.16), (0.1, 0.34), (0, 0.5), (-0.1, 0.34), (-0.13, 0.16)]
        for d in (-28, 34):
            face(m if d < 0 else "Metal", feuille, 0.09, s * x, 0.08, z, s * (math.degrees(a) + d), 0.03, 2)


# ------------------------------------------------------------------ les rangs
SIMPLE = sym([(0, -1.12), (0.52, -0.78), (0.84, -0.2), (0.86, 0.72), (0.0, 0.92)])
POINTU = sym([(0, -1.28), (0.6, -0.72), (0.88, -0.1), (0.98, 0.86), (0.4, 0.72), (0, 0.98)])
LARGE = sym([(0, -1.3), (0.62, -0.8), (0.96, -0.05), (0.8, 0.46), (0.96, 0.9), (0.36, 0.8), (0, 1.02)])
TAILLE = sym([(0, -1.32), (0.98, 0.05), (0.98, 0.42), (0.55, 0.92), (0, 0.92)])
HERISSE = sym([(0, -1.38), (0.38, -0.86), (0.82, -0.72), (0.76, -0.2), (1.06, 0.2), (0.82, 0.5), (0.9, 1.0), (0.38, 0.8), (0, 1.08)])


def bronze():
    deux(lambda s: aile(s, 1, 0.55, 0.62, 0.32, 0, 0, large=0.5))
    bouclier(SIMPLE)
    for x, z in ((0.66, 0.6), (-0.66, 0.6), (0.6, -0.32), (-0.6, -0.32), (0, -0.88)):
        boule("Clair", 0.085, (x, -0.2, z), (1, 0.7, 1), 16, 10)
    face("Metal", [(-0.34, -0.1), (0.34, -0.1), (0.24, 0.2), (-0.24, 0.2)], 0.3, 0, -0.08, 0.86, 0, 0.05, 3)


def argent():
    deux(lambda s: aile(s, 2, 0.85, 0.6, -0.1, 4, 22))
    bouclier(POINTU)
    gemme(0, 0.86, 0.17)
    deux(lambda s: boule("Clair", 0.08, (s * 0.74, -0.2, 0.62), (1, 0.7, 1), 16, 10))


def gold():
    deux(laurier)
    bouclier(LARGE)
    couronne(0.92, 0.42)
    gemme(0, -1.05, 0.14)


def platine():
    deux(lambda s: aile(s, 3, 1.12, 0.6, -0.12, 0, 20))
    bouclier(LARGE)
    gemme(0, 0.95, 0.22, cotes=4, haut=1.5)
    deux(lambda s: gemme(s * 0.82, 0.66, 0.1))


def diamant():
    for i, (t, h, r) in enumerate(((90, 0.75, 0.17), (62, 1.0, 0.2), (36, 1.02, 0.2), (112, 0.62, 0.15))):
        deux(lambda s: cristal("Cristal" if i % 2 else "Gemme", s * 0.5, 0.12, r, h + 0.42, s * t, 0.12 + i * 0.04))
    bouclier(TAILLE)
    gemme(0, 0.95, 0.27, cotes=8, haut=1.15)
    deux(lambda s: cristal("Gemme", s * 0.32, 0.86, 0.1, 0.44, s * 22, -0.05))
    gemme(0, -1.1, 0.13, cotes=4, haut=1.6)


def maitre():
    for i in range(3):
        deux(lambda s: lame("Metal" if i % 2 == 0 else "Clair", s, 0.55, 0.45 - i * 0.42, 1.2 - i * 0.16, 0.36, 48 - i * 34, 0.12 + i * 0.05))
    bouclier(HERISSE, biseau=0.045)
    # deux cornes
    def corne(s):
        trait("Clair", (s * 0.38, 0, 0.85), (s * 0.72, -0.04, 1.2), 0.16, 14, 0.11)
        trait("Clair", (s * 0.715, -0.04, 1.19), (s * 0.62, -0.06, 1.62), 0.11, 14, 0.008)
    deux(corne)
    gemme(0, 0.98, 0.25, cotes=5, haut=1.35)
    deux(lambda s: gemme(s * 0.8, 0.12, 0.1))


def legende():
    # ailes de dragon : trois doigts et la peau entre eux
    def dragon(s):
        doigts = [(1.62, 1.12), (1.86, 0.3), (1.52, -0.45)]
        o = (0.55, 0.1)
        creux = [(1.36, 0.42), (1.3, -0.12)]
        pts = [o, doigts[2], creux[1], doigts[1], creux[0], doigts[0]]
        pts = pts if s > 0 else [(-x, y) for x, y in reversed(pts)]
        face("Gemme", pts, 0.05, 0, 0.16, 0, 0, 0.01, 1)
        for x, z in doigts:
            trait("Metal", (s * o[0], 0.1, o[1]), (s * x, 0.1, z), 0.1, 12, 0.015)
        trait("Clair", (s * 0.62, 0.05, 0.4), (s * 0.95, 0.05, 1.02), 0.09, 12, 0.06)
        trait("Clair", (s * 0.95, 0.05, 1.0), (s * 1.02, 0.05, 1.5), 0.07, 12, 0.006)
    deux(dragon)
    bouclier(HERISSE, biseau=0.045)
    flamme = [(-0.3, 0), (0.3, 0), (0.4, 0.3), (0.2, 0.46), (0.24, 0.74), (0.02, 1.0), (-0.06, 0.62), (-0.26, 0.78), (-0.24, 0.42), (-0.42, 0.3)]
    face("Lueur", flamme, 0.2, 0, -0.08, 0.82, 0, 0.02, 2)
    face("Clair", [(x * 0.5, y * 0.55) for x, y in flamme], 0.26, 0, -0.1, 0.86, 0, 0.01, 1)
    deux(lambda s: gemme(s * 0.72, 0.68, 0.12, cotes=4, haut=1.4))
    gemme(0, -1.1, 0.15, cotes=4, haut=1.5)


def divin():
    for i in range(16):  # les rayons
        a = i * 22.5
        l = 1.95 if i % 2 == 0 else 1.6
        face("Lueur", [(-0.07, 0.9), (0.07, 0.9), (0.0, l)], 0.04, 0, 0.42, 0.1, a, 0.005, 1)
    deux(lambda s: aile(s, 5, 1.5, 0.55, -0.32, -8, 18, ("Clair", "Metal"), 0.36))
    anneau("Lueur", 1.32, 0.045, Matrix.Translation((0, 0.32, 0.1)) @ FACE, 64, 10)
    bouclier(LARGE)
    couronne(0.92, 0.62)
    # une étoile au milieu : pas de division chez les Divins
    face("Lueur", etoile(0.56, 0.22, 4), 0.22, 0, -0.24, -0.06, 0, 0.05, 3)
    face("Clair", etoile(0.34, 0.16, 4, 45), 0.2, 0, -0.24, -0.06, 0, 0.04, 2)
    gemme(0, -0.06, 0.13, -0.36, cotes=8, haut=1)
    gemme(0, -1.12, 0.17, cotes=4, haut=1.5)


def top():
    deux(lambda s: laurier(s, "Clair", 1.3))
    for i in range(12):
        face("Lueur", [(-0.06, 0.9), (0.06, 0.9), (0.0, 1.62)], 0.04, 0, 0.42, 0.05, i * 30 + 15, 0.005, 1)
    tube("Metal", 1.02, 1.02, 0.34, FACE @ pose(), 64, 0.09, 4)
    tube("Clair", 0.86, 0.86, 0.12, Matrix.Translation((0, -0.17, 0)) @ FACE, 64, 0.03)
    tube("Fond", 0.79, 0.79, 0.14, Matrix.Translation((0, -0.19, 0)) @ FACE, 64, 0.03)
    couronne(0.86, 0.72)
    gemme(0, -1.02, 0.18, cotes=4, haut=1.4)


CADRE = {"Bronze": 2.75, "Argent": 3.15, "Or": 3.1, "Platine": 3.5, "Diamant": 3.5, "Maitre": 3.6, "Legende": 3.95, "Divin": 4.0, "Top": 3.35}  # largeur de l'image

# nom : (fabrique, métal, clair, fond, gemme, lueur)
RANGS = {
    "Bronze": (bronze, "a8592a", "f0a672", "4a1c0c", "ff9a4a", "ffb070"),
    "Argent": (argent, "8c9bb8", "f2f6ff", "22304e", "6fc4ff", "cfe6ff"),
    "Or": (gold, "f0a012", "ffe58a", "5a2606", "ff3b4a", "fff0a0"),
    "Platine": (platine, "1fa596", "c9fff2", "064238", "4dffd8", "aafff0"),
    "Diamant": (diamant, "2a78e8", "c4eaff", "0a2468", "5ad2ff", "b0f0ff"),
    "Maitre": (maitre, "7a2ee0", "dcb4ff", "32106a", "ff5cf4", "e0a8ff"),
    "Legende": (legende, "c01a30", "ffc27a", "58080f", "ff4a1e", "ff9a1e"),
    "Divin": (divin, "ff3fae", "fff3c8", "5e0c58", "7af0ff", "ffe27a"),
    "Top": (top, "ffab14", "fff2b0", "5e2a04", "ff3048", "ffe27a"),
}


def lineaire(h):
    return [((int(h[i:i + 2], 16) / 255 + 0.055) / 1.055) ** 2.4 if int(h[i:i + 2], 16) > 10 else int(h[i:i + 2], 16) / 3295 for i in (0, 2, 4)] + [1]


def matiere(nom, couleur, metal, rugueux, lueur=0.0):
    m = bpy.data.materials.new(nom)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = lineaire(couleur)
    b.inputs["Metallic"].default_value = metal
    b.inputs["Roughness"].default_value = rugueux
    b.inputs["Emission Color"].default_value = lineaire(couleur)
    b.inputs["Emission Strength"].default_value = lueur
    return m


def scene(cote):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples, sc.cycles.use_denoising = 40, True
    sc.cycles.max_bounces = 5
    sc.render.film_transparent = True
    sc.render.resolution_x = sc.render.resolution_y = cote
    sc.render.image_settings.file_format, sc.render.image_settings.color_mode = "PNG", "RGBA"
    sc.view_settings.view_transform = "Standard"
    monde = bpy.data.worlds.new("m")
    sc.world = monde
    monde.use_nodes = True
    monde.node_tree.nodes["Background"].inputs[0].default_value = (0.42, 0.46, 0.62, 1)
    monde.node_tree.nodes["Background"].inputs[1].default_value = 0.75
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    cam.data.type, cam.data.ortho_scale = "ORTHO", 4.0
    cam.location, cam.rotation_euler = (0, -10, 0.1), (math.radians(90), 0, 0)
    sc.camera = cam
    for ou, force, t, c in (((-4, -5, 6), 520, 3, (1, 0.97, 0.9)), ((5, -5, 1), 170, 4, (0.75, 0.85, 1)), ((0, -3, -6), 130, 4, (1, 0.7, 0.95)), ((0, 5, 5), 500, 3, (1, 1, 1))):
        l = bpy.data.lights.new("l", "AREA")
        l.energy, l.size, l.color = force, t, c
        ob = bpy.data.objects.new("l", l)
        ob.location = ou
        ob.rotation_euler = Vector(ou).to_track_quat("Z", "Y").to_euler()
        sc.collection.objects.link(ob)


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:]
    dossier, cote, noms = os.path.abspath(args[0]), int((args[1:] or ["512"])[0]), args[2:] or list(RANGS)
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob)
    scene(cote)
    for nom in noms:
        fabrique, metal, clair, fond, gem, lueur = RANGS[nom]
        outils.MODELES.clear()
        modele(nom)
        fabrique()
        objets = outils.fusionne()
        mats = {
            "Metal": matiere("Metal", metal, 0.75, 0.28, 0.12), "Clair": matiere("Clair", clair, 0.6, 0.25, 0.12), "Fond": matiere("Fond", fond, 0.55, 0.38, 0.5),
            "Gemme": matiere("Gemme", gem, 0.1, 0.1, 0.55), "Cristal": matiere("Cristal", clair, 0.15, 0.08, 0.3), "Lueur": matiere("Lueur", lueur, 0, 0.4, 0.9),
        }
        for (_, m), ob in objets.items():
            ob.data.materials.append(mats[m])
        bpy.context.scene.camera.data.ortho_scale = CADRE[nom]
        bpy.context.scene.render.filepath = os.path.join(dossier, nom + ".png")
        bpy.ops.render.render(write_still=True)
        print("FAIT", nom)
        for ob in objets.values():
            bpy.data.objects.remove(ob)
