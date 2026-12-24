"""Fabrique tous les modèles et les envoie dans un seul fichier .glb.
Lancer : blender -b --factory-startup --python tools/blender/exporter.py -- [seulement=passe] <fichier.glb>
Chaque objet s'appelle « Modèle__Matière ». Les gants existent en D (droite) et G (gauche)."""
import json
import os
import sys

import bpy
from mathutils import Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import beta
import caisses
import decor
import gants
import ouvertures
import outils
import passe

for ob in list(bpy.data.objects):
    bpy.data.objects.remove(ob)
voulu = next((a[10:] for a in sys.argv if a.startswith("seulement=")), None)
for groupe in (gants, caisses, decor, passe, beta):
    if voulu and groupe.__name__ != voulu:
        continue
    for fabrique in groupe.TOUS:
        fabrique()
total = 0
for (nom, matiere), ob in outils.fusionne().items():
    if nom.startswith("Gant"):
        gauche = outils.miroir(ob, f"{nom}G__{matiere}")
        if matiere == "Signe":  # une lettre : sans ça, elle serait à l'envers sur la main gauche
            gauche.data.transform(Matrix.Diagonal((1, -1, 1, 1)))
            gauche.data.flip_normals()
        ob.name = f"{nom}D__{matiere}"
    ob.data.name = ob.name
    mat = bpy.data.materials.new(ob.name)
    ob.data.materials.append(mat)
    n = len(ob.data.polygons)
    total += n
    assert n < 19000, (ob.name, n)
# Le repère : un cube de 1 stud à l'origine, pour retrouver l'échelle et la place de chaque pièce
bpy.ops.mesh.primitive_cube_add(size=1)
bpy.context.object.name = bpy.context.object.data.name = "Repere"
print("PIECES", len(bpy.data.objects), "TRIANGLES", total)
sortie = sys.argv[-1]
bpy.ops.export_scene.gltf(filepath=sortie, export_format="GLB", export_yup=True, export_apply=True, export_animations=False)
ouvertures.exporte()
