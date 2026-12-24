"""Petites fonctions pour modeler dans Blender : chaque pièce est rangée par modèle et par matière.
Repère : x = droite, y = devant (−z dans Roblox), z = haut. 1 unité = 1 stud."""
import math
import bpy
import bmesh
from mathutils import Matrix, Vector

MODELES = {}  # nom du modèle -> {matière: [objets]}
_nom = [None]
_coupe = [None]  # gants : au-dessus de cette hauteur, la pièce suit l'avant-bras et pas la main


def modele(nom, coupe=None):
    _nom[0], _coupe[0] = nom, coupe
    MODELES[nom] = {}


def _range(ob, matiere):
    if _coupe[0] is not None and not matiere.startswith("Poignet_") and ob.matrix_world.translation.z >= _coupe[0]:
        matiere = "Poignet_" + matiere
    MODELES[_nom[0]].setdefault(matiere, []).append(ob)
    return ob


def _objet(bm, matiere, place=None, lisse=True, biseau=0.0, segments=3):
    me = bpy.data.meshes.new("piece")
    bm.normal_update()
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new("piece", me)
    bpy.context.scene.collection.objects.link(ob)
    if place is not None:
        ob.matrix_world = place
    if biseau > 0:
        m = ob.modifiers.new("b", "BEVEL")
        m.width, m.segments, m.limit_method, m.angle_limit = biseau, segments, "ANGLE", math.radians(35)
        m.harden_normals = False
    for p in me.polygons:
        p.use_smooth = lisse
    return _range(ob, matiere)


def pose(x=0, y=0, z=0, rx=0, ry=0, rz=0):
    r = Matrix.Rotation(math.radians(rz), 4, "Z") @ Matrix.Rotation(math.radians(ry), 4, "Y") @ Matrix.Rotation(math.radians(rx), 4, "X")
    return Matrix.Translation((x, y, z)) @ r


def boite(matiere, taille, ou, biseau=0.05, segments=3, haut=(1, 1), decale=(0, 0)):
    """haut : rétrécit la face du dessus. decale : la pousse sur x, y."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1)
    for v in bm.verts:
        v.co = Vector((v.co.x * taille[0], v.co.y * taille[1], v.co.z * taille[2]))
        if v.co.z > 0:
            v.co.x, v.co.y = v.co.x * haut[0] + decale[0], v.co.y * haut[1] + decale[1]
    return _objet(bm, matiere, ou if isinstance(ou, Matrix) else pose(*ou), biseau=biseau, segments=segments)


def tube(matiere, r1, r2, h, ou, cotes=24, biseau=0.0, segments=2):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=cotes, radius1=r1, radius2=max(r2, 0.0001), depth=h)
    return _objet(bm, matiere, ou if isinstance(ou, Matrix) else pose(*ou), biseau=biseau, segments=segments, lisse=cotes > 8)


def pique(matiere, r, h, ou, cotes=10):
    """Une pointe : sa base est au point donné, elle monte vers +z local."""
    m = ou if isinstance(ou, Matrix) else pose(*ou)
    return tube(matiere, r, r * 0.06, h, m @ Matrix.Translation((0, 0, h / 2)), cotes)


def boule(matiere, r, ou, etire=(1, 1, 1), u=20, v=12):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=u, v_segments=v, radius=r)
    m = ou if isinstance(ou, Matrix) else pose(*ou)
    return _objet(bm, matiere, m @ Matrix.Diagonal((*etire, 1)))


def anneau(matiere, R, r, ou, cotes=28, fins=10, etire=(1, 1, 1)):
    bm = bmesh.new()
    rangs = []
    for i in range(cotes):
        a = i / cotes * 2 * math.pi
        rangs.append([
            bm.verts.new(((R + r * math.cos(b)) * math.cos(a), (R + r * math.cos(b)) * math.sin(a), r * math.sin(b)))
            for b in (j / fins * 2 * math.pi for j in range(fins))
        ])
    for i in range(cotes):
        for j in range(fins):
            a, b = rangs[i], rangs[(i + 1) % cotes]
            bm.faces.new((a[j], b[j], b[(j + 1) % fins], a[(j + 1) % fins]))
    m = ou if isinstance(ou, Matrix) else pose(*ou)
    return _objet(bm, matiere, m @ Matrix.Diagonal((*etire, 1)))


def plaque(matiere, points, epaisseur, ou, biseau=0.03, segments=2):
    """Une forme plate découpée : points (x, y) dans le sens inverse des aiguilles, épaisse sur z."""
    bm = bmesh.new()
    bas = [bm.verts.new((x, y, -epaisseur / 2)) for x, y in points]
    haut = [bm.verts.new((x, y, epaisseur / 2)) for x, y in points]
    bm.faces.new(haut)
    bm.faces.new(list(reversed(bas)))
    n = len(points)
    for i in range(n):
        bm.faces.new((bas[i], bas[(i + 1) % n], haut[(i + 1) % n], haut[i]))
    bm.normal_update()  # sans ça, une forme creuse est mal découpée
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return _objet(bm, matiere, ou if isinstance(ou, Matrix) else pose(*ou), biseau=biseau, segments=segments, lisse=False)


def trait(matiere, a, b, r, cotes=8, r2=None):
    """Un tube entre deux points."""
    a, b = Vector(a), Vector(b)
    d = b - a
    m = Matrix.Translation((a + b) / 2) @ d.to_track_quat("Z", "Y").to_matrix().to_4x4()
    return tube(matiere, r, r if r2 is None else r2, d.length, m, cotes)


def etoile(R, r, n=5, tourne=90):
    return [
        ((R if i % 2 == 0 else r) * math.cos(math.radians(tourne) + i * math.pi / n), (R if i % 2 == 0 else r) * math.sin(math.radians(tourne) + i * math.pi / n))
        for i in range(2 * n)
    ]


def polygone(R, n, tourne=0):
    return [(R * math.cos(math.radians(tourne) + i / n * 2 * math.pi), R * math.sin(math.radians(tourne) + i / n * 2 * math.pi)) for i in range(n)]


def fusionne():
    """Applique les modificateurs et colle les pièces : un objet par modèle et par matière."""
    sortie = {}
    deps = bpy.context.evaluated_depsgraph_get()
    for nom, matieres in MODELES.items():
        for matiere, objets in matieres.items():
            bm = bmesh.new()
            for ob in objets:
                ev = ob.evaluated_get(deps)
                me = bpy.data.meshes.new_from_object(ev)
                me.transform(ob.matrix_world)
                if ob.matrix_world.determinant() < 0:
                    me.flip_normals()
                bm.from_mesh(me)
                bpy.data.meshes.remove(me)
            me = bpy.data.meshes.new(f"{nom}__{matiere}")
            bmesh.ops.triangulate(bm, faces=bm.faces)
            bm.to_mesh(me)
            bm.free()
            # Arêtes vives au-delà de 40° : lisse ailleurs
            me.set_sharp_from_angle(angle=math.radians(40))
            neuf = bpy.data.objects.new(me.name, me)
            bpy.context.scene.collection.objects.link(neuf)
            sortie[(nom, matiere)] = neuf
    for matieres in MODELES.values():
        for objets in matieres.values():
            for ob in objets:
                bpy.data.objects.remove(ob)
    return sortie


def miroir(ob, nom):
    me = ob.data.copy()
    me.transform(Matrix.Diagonal((-1, 1, 1, 1)))
    me.flip_normals()
    me.name = nom
    neuf = bpy.data.objects.new(nom, me)
    bpy.context.scene.collection.objects.link(neuf)
    return neuf
