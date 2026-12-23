"""Vérifie que la peau (vert vif) ne traverse pas les gants quand le poignet se plie.
blender -b --factory-startup --python tools/blender/essai_poignet.py -- <planche.png> [coupe|colle] """
import os, sys, math
import bpy
from mathutils import Matrix
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import apercu, gants, outils
colle = sys.argv[-1] == "colle"  # colle : tout le gant suit la main, comme avant
for ob in list(bpy.data.objects): bpy.data.objects.remove(ob)
for f in gants.TOUS: f()
pieces = outils.fusionne()
def bloc(t, z):
    bpy.ops.mesh.primitive_cube_add(size=1); o = bpy.context.object; o.data.transform(Matrix.Diagonal((*t, 1))); o.data.transform(Matrix.Translation((0, 0, z))); return o
bras, main = bloc((1.001, 1.002, 1.118), 0.718), bloc((0.984, 1.028, 0.316), 0)
scene = {}
noms = list(dict.fromkeys(n for n, _ in pieces))
PLIS = [(0, 0), (35, 0), (-35, 0), (0, 35), (0, -35), (70, 0), (0, 70)]
for n in noms:
    for i, (rx, ry) in enumerate(PLIS):
        p = Matrix.Translation((0, 0, .158)) @ Matrix.Rotation(math.radians(rx), 4, "X") @ Matrix.Rotation(math.radians(ry), 4, "Y") @ Matrix.Translation((0, 0, -.158))
        def ajoute(o, mat, plie):
            me = o.data.copy()
            if plie: me.transform(p)
            c = bpy.data.objects.new(f"{n}{i}{mat}", me); bpy.context.scene.collection.objects.link(c); scene[(f"{n}{i}", mat)] = c
        for (m, mat), o in pieces.items():
            if m == n and mat.split("_")[-1] not in ("MotifB", "MotifC"): ajoute(o, mat, not colle and mat.startswith("Poignet_"))
        ajoute(bras, "x_Vert", True); ajoute(main, "y_Vert", False)
for o in [*pieces.values(), bras, main]: bpy.data.objects.remove(o)
apercu.TEINTES["Vert"] = (0, 1, 0)
apercu.planche(scene, sys.argv[-2], len(PLIS), 3.1, largeur=1700)
apercu.planche(scene, sys.argv[-2].replace(".png", "_b.png"), len(PLIS), 3.1, vue=(-1, -0.9, 0.2), largeur=1700)
