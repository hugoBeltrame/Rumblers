"""Les supporters des gradins et les oiseaux de l'étourdissement : modèles ET animations.
Lancer : blender -b --factory-startup --python tools/blender/supporters.py -- <sortie.glb> [planche.png]
Écrit aussi src/shared/ScenePoses.luau (les animations, image par image).

Une pièce s'appelle « Morceau-couleur » : les couleurs vont dans une seule petite image, un morceau = un seul MeshPart.
Pieds en z = 0, devant vers +y."""
import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import outils
from outils import anneau, boule, etoile, modele, pose, trait

ICI = os.path.dirname(os.path.abspath(__file__))
COULEURS = {
    "peauA": "F2B98C", "peauB": "8D5A3B", "peauC": "FFD9B8", "peauD": "C98A5E", "noir": "15151F", "blanc": "F6F6FF",
    "rose": "FF3DA0", "cyan": "27D3FF", "jaune": "FFD23C", "violet": "8A46FF", "orange": "FF8A2A", "vert": "3DE07A",
    "rouge": "FF3B47", "bleu": "2F5BFF", "jean": "2B3A6B", "gris": "4A4D63", "brun": "5B3420", "bouche": "7A1626",
    "nuit": "23233D", "menthe": "B9FFE9",
}
CASES = 8  # la palette fait CASES x CASES carrés
EPAULE, COU = Vector((0.92, 0, 2.75)), Vector((0, 0, 3.05))


# Ils sont 250 dans les gradins : un seul biseau par arête suffit, vus de loin.
def boite(matiere, taille, ou, biseau=0.05, segments=1, **k):
    return outils.boite(matiere, taille, ou, biseau if biseau >= 0.08 else 0, 2 if segments > 2 else 1, **k)


def plaque(matiere, points, epaisseur, ou, *_):
    return outils.plaque(matiere, points, epaisseur, ou, 0)


def tube(matiere, r1, r2, h, ou, cotes=8, *_):
    return outils.tube(matiere, r1, r2, h, ou, cotes)


def corps(haut, bas, peau, pieds="blanc"):
    for s in (-1, 1):
        boite(f"Corps-{bas}", (0.62, 0.7, 1.25), (s * 0.38, 0, 0.8), 0.1, 1)
        boite(f"Corps-{pieds}", (0.68, 1.05, 0.34), (s * 0.38, 0.14, 0.17), 0.1, 1)
    boite(f"Corps-{haut}", (1.6, 0.98, 1.75), (0, 0, 2.16), 0.2, 2, haut=(1.05, 0.95))
    boite(f"Corps-{peau}", (0.5, 0.5, 0.3), (0, 0, 3.08), 0.05, 1)


def tete(peau, yeux=True):
    boite(f"Tete-{peau}", (1.42, 1.3, 1.3), (0, 0, 3.86), 0.3, 3)
    if yeux:
        for s in (-1, 1):
            boule("Tete-noir", 0.13, (s * 0.3, 0.65, 3.98), (0.9, 0.5, 1.5), 7, 5)
    boite("Tete-bouche", (0.58, 0.1, 0.34), (0, 0.63, 3.55), 0.05, 1, haut=(1.25, 1))
    boite("Tete-blanc", (0.6, 0.12, 0.09), (0, 0.63, 3.68), 0.02, 1)


def bras(cote, manche, peau, long=0.75):
    """Le bras pend de l'épaule ; l'animation le lève."""
    s = 1 if cote == "D" else -1
    n, x, z = f"Bras{cote}", s * (EPAULE.x + 0.1), EPAULE.z
    boite(f"{n}-{manche}", (0.5, 0.56, long), (x, 0, z - long / 2 + 0.2), 0.13, 1)
    boite(f"{n}-{peau}", (0.4, 0.44, 1.5 - long), (x, 0, z + 0.2 - long - (1.5 - long) / 2 + 0.05), 0.08, 1)
    boite(f"{n}-{peau}", (0.52, 0.56, 0.5), (x, 0, z - 1.45), 0.15, 2)
    return n, x, z - 1.45  # la main


def fan1():
    """Casquette et main géante en mousse."""
    modele("Supporter1")
    corps("rose", "jean", "peauA")
    boite("Corps-blanc", (0.7, 0.05, 0.7), (0, 0.5, 2.3), 0.04, 1)
    tete("peauA")
    boite("Tete-cyan", (1.52, 1.4, 0.55), (0, 0, 4.42), 0.22, 2, haut=(0.9, 0.9))
    boite("Tete-cyan", (1.3, 0.85, 0.13), (0, 0.95, 4.24), 0.06, 1)
    bras("G", "rose", "peauA")
    n, x, z = bras("D", "rose", "peauA")
    boite(f"{n}-jaune", (1.15, 0.5, 1.1), (x, 0, z - 0.35), 0.16, 2)
    boite(f"{n}-jaune", (0.42, 0.46, 1.25), (x - 0.2, 0, z - 1.35), 0.15, 2)
    boite(f"{n}-jaune", (0.36, 0.44, 0.7), (x + 0.66, 0, z - 0.4, 0, -35, 0), 0.13, 2)
    plaque(f"{n}-rouge", etoile(0.34, 0.15), 0.56, (x, 0, z - 0.35, 90, 0, 180), 0.02, 1)


def fan2():
    """Grosse perruque et lunettes étoile."""
    modele("Supporter2")
    corps("jaune", "violet", "peauB", "rouge")
    for z in (1.75, 2.3):
        boite("Corps-orange", (1.66, 1.02, 0.22), (0, 0, z), 0.03, 1)
    tete("peauB", yeux=False)
    for x, y, z, r in ((0, -0.15, 4.75, 0.95), (-0.75, -0.1, 4.4, 0.62), (0.75, -0.1, 4.4, 0.62), (0, -0.6, 4.2, 0.8), (-0.4, 0.3, 4.85, 0.55), (0.4, 0.3, 4.85, 0.55)):
        boule("Tete-brun", r, (x, y, z), (1, 1, 1), 8, 6)
    for s in (-1, 1):
        plaque("Tete-rose", etoile(0.38, 0.19), 0.12, (s * 0.36, 0.72, 3.98, 90, 0, 0), 0.02, 1)
    for c in "GD":
        bras(c, "jaune", "peauB", 0.55)


def fan3():
    """Crête de punk et écharpe."""
    modele("Supporter3")
    corps("nuit", "gris", "peauC", "noir")
    plaque("Corps-rouge", etoile(0.42, 0.2), 0.08, (0, 0.52, 2.15, 90, 0, 0), 0.02, 1)
    anneau("Corps-vert", 0.62, 0.2, (0, 0, 3.1), 10, 5, (1, 0.9, 1))
    boite("Corps-vert", (0.34, 0.16, 1.1), (0.35, 0.58, 2.5), 0.05, 1)
    boite("Corps-blanc", (0.36, 0.18, 0.2), (0.35, 0.58, 2.3), 0.03, 1)
    tete("peauC")
    for i in range(5):
        a = -30 + i * 32
        r = math.radians(a)
        boite("Tete-vert", (0.26, 0.5, 0.95), pose(0, 0.62 * math.cos(r + 0.9) , 4.45 + 0.12 * math.sin(i / 4 * math.pi), 32 - i * 20, 0, 0) @ pose(0, 0, 0.25), 0.06, 1, haut=(0.4, 0.35))
    for c in "GD":
        n, x, z = bras(c, "nuit", "peauC", 0.95)
        anneau(f"{n}-gris", 0.3, 0.1, (x, 0, z + 0.35), 8, 5)


def fan4():
    """Bonnet et deux bâtons lumineux."""
    modele("Supporter4")
    corps("cyan", "nuit", "peauD")
    boite("Corps-blanc", (1.66, 1.02, 0.3), (0, 0, 2.05), 0.03, 1)
    tete("peauD")
    boite("Tete-violet", (1.54, 1.42, 0.8), (0, -0.02, 4.55), 0.32, 3, haut=(0.8, 0.8))
    boite("Tete-blanc", (1.6, 1.48, 0.3), (0, 0, 4.28), 0.1, 1)
    boule("Tete-blanc", 0.32, (0, 0, 5.1), u=10, v=7)
    for c, couleur in (("G", "rose"), ("D", "menthe")):
        n, x, z = bras(c, "cyan", "peauD")
        tube(f"{n}-noir", 0.13, 0.13, 0.4, (x, 0, z - 0.4), 8)
        tube(f"{n}-{couleur}", 0.17, 0.17, 1.5, (x, 0, z - 1.3), 8, 0.06, 1)


def fan5():
    """Couettes et pompons."""
    modele("Supporter5")
    corps("blanc", "rose", "peauC", "rose")
    tube("Corps-rose", 1.15, 0.8, 0.65, (0, 0, 1.45), 12)
    plaque("Corps-rose", etoile(0.45, 0.2), 0.08, (0, 0.52, 2.35, 90, 0, 0), 0.02, 1)
    tete("peauC")
    boite("Tete-orange", (1.56, 1.35, 0.75), (0, -0.1, 4.5), 0.28, 3, haut=(0.85, 0.85))
    boite("Tete-orange", (1.5, 0.5, 1.2), (0, -0.55, 3.95), 0.2, 2)
    for s in (-1, 1):
        boule("Tete-cyan", 0.2, (s * 0.88, -0.1, 4.45), u=8, v=6)
        boule("Tete-orange", 0.42, (s * 1.18, -0.1, 4.05), (0.8, 0.9, 1.6), 10, 7)
    for c in "GD":
        n, x, z = bras(c, "blanc", "peauC", 0.5)
        for i in range(6):
            a = i * 2.4
            boule(f"{n}-{('rose', 'cyan')[i % 2]}", 0.36, (x + 0.33 * math.cos(a), 0.33 * math.sin(a), z - 0.25 + 0.3 * math.sin(i * 1.7)), u=6, v=4)


def fan6():
    """Casque à canettes et drapeau."""
    modele("Supporter6")
    corps("orange", "gris", "peauA", "noir")
    boite("Corps-blanc", (0.28, 1.02, 1.6), (0, 0, 2.16), 0.03, 1)
    tete("peauA")
    boite("Tete-rouge", (1.58, 1.46, 0.75), (0, 0, 4.5), 0.3, 3, haut=(0.85, 0.85))
    for s in (-1, 1):
        tube(f"Tete-{'vert' if s > 0 else 'bleu'}", 0.25, 0.25, 0.7, (s * 1.0, 0, 4.5), 10, 0.05, 1)
        trait("Tete-blanc", (s * 0.95, 0.2, 4.25), (s * 0.25, 0.72, 3.6), 0.05, 5)
    bras("G", "orange", "peauA")
    n, x, z = bras("D", "orange", "peauA")
    trait(f"{n}-gris", (x, 0, z + 0.4), (x, 0, z - 3.1), 0.08, 6)
    # le tissu ondule un peu
    for i in range(4):
        boite(f"{n}-{('violet', 'jaune')[i % 2]}", (0.52, 0.1, 1.35), (x + 0.3 + i * 0.49, 0.16 * math.sin(i * 1.7), z - 2.35, 0, 0, 18 * math.cos(i * 1.7)), 0.02, 1)


def oiseau():
    """Le petit oiseau qui tourne autour de la tête. 0,7 de long, il regarde vers +y."""
    modele("Oiseau")
    boule("Corps-jaune", 0.24, (0, 0, 0), (1, 1.2, 1), 14, 10)
    boule("Corps-jaune", 0.2, (0, 0.24, 0.2), u=14, v=10)
    boule("Corps-blanc", 0.17, (0, 0.06, -0.09), (0.95, 1.2, 0.9), 12, 8)
    tube("Corps-orange", 0.08, 0.0, 0.2, (0, 0.5, 0.18, -90, 0, 0), 8)
    for s in (-1, 1):
        boule("Corps-noir", 0.05, (s * 0.12, 0.38, 0.26), (0.7, 0.8, 1.3), 8, 6)
        boite("Corps-jaune", (0.09, 0.32, 0.05), pose(s * 0.06, -0.36, 0.06, -20, 0, s * 14), 0.02, 1)
        boite("Corps-orange", (0.04, 0.05, 0.12), (s * 0.09, 0, -0.26), 0.01, 1)
        n = "AileD" if s > 0 else "AileG"
        boule(f"{n}-orange", 0.2, (s * 0.36, -0.02, 0.06), (1.15, 0.75, 0.22), 10, 6)
        boule(f"{n}-jaune", 0.14, (s * 0.28, 0.02, 0.09), (1.15, 0.8, 0.22), 10, 6)
    boite("Corps-jaune", (0.05, 0.06, 0.16), pose(0, 0.2, 0.42, 25), 0.02, 1)


def palette():
    cote = 64
    image = bpy.data.images.new("Palette", cote, cote)
    pixels = [1.0] * (cote * cote * 4)
    pas = cote // CASES
    for i, code in enumerate(COULEURS.values()):
        rgb = [int(code[k:k + 2], 16) / 255 for k in (0, 2, 4)]
        for y in range(pas):
            for x in range(pas):
                p = ((i // CASES * pas + y) * cote + i % CASES * pas + x) * 4
                pixels[p:p + 3] = rgb
    image.pixels = pixels
    image.pack()
    mat = bpy.data.materials.new("Palette")
    mat.use_nodes = True
    noeuds = mat.node_tree
    tex = noeuds.nodes.new("ShaderNodeTexImage")
    tex.image, tex.interpolation = image, "Closest"
    noeuds.links.new(tex.outputs["Color"], noeuds.nodes["Principled BSDF"].inputs["Base Color"])
    return mat


def assemble(mat):
    """Un objet par modèle et par morceau, chaque face pointée sur sa couleur."""
    deps = bpy.context.evaluated_depsgraph_get()
    sortie = {}
    codes = list(COULEURS)
    for nom, matieres in outils.MODELES.items():
        morceaux = {}
        for matiere, objets in matieres.items():
            morceau, couleur = matiere.split("-")
            i = codes.index(couleur)
            uv = ((i % CASES + 0.5) / CASES, (i // CASES + 0.5) / CASES)
            for ob in objets:
                me = bpy.data.meshes.new_from_object(ob.evaluated_get(deps))
                me.transform(ob.matrix_world)
                for couche in list(me.uv_layers):
                    me.uv_layers.remove(couche)
                couche = me.uv_layers.new(name="UV")
                for d in couche.data:
                    d.uv = uv
                me.materials.clear()
                me.materials.append(mat)
                neuf = bpy.data.objects.new("m", me)
                bpy.context.scene.collection.objects.link(neuf)
                morceaux.setdefault(morceau, []).append(neuf)
        for morceau, liste in morceaux.items():
            with bpy.context.temp_override(active_object=liste[0], object=liste[0], selected_editable_objects=liste, selected_objects=liste):
                bpy.ops.object.join()
            ob = liste[0]
            ob.data.set_sharp_from_angle(angle=math.radians(40))
            ob.name = ob.data.name = f"{nom}__{morceau}"
            sortie[(nom, morceau)] = ob
    for matieres in outils.MODELES.values():
        for objets in matieres.values():
            for ob in objets:
                bpy.data.objects.remove(ob)
    return sortie


# --- Les animations -------------------------------------------------------------------------------------------------
# Un squelette d'objets vides : Corps porte Tete, BrasG et BrasD. Clés : temps -> réglages, courbes Blender entre les deux.
# c = (x, y, z, penché, incliné, tourné) ; t = (penché, incliné, tourné) ; g, d = bras (levé vers l'avant, écarté, tourné)
def fan(c=(0, 0, 0, 0, 0, 0), t=(0, 0, 0), g=(10, 12, 0), d=(10, 12, 0)):
    return dict(c=c, t=t, g=g, d=d)


H = 165  # bras levés
CLIPS = {
    "Repos": (2.0, [
        (0, fan(c=(-0.08, 0, 0, 0, -2, -6), t=(-3, 3, -14), g=(18, 10, 0), d=(12, 12, 0))),
        (0.5, fan(c=(0, 0, 0.08, 0, 0, 0), t=(4, 0, 0), g=(12, 14, 0), d=(16, 12, 0))),
        (1.0, fan(c=(0.08, 0, 0, 0, 2, 6), t=(-3, -3, 14), g=(12, 12, 0), d=(18, 10, 0))),
        (1.5, fan(c=(0, 0, 0.08, 0, 0, 0), t=(4, 0, 0), g=(16, 12, 0), d=(12, 14, 0)))]),
    "Clap": (0.8, [
        (0, fan(c=(0, 0, 0, -4, 0, 0), t=(4, 0, 0), g=(92, -28, 0), d=(92, -28, 0))),
        (0.2, fan(c=(0, 0, 0.12, 0, 0, 0), t=(-6, 0, 0), g=(100, 22, 0), d=(100, 22, 0))),
        (0.4, fan(c=(0, 0, 0, -4, 0, 0), t=(4, 6, 0), g=(92, -28, 0), d=(92, -28, 0))),
        (0.6, fan(c=(0, 0, 0.12, 0, 0, 0), t=(-6, 0, 0), g=(100, 22, 0), d=(100, 22, 0)))]),
    "Vague": (1.6, [
        (0, fan(c=(-0.2, 0, 0, 0, -10, 0), t=(6, -6, 0), g=(H, 34, 0), d=(H, -8, 0))),
        (0.4, fan(c=(0, 0, 0.18, 0, 0, 0), t=(8, 0, 0), g=(H, 12, 0), d=(H, 12, 0))),
        (0.8, fan(c=(0.2, 0, 0, 0, 10, 0), t=(6, 6, 0), g=(H, -8, 0), d=(H, 34, 0))),
        (1.2, fan(c=(0, 0, 0.18, 0, 0, 0), t=(8, 0, 0), g=(H, 12, 0), d=(H, 12, 0)))]),
    "Poing": (0.8, [
        (0, fan(c=(0, 0, 0, -8, 0, 14), t=(6, 0, -10), g=(35, 20, 0), d=(95, 20, 0))),
        (0.27, fan(c=(0, 0, 0.3, 4, 0, -8), t=(10, 0, 6), g=(20, 26, 0), d=(178, 8, 0))),
        (0.47, fan(c=(0, 0, 0.1, 2, 0, -4), t=(8, 0, 4), g=(24, 24, 0), d=(168, 10, 0)))]),
    "Ooh": (1.2, [
        (0, fan(c=(0, -0.1, 0, 7, -3, 0), t=(8, -7, 0), g=(158, -26, 0), d=(158, -26, 0))),
        (0.3, fan(c=(0, -0.05, -0.03, 4, 0, 0), t=(2, 0, 0), g=(152, -26, 0), d=(152, -26, 0))),
        (0.6, fan(c=(0, -0.1, 0, 7, 3, 0), t=(8, 7, 0), g=(158, -26, 0), d=(158, -26, 0))),
        (0.9, fan(c=(0, -0.05, -0.03, 4, 0, 0), t=(2, 0, 0), g=(152, -26, 0), d=(152, -26, 0)))]),
    "Saut": (0.8, [
        (0, fan(c=(0, 0, -0.12, -12, 0, 0), t=(4, 0, 0), g=(70, 24, 0), d=(70, 24, 0))),
        (0.17, fan(c=(0, 0, 1.0, 2, -4, 0), t=(12, 0, 0), g=(170, 24, 0), d=(170, 24, 0))),
        (0.37, fan(c=(0, 0, 1.7, 6, 4, 0), t=(14, 0, 0), g=(172, 40, 0), d=(172, 40, 0))),
        (0.6, fan(c=(0, 0, 0.7, 0, 0, 0), t=(4, 0, 0), g=(150, 28, 0), d=(150, 28, 0)))]),
}


def vide(nom, ou, parent=None):
    ob = bpy.data.objects.new(nom, None)
    bpy.context.scene.collection.objects.link(ob)
    ob.location = ou
    if parent:
        ob.parent = parent
    return ob


def vers_roblox(m):
    """Matrice Blender -> (x, y, z, qx, qy, qz, qw) dans le repère Roblox."""
    l, q = m.to_translation(), m.to_quaternion()
    return [round(v, 3) + 0.0 for v in (l.x, l.z, -l.y, q.x, q.z, -q.y, q.w)]


def cuit(squelette, repos, duree, ips):
    """Joue l'action et note chaque morceau à chaque image."""
    sc = bpy.context.scene
    images = []
    for f in range(round(duree * ips)):
        t = f / ips * sc.render.fps
        sc.frame_set(int(t), subframe=t - int(t))
        images.append([vers_roblox(ob.matrix_world @ repos[ob.name]) for ob in squelette])
    return images


def anime_fans():
    bassin = vide("Corps", (0, 0, 0))
    tete_ = vide("Tete", COU, bassin)
    gauche, droite = (vide(n, (s * EPAULE.x, 0, EPAULE.z), bassin) for n, s in (("BrasG", -1), ("BrasD", 1)))
    os_ = [bassin, tete_, gauche, droite]
    bpy.context.view_layer.update()
    repos = {ob.name: ob.matrix_world.inverted() for ob in os_}
    r = math.radians
    sortie = {}
    for nom, (duree, cles) in CLIPS.items():
        for ob in os_:
            ob.animation_data_clear()
            ob.animation_data_create().action = bpy.data.actions.new(f"{nom}_{ob.name}")
        # la boucle : un tour avant et un tour après, pour que les courbes se rejoignent
        for tour in (-1, 0, 1):
            for t, k in cles:
                f = (t + tour * duree) * bpy.context.scene.render.fps
                x, y, z, p, i, v = k["c"]
                bassin.location, bassin.rotation_euler = (x, y, z), (r(p), r(i), r(v))
                tete_.rotation_euler = tuple(map(r, k["t"]))
                for ob, s, (leve, ecarte, tourne) in ((gauche, 1, k["g"]), (droite, -1, k["d"])):
                    # écarté se fait après levé, pour que le bras parte bien sur le côté
                    m = Matrix.Rotation(r(ecarte * s * (1 if leve < 90 else -1)), 3, "Y" if leve < 60 or leve > 130 else "Z") @ Matrix.Rotation(r(leve), 3, "X")
                    ob.rotation_mode = "QUATERNION"
                    q = m.to_quaternion()
                    if ob.rotation_quaternion.dot(q) < 0:
                        q.negate()
                    ob.rotation_quaternion = q
                    ob.keyframe_insert("rotation_quaternion", frame=f)
                bassin.keyframe_insert("location", frame=f)
                bassin.keyframe_insert("rotation_euler", frame=f)
                tete_.keyframe_insert("rotation_euler", frame=f)
        sortie[nom] = cuit(os_, repos, duree, 15)
    return ["Corps", "Tete", "BrasG", "BrasD"], sortie


def anime_oiseau():
    """Un tour de tête en 1,2 s ; les deux autres oiseaux jouent la même chose décalée d'un tiers."""
    centre = vide("Corps", (0, 0, 0))
    ailes = [vide(n, (s * 0.18, 0, 0.06), centre) for n, s in (("AileG", -1), ("AileD", 1))]
    os_ = [centre, *ailes]
    bpy.context.view_layer.update()
    repos = {"Corps" : Matrix(), **{a.name: a.matrix_world.inverted() for a in ailes}}
    repos = {ob.name: repos[ob.name.split(".")[0]] for ob in os_}
    n, duree, rayon = 36, 1.2, 1.55
    for f in range(-3, n + 4):
        a = f / n * 2 * math.pi
        centre.location = (math.cos(a) * rayon, math.sin(a) * rayon, 0.16 * math.sin(a * 3))
        centre.rotation_euler = (math.radians(8 * math.cos(a * 3)), math.radians(-22), a)
        for ob, s in zip(ailes, (1, -1)):
            ob.rotation_euler = (0, math.radians(s * (12 + 48 * math.cos(f / 6 * 2 * math.pi))), 0)
        for ob in os_:
            ob.keyframe_insert("rotation_euler", frame=f * 2)
        centre.keyframe_insert("location", frame=f * 2)
    return ["Corps", "AileG", "AileD"], {"Tour": cuit(os_, repos, duree, 30)}


def ecrit(chemin, groupes):
    lignes = ["--!strict", "-- stylua: ignore start", "-- Créé par tools/blender/supporters.py. Ne pas modifier à la main.",
              "-- Une image : pour chaque morceau, dans l'ordre, x, y, z puis le quaternion x, y, z, w.", "return {"]
    for nom, ips, (morceaux, clips) in groupes:
        lignes.append(f"\t{nom} = {{ Rate = {ips}, Pieces = {{ " + ", ".join(f'"{m}"' for m in morceaux) + " }, Clips = {")
        for clip, images in clips.items():
            lignes.append(f"\t\t{clip} = {{")
            for image in images:
                lignes.append("\t\t\t{ " + ", ".join(f"{v:g}" for piece in image for v in piece) + " },")
            lignes.append("\t\t},")
        lignes.append("\t} },")
    lignes.append("}")
    with open(chemin, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lignes) + "\n")


def planche(objets, fichier, groupes):
    """Chaque supporter dans une pose différente, plus l'oiseau."""
    sc = bpy.context.scene
    _, _, (morceaux, clips) = groupes[0]
    vus = []
    def place(nom, x, y, clip, i, noms, echelle=1.0):
        for k, m in enumerate(noms):
            src = objets[(nom, m)]
            ob = src.copy()
            sc.collection.objects.link(ob)
            v = clip[i % len(clip)][k]
            q = Matrix.Identity(4)
            from mathutils import Quaternion
            q = Quaternion((v[6], v[3], -v[5], v[4])).to_matrix().to_4x4()
            ob.matrix_world = Matrix.Translation((x, y, 0)) @ Matrix.Scale(echelle, 4) @ Matrix.Translation((v[0], -v[2], v[1])) @ q
            vus.append(ob)
    for l, i in ((0, 0), (1, 4)):
        for n, clip in enumerate(CLIPS):
            place(f"Supporter{n + 1}", -n * 5 + 12.5, -l * 9, clips[clip], i, morceaux)
    for n in range(3):
        place("Oiseau", 0, 7, groupes[1][2][1]["Tour"], n * 12, groupes[1][2][0], 1.6)
    for ob in objets.values():
        ob.hide_render = True
    for ob in vus:
        ob.hide_render = False
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    d = Vector((0.12, 1, 0.55)).normalized()
    cam.data.type, cam.data.ortho_scale = "ORTHO", 33
    cam.location = Vector((0, -2, 2.5)) + d * 60
    cam.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    sc.camera = cam
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.display.shading.light, sc.display.shading.color_type, sc.display.shading.show_shadows = "STUDIO", "TEXTURE", True
    sc.render.resolution_x, sc.render.resolution_y = 1800, 900
    sc.render.filepath = fichier
    bpy.ops.render.render(write_still=True)
    for ob in vus:
        bpy.data.objects.remove(ob)


if __name__ == "__main__":
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob)
    arguments = sys.argv[sys.argv.index("--") + 1:]
    bpy.context.scene.render.fps = 60
    for fabrique in (fan1, fan2, fan3, fan4, fan5, fan6, oiseau):
        fabrique()
    objets = assemble(palette())
    groupes = [("Supporters", 15, anime_fans()), ("Oiseaux", 30, anime_oiseau())]
    ecrit(os.path.join(ICI, "..", "..", "src", "shared", "ScenePoses.luau"), groupes)
    par_modele = {}
    for (nom, _), ob in objets.items():
        ob.data.calc_loop_triangles()
        par_modele[nom] = par_modele.get(nom, 0) + len(ob.data.loop_triangles)
    print("TRIANGLES", par_modele)
    if len(arguments) > 1:
        planche(objets, os.path.abspath(arguments[1]), groupes)
    for ob in list(bpy.data.objects):
        if ob not in objets.values():
            bpy.data.objects.remove(ob)
    bpy.ops.mesh.primitive_cube_add(size=1)
    bpy.context.object.name = bpy.context.object.data.name = "Repere"
    bpy.ops.export_scene.gltf(filepath=os.path.abspath(arguments[0]), export_format="GLB", export_yup=True, export_apply=True, export_animations=False)
