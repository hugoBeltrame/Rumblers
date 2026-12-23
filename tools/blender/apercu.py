"""Une planche d'images des modèles, pour les regarder sans ouvrir Roblox."""
import math
import bpy
from mathutils import Vector

TEINTES = {
    "Tissu": (.75, .7, .6), "Bande": (.5, .1, .1), "Metal": (.85, .62, .2), "Gemme": (.9, .1, .2), "Pointes": (.85, .62, .2), "Doigts": (.12, .12, .15),
    "Coque": (.25, .27, .32), "MotifA": (1, .5, .05), "MotifB": (1, .5, .05), "MotifC": (.1, .7, 1), "Cuir": (.1, .09, .1), "Peau": (.35, .22, .16),
    "Sangle": (.4, .05, .08), "Joint": (.1, .1, .13), "Plaque": (.75, .78, .85), "Neon": (.1, .9, 1), "Bord": (.95, .95, .95), "Manche": (.7, .08, .1),
    "Logo": (1, .8, .2), "Ecailles": (.55, .05, .08), "Corne": (.9, .75, .45), "Lueur": (1, .55, .1), "Blanc": (.93, .93, .97), "Or": (1, .72, .2),
    "Plumes": (.98, .98, 1), "Roche": (.2, .18, .28), "Cristal": (.6, .3, 1), "Noir": (.06, .06, .1), "Bois": (.45, .27, .13), "Ecran": (.1, .5, .8),
}


def planche(objets, fichier, colonnes, ecart, vue=(1, 0.9, 0.35), largeur=1500):
    """objets : {(modèle, matière): objet}"""
    sc = bpy.context.scene
    noms = list(dict.fromkeys(n for n, _ in objets))
    for (nom, mat), ob in objets.items():
        i = noms.index(nom)
        d = Vector(vue).normalized()
        cote = Vector((-d.y, d.x, 0)).normalized()
        haut = d.cross(cote)
        ob.location = cote * (i % colonnes) * ecart - haut * (i // colonnes) * ecart
        base = mat.split("_")[-1]
        r, g, b = TEINTES.get(base, (.6, .6, .6))
        ob.color = (r, g, b, 1)
    lignes = (len(noms) - 1) // colonnes + 1
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = ecart * max(colonnes, lignes * 1.0)
    d = Vector(vue).normalized()
    cote = Vector((-d.y, d.x, 0)).normalized()
    haut = d.cross(cote)
    centre = cote * (colonnes - 1) * ecart / 2 - haut * (lignes - 1) * ecart / 2
    cam.location = centre + d * 60
    cam.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    cam.data.clip_end = 300
    sc.camera = cam
    sc.render.engine = "BLENDER_WORKBENCH"
    sh = sc.display.shading
    sh.light, sh.color_type, sh.show_cavity, sh.show_shadows = "STUDIO", "OBJECT", True, True
    sc.render.resolution_x, sc.render.resolution_y = largeur, int(largeur * lignes / colonnes)
    sc.render.filepath = fichier
    bpy.ops.render.render(write_still=True)
    for ob in objets.values():
        ob.location = (0, 0, 0)
