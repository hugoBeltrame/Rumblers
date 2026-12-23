#!/usr/bin/env python3
"""Fabrique le lobby et les arènes (maps/*.model.json). Lancer : python3 tools/build_maps.py

x = largeur, z = longueur, y = hauteur ; tout est en studs et posé sur le sol (y = 0).
Un saut normal monte de 6 studs, un jump pad d'autant qu'on veut (`rise`). `pair` ajoute aussi la copie tournée de 180°,
pour que les deux équipes aient exactement le même terrain.
"""
import json
import math
import random
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent / "maps"

WHITE = [0.93, 0.94, 0.96]
ARENA_WHITE = [0.69, 0.714, 0.8]  # plus sombre : dans les arènes, le blanc pur éblouit
ARENAS = ("Cube", "Diagonale", "Canyon", "Tours", "Colisee", "Pont", "Pyramide", "Labyrinthe", "Tutoriel")
FLOOR = [0.82, 0.84, 0.88]
BLUE = [0.45, 0.72, 1.0]  # murs conseillés pour le wall run
ORANGE = [1.0, 0.55, 0.15]  # jump pads
YELLOW = [1.0, 0.82, 0.2]  # tyroliennes
DARK = [0.35, 0.37, 0.43]
NAVY = [0.12, 0.17, 0.33]
CYAN = [0.25, 0.85, 1.0]
BLACK = [0.05, 0.05, 0.09]
STAND = [0.13, 0.12, 0.2]

# Les deux couleurs de néon de chaque map
NEONS = {
    "Lobby": ([0.15, 0.75, 1.0], [1.0, 0.2, 0.75]),
    "Entrainement": ([0.45, 0.35, 1.0], [0.1, 0.95, 0.9]),
    "Cube": ([0.1, 0.85, 1.0], [1.0, 0.15, 0.6]),
    "Diagonale": ([1.0, 0.5, 0.05], [0.65, 0.2, 1.0]),
    "Canyon": ([0.15, 1.0, 0.45], [0.1, 0.6, 1.0]),
    "Tours": ([1.0, 0.15, 0.25], [0.2, 0.4, 1.0]),
    "Colisee": ([1.0, 0.72, 0.2], [1.0, 0.2, 0.3]),
    "Pont": ([0.2, 0.55, 1.0], [0.85, 0.3, 1.0]),
    "Pyramide": ([0.7, 0.25, 1.0], [0.1, 0.9, 1.0]),
    "Labyrinthe": ([0.1, 1.0, 0.75], [1.0, 0.25, 0.7]),
    "Tutoriel": ([0.15, 0.8, 1.0], [1.0, 0.25, 0.7]),
}
# Le décor ne gêne ni les joueurs ni les coups
DECOR = dict(grid=False, CanCollide=False, CanQuery=False, CanTouch=False, CastShadow=False)

# Quadrillage du modèle « Baseplate » de Roblox Studio
GRID = "rbxassetid://6372755229"
FACES = ["Top", "Bottom", "Front", "Back", "Left", "Right"]


def rounded(values):
    return [round(v, 5) + 0.0 for v in values]


def rotation(yaw, pitch=0.0):
    """Matrice de rotation, lignes à la suite, comme CFrame.Angles(0, yaw, 0) * Angles(pitch, 0, 0)."""
    a, b = math.radians(yaw), pitch
    ca, sa, cb, sb = math.cos(a), math.sin(a), math.cos(b), math.sin(b)
    return [ca, sa * sb, sa * cb, 0, cb, -sb, -sa, ca * sb, ca * cb]


def sign(text, color=WHITE):
    """Texte sur la face arrière (+z) d'une pièce."""
    label = {
        "name": "Texte",
        "className": "TextLabel",
        "properties": {
            "Size": {"UDim2": [[1, 0], [1, 0]]},
            "BackgroundTransparency": 1,
            "FontFace": {
                "family": "rbxasset://fonts/families/Sarpanch.json", "weight": "Heavy", "style": "Normal",
            },
            "Text": text,
            "TextScaled": True,
            "TextColor3": color,
        },
    }
    return {
        "name": "Affiche",
        "className": "SurfaceGui",
        "properties": {"Face": "Back", "SizingMode": "PixelsPerStud", "PixelsPerStud": 20, "LightInfluence": 0},
        "children": [label],
    }


def mix(a, b, t):
    return rounded([x + (y - x) * t for x, y in zip(a, b)])


def attributes(values):
    kinds = {bool: "Bool", int: "Float64", float: "Float64", str: "String"}
    return {name: {kinds[type(value)]: value} for name, value in values.items()}


class Map:
    def __init__(self, name, attributes=None, origin=(0, 0)):
        """origin : position (x, z) dans le monde, pour une map posée directement dans le Workspace."""
        self.name, self.attributes, self.origin, self.parts = name, attributes, origin, []
        self.turned = False
        self.first, self.second = NEONS[name]
        self.wall_style, self.floor_style = dict(color=WHITE), dict(color=FLOOR)

    def pair(self, build):
        build()
        self.turned = True
        build()
        self.turned = False

    def part(self, name, size, position, yaw=0, color=WHITE, grid=True, pitch=0.0, wedge=False, tag=None,
             upright=False, attrs=None, grid_color=(0, 0, 0), grid_transparency=0.8, **props):
        """upright : cylindre posé à plat (Size = [hauteur, diamètre, diamètre])."""
        x, y, z = position
        if self.turned:
            x, z, yaw = -x, -z, yaw + 180
        properties = {
            "Anchored": True,
            "Size": rounded(size),
            "CFrame": rounded(
                [x + self.origin[0], y, z + self.origin[1]]
                + ([0, -1, 0, 1, 0, 0, 0, 0, 1] if upright else rotation(yaw, pitch))
            ),
            "Color": ARENA_WHITE if color == WHITE and self.name in ARENAS else color,
            "Material": "SmoothPlastic",
            "TopSurface": "Smooth",
            "BottomSurface": "Smooth",
            **props,
        }
        if tag:
            properties["Tags"] = [tag]
        if attrs:
            properties["Attributes"] = attributes(attrs)
        if upright:
            properties["Shape"] = "Cylinder"
        item = {"name": name, "className": "WedgePart" if wedge else "Part", "properties": properties}
        if grid:
            item["children"] = [
                {
                    "name": "Grille",
                    "className": "Texture",
                    "properties": {
                        "Face": face,
                        "Texture": GRID,
                        "Color3": list(grid_color),
                        "Transparency": grid_transparency,
                        "StudsPerTileU": 8,
                        "StudsPerTileV": 8,
                    },
                }
                for face in FACES
            ]
        self.parts.append(item)

    def write(self, text, color=WHITE):
        """Écrit sur la dernière pièce posée."""
        self.parts[-1].setdefault("children", []).append(sign(text, color))

    # --- Pièces simples ---
    def block(self, x, z, w, h, d, yaw=0, base=0, color=WHITE, name="Bloc"):
        self.part(name, [w, h, d], [x, base + h / 2, z], yaw, color)
        if name != "Pied":
            # Un filet de néon fait le tour du bas de chaque bloc
            neon = self.second if name == "MurWallRun" else self.first
            self.neon([w + 0.3, 0.35, d + 0.3], [x, base + 0.2, z], neon, yaw, name="Lisere")

    def ramp(self, x, z, w, h, length, yaw=0, base=0):
        """yaw 0 : monte vers +z. 180 : vers -z. 90 : vers +x. -90 : vers -x."""
        self.part("Rampe", [w, h, length], [x, base + h / 2, z], yaw, wedge=True)

    def arch(self, x, z, w, h, d, yaw=0, leg=3, top=2.5):
        a = math.radians(yaw)
        for side in (-1, 1):
            offset = side * (w - leg) / 2
            self.block(x + offset * math.cos(a), z - offset * math.sin(a), leg, h - top, d, yaw, name="Pied")
        self.block(x, z, w, top, d, yaw, base=h - top, name="Arche")

    def table(self, x, z, w, h, d, leg=4.5, top=3, base=0):
        for sx in (-1, 1):
            for sz in (-1, 1):
                self.block(x + sx * (w - leg) / 2, z + sz * (d - leg) / 2, leg, h - top, leg, base=base, name="Pied")
        self.block(x, z, w, top, d, base=base + h - top, name="Table")

    def wallrun(self, x, z, w, h, d, base=0):
        self.block(x, z, w, h, d, base=base, color=BLUE, name="MurWallRun")

    def jumppad(self, x, z, rise, base=0, size=7):
        """Un disque qui propulse dès qu'on marche dessus. rise : hauteur gagnée. base : hauteur du sol dessous."""
        self.part(
            "JumpPad", [0.6, size, size], [x, base + 0.3, z], color=BLACK, grid=False, upright=True, tag="JumpPad",
            attrs={"Hauteur": float(rise)},
        )
        self.neon([0.4, size + 0.8, size + 0.8], [x, base + 0.25, z], ORANGE, upright=True, name="AnneauPad")
        self.neon([0.64, size * 0.72, size * 0.72], [x, base + 0.32, z], ORANGE, upright=True, phase=0, name="AnneauPad")
        self.part("AnneauPad", [0.68, size * 0.6, size * 0.6], [x, base + 0.34, z], color=BLACK, upright=True, **DECOR)
        # Une flèche au milieu, et une colonne de lumière qui se voit de loin
        for side in (-1, 1):
            for back in (0, 1.3):
                self.neon_line(
                    [x + side * size * 0.17, base + 0.72, z + 0.9 - back], [x, base + 0.72, z - 0.1 - back], 0.32, WHITE,
                    name="FlechePad",
                )
        for i in range(4):
            width = size * (0.72 - i * 0.08)
            self.neon(
                [1.6, width, width], [x, base + 1.5 + i * 1.6, z], ORANGE, upright=True, name="LueurPad",
                Transparency=0.82 + i * 0.045,
            )

    def zipline(self, start, end, poles=(None, None)):
        """poles : hauteur du sol sous chaque bout, pour poser un poteau (None = pas de poteau)."""
        dx, dy, dz = (end[i] - start[i] for i in range(3))
        flat = math.hypot(dx, dz)
        length = math.hypot(flat, dy)
        middle = [(start[i] + end[i]) / 2 for i in range(3)]
        self.part(
            "Tyrolienne", [0.35, 0.35, length], middle, math.degrees(math.atan2(dx, dz)), YELLOW, False,
            pitch=-math.atan2(dy, flat), tag="Tyrolienne", CanCollide=False,
        )
        for point, ground in zip((start, end), poles):
            if ground is not None:
                height = point[1] - ground + 0.8
                self.part("Poteau", [1, height, 1], [point[0], ground + height / 2, point[2]], 0, DARK, False, CanCollide=False)

    # --- Décor de concert ---
    def neon(self, size, position, color, yaw=0, phase=None, name="Neon", **props):
        """phase : place dans la vague de lumière (0 à 1), animée par SceneEffects. None = toujours allumé."""
        animated = {} if phase is None else dict(tag="NeonAnime", attrs={"Phase": round(phase % 1, 3)})
        self.part(name, size, position, yaw, color, **{**DECOR, "Material": "Neon", **animated, **props})

    def neon_line(self, start, end, width, color, **props):
        """Un trait de néon entre deux points."""
        dx, dy, dz = (end[i] - start[i] for i in range(3))
        flat = math.hypot(dx, dz)
        self.neon(
            [width, width, math.hypot(flat, dy)], [(start[i] + end[i]) / 2 for i in range(3)], color,
            math.degrees(math.atan2(dx, dz)), pitch=-math.atan2(dy, flat), **props,
        )

    def light(self, position, color, reach=60, brightness=None):
        brightness = brightness or (0.6 if self.name in ARENAS else 1.2)
        self.part("Ambiance", [1, 1, 1], position, **DECOR, Transparency=1)
        self.parts[-1]["children"] = [{
            "name": "Lumiere", "className": "PointLight",
            "properties": {"Color": color, "Range": reach, "Brightness": brightness},
        }]

    def pyramid(self, x, z, base, height, ground=0, levels=12):
        """La pyramide de lumière : des étages noirs, un néon entre chaque, et les quatre arêtes."""
        step = height / levels
        for level in range(levels):
            size = base * (1 - level / levels)
            y = ground + level * step
            self.part("Pyramide", [size, step, size], [x, y + step / 2, z], color=BLACK, **DECOR)
            self.neon(
                [size + 0.5, 0.6, size + 0.5], [x, y + step - 0.45, z],
                mix(self.first, self.second, level / (levels - 1)), phase=level / levels, name="NeonPyramide",
            )
        top = [x, ground + height + step, z]
        edge = base / 2 * (1 + 1 / levels)
        for sx, sz in ((1, 1), (1, -1), (-1, 1), (-1, -1)):
            self.neon_line([x + sx * edge, ground, z + sz * edge], top, 0.9, self.second, name="Arete")

    def beams(self, x, y, z, count, spread, length=130):
        """Des faisceaux en éventail vers le ciel, qui se balancent."""
        for i in range(count):
            t = i / (count - 1) * 2 - 1
            angle = t * math.radians(50)
            start = [x + t * spread, y, z]
            end = [start[0] + math.sin(angle) * length, y + math.cos(angle) * length, z]
            self.neon_line(
                start, end, 1.6, self.first if i % 2 else self.second,
                tag="Faisceau", attrs={"Phase": round(i / count, 3)}, name="Faisceau", Transparency=0.8,
            )

    def projector(self, x, y, z, phase, color):
        """Projecteur qui se promène sur la map, animé par SceneLights."""
        self.part("Support", [3, 3, 3], [x, y + 2.2, z], color=BLACK, **DECOR)
        self.neon([2, 1.6, 2], [x, y, z], color, tag="Projecteur", attrs={"Phase": round(phase % 1, 3)}, name="Projecteur")

    def lasers(self, y, z, spread, count, shift=0.0):
        """Une rangée de lasers qui balayent la map, animés par SceneLights."""
        for i in range(count):
            x = (i / (count - 1) * 2 - 1) * spread
            self.neon(
                [0.8, 0.8, 0.8], [x, y, z], self.first if i % 2 else self.second,
                tag="Laser", attrs={"Phase": round((shift + i / count) % 1, 3)}, name="Laser",
            )

    def stadium(self, w, d, wall=24, thick=5, rows=7, crowd=260):
        """Autour de l'arène : une scène avec sa pyramide à chaque bout, des gradins pleins de chaque côté."""
        chance = random.Random(self.name)  # toujours le même tirage, pour que le fichier ne change pas
        edge_x, edge_z = w / 2 + thick + 5, d / 2 + thick + 5
        base = min(w * 0.62, 84)
        depth = 7
        self.part("SolStade", [w + 150, 1, d + 2 * base + 60], [0, -3, 0], color=BLACK, **DECOR)

        def stage():
            z = -(edge_z + base / 2 + 3)
            # Haute, pour qu'on voie la pyramide par-dessus les blocs de la map
            floor = 28
            self.part("Scene", [w + 10, floor + 2.5, base + 8], [0, floor / 2 - 1.25, z], color=BLACK, **DECOR)
            for i in range(3):
                self.neon([w + 10.4, 0.6, base + 8.4], [0, floor - 0.5 - i * 5, z], self.first, phase=-i / 12, name="BordScene")
            self.pyramid(0, z, base, max(base, 58), ground=floor)
            # Des barres façon égaliseur de chaque côté de la pyramide
            for side in (-1, 1):
                for i in range(6):
                    height = 14 + 18 * abs(math.sin(i * 1.9 + 1))
                    x = side * (base / 2 + 4 + i * (w / 2 - base / 2) / 6)
                    self.neon(
                        [1.6, height, 1.6], [x, floor + height / 2, z - base / 4],
                        mix(self.first, self.second, i / 5), phase=i / 6, name="Egaliseur",
                    )
            self.beams(0, floor, z - base / 3, 8, w / 2)
            self.lasers(wall + 6, -edge_z - 1, w * 0.4, 5, shift=0.1 if self.turned else 0)
            self.light([0, 20, -d / 2 + 16], self.second)

        def stand():
            length = d + 2 * thick
            for row in range(rows):
                x, top = edge_x + (row + 0.5) * depth, 8 + row * 5.5
                self.part("Gradin", [depth, top + 2.5, length], [x, top / 2 - 1.25, 0], color=STAND, **DECOR)
                self.neon(
                    [0.5, 0.5, length], [x - depth / 2, top, 0], mix(self.first, self.second, row / (rows - 1)),
                    phase=row / rows, name="BordGradin",
                )
                seats = crowd // (2 * rows)
                for seat in range(seats):
                    # Une place chacun, avec un petit décalage au hasard : personne n'est dans son voisin.
                    z = ((seat + 0.5 + chance.uniform(-0.3, 0.3)) / seats - 0.5) * 0.96 * length
                    height = chance.uniform(3.4, 4.8)
                    shade = chance.uniform(0.6, 1.4)
                    self.part(
                        "Public", [1.6, height, 2.4], [x, top + height / 2, z],
                        color=rounded([0.36 * shade, 0.33 * shade, 0.55 * shade]),
                        tag="Public", attrs={"Phase": round(chance.random(), 3)}, **DECOR,
                    )
                    if chance.random() < 0.35:
                        self.neon(
                            [0.4, 2.6, 0.4], [x - 0.6, top + height + 1, z + 1], chance.choice([self.first, self.second]),
                            phase=chance.random(), name="BatonLumineux",
                        )
            self.light([w / 2 - 14, 22, 0], self.first)

        def corner(z):
            x = edge_x + 6
            self.part("Pylone", [3, 62, 3], [x, 28, z], color=BLACK, **DECOR)
            self.neon([3.4, 14, 3.4], [x, 52, z], self.first, phase=0.5, name="NeonPylone")
            phase = (0.5 if self.turned else 0) + (0.25 if z > 0 else 0)
            self.projector(x - 3, 42, z, phase, self.first if z > 0 else self.second)
            if d > 200:
                # Une très grande map a besoin de plus de projecteurs
                self.projector(edge_x + 2, 48, z * 0.4, phase + 0.12, self.second if z > 0 else self.first)

        for build in (stage, stand, lambda: corner(edge_z + 4), lambda: corner(-edge_z - 4)):
            self.pair(build)

    def shell(self, w, d, wall=24, thick=5, ceiling=46, door=None, low=None, side_doors=None):
        """Sol, murs, et au-dessus des murs une barrière invisible pour ne pas sortir.
        door : (largeur, hauteur) d'une ouverture dans le mur du fond (-z).
        side_doors : pareil, au milieu des deux murs de côté.
        low : hauteur de la partie pleine ; au-dessus le mur est une vitre, aussi solide que lui."""
        self.part("Sol", [w, 2, d], [0, -1, 0], **self.floor_style)
        solid = low or wall

        def wall_part(size_x, size_z, x, z):
            self.part("Mur", [size_x, solid + 2, size_z], [x, solid / 2 - 1, z], **self.wall_style)
            if low:
                self.part(
                    "Vitre", [size_x, wall - low, size_z], [x, (wall + low) / 2, z], color=self.first, grid=False,
                    Transparency=0.93, CastShadow=False,
                )
            # Néons en haut et en bas du mur
            for y in (0.3, solid - 0.3):
                self.neon([size_x + 0.3, 0.5, size_z + 0.3], [x, y, z], self.first if y < 1 else self.second, name="Lisere")

        for side in (-1, 1):
            z = side * (d + thick) / 2
            if door and side == -1:
                width = (w + 2 * thick - door[0]) / 2
                for left in (-1, 1):
                    wall_part(width, thick, left * (door[0] + width) / 2, z)
                self.part("Mur", [door[0], wall - door[1], thick], [0, (wall + door[1]) / 2, z], **self.wall_style)
            else:
                wall_part(w + 2 * thick, thick, 0, z)
            x = side * (w + thick) / 2
            if side_doors:
                length = (d - side_doors[0]) / 2
                for end in (-1, 1):
                    wall_part(thick, length, x, end * (side_doors[0] + length) / 2)
                self.part("Mur", [thick, wall - side_doors[1], side_doors[0]], [x, (wall + side_doors[1]) / 2, 0], **self.wall_style)
            else:
                wall_part(thick, d, x, 0)
            hidden = dict(grid=False, Transparency=1, CanQuery=False, CastShadow=False)
            high = ceiling - wall
            self.part("Limite", [w + 2 * thick, high, thick], [0, wall + high / 2, side * (d + thick) / 2], **hidden)
            self.part("Limite", [thick, high, d], [side * (w + thick) / 2, wall + high / 2, 0], **hidden)
        self.part("Limite", [w, 2, d], [0, ceiling + 1, 0], grid=False, Transparency=1, CanQuery=False, CastShadow=False)

    def arena(self, w, d, low=10, **options):
        """Une map de combat au milieu de son stade."""
        self.shell(w, d, low=low, **options)
        self.stadium(w, d, wall=options.get("wall", 24))

    def room(self, x, z, w, d, h, side, thick=5):
        """Une salle avec un toit, collée au hall : `side` (-1 ou 1) dit de quel côté, ce mur-là reste ouvert."""
        self.part("SolSalle", [w, 2, d], [x, -1, z], **self.floor_style)
        self.part("Toit", [w + thick, 2, d + 2 * thick], [x + side * thick / 2, h + 1, z], **self.wall_style)
        walls = [([w, h + 2, thick], [x, h / 2 - 1, z + end * (d + thick) / 2]) for end in (-1, 1)]
        walls.append(([thick, h + 2, d + 2 * thick], [x + side * (w + thick) / 2, h / 2 - 1, z]))
        for size, position in walls:
            self.part("Mur", size, position, **self.wall_style)
        # Un filet de néon au pied et en haut des murs, à l'intérieur
        for y, color in ((0.3, self.first), (h - 0.4, self.second)):
            for end in (-1, 1):
                self.neon([w, 0.5, 0.4], [x, y, z + end * (d / 2 - 0.1)], color, name="Lisere")
            self.neon([0.4, 0.5, d], [x + side * (w / 2 - 0.1), y, z], color, name="Lisere")
        # Des lignes de lumière au plafond, qui avancent de l'entrée vers le fond
        for i in range(7):
            t = i / 6
            line = x - side * (w / 2 - 10) + side * t * (w - 20)
            self.neon([0.8, 0.3, d - 16], [line, h - 0.1, z], mix(self.first, self.second, t), phase=t * 0.9, name="NeonPlafond")

    def spawns(self, x, z):
        for team, side in ((1, 1), (2, -1)):
            self.part(
                f"Depart{team}", [4, 1, 4], [side * x, 3.5, side * z], grid=False,
                Transparency=1, CanCollide=False, CanQuery=False, CanTouch=False, CastShadow=False,
            )

    def model(self):
        model = {"className": "Model", "children": self.parts}
        if self.attributes:
            model["properties"] = {"Attributes": attributes(self.attributes)}
        return model

    def save(self):
        text = json.dumps(self.model(), ensure_ascii=False, separators=(",", ":"))
        (OUT / f"{self.name}.model.json").write_text(text.replace('{"name"', '\n{"name"') + "\n")


def cube():
    """Petite et nerveuse : une table au centre, tout est à portée de saut."""
    m = Map("Cube", {"JoueursMax": 2})
    m.arena(72, 96)
    m.table(0, 0, 22, 12, 22)

    def half():
        m.block(22, 0, 6, 9, 18)
        m.jumppad(15, 0, 15)
        m.arch(0, 25, 16, 10, 4)
        m.block(-22, 26, 16, 9, 6)
        m.ramp(-26, 36, 8, 9, 14, 180)
        m.arch(29, 24, 14, 9, 4)
        m.wallrun(35.8, 0, 0.4, 12, 44, base=3)

    m.pair(half)
    m.spawns(0, 42)
    return m


def diagonale():
    """Moyenne : des murets de travers cassent les lignes de vue, une tyrolienne longe chaque côté."""
    m = Map("Diagonale", {"JoueursMax": 6})
    m.arena(90, 130, wall=26)
    m.table(0, 0, 20, 12, 16)

    def half():
        m.block(20, 0, 12, 9, 8)
        m.block(39, 0, 12, 9, 8)
        m.jumppad(29.5, 0, 14, size=6)
        m.block(-13, 21, 20, 8, 5, 35)
        m.block(12, 27, 20, 8, 5, -35)
        m.block(2, 46, 22, 6, 7)
        m.arch(33, 44, 18, 12, 6)
        m.block(-36, 47, 12, 14, 10)
        m.ramp(-36, 32, 10, 14, 20)
        m.zipline([-36, 21.5, 47], [-36, 15, -26], (14, 0))
        m.wallrun(44.8, 25, 0.4, 14, 34, base=3)

    m.pair(half)
    m.spawns(0, 58)
    return m


def canyon():
    """Longue et étroite : un couloir de wall run au milieu, avec des jump pads pour monter sur les murs."""
    m = Map("Canyon", {"JoueursMax": 6})
    m.arena(72, 160, wall=28, ceiling=50)
    m.table(0, 0, 16, 12, 16)

    def half():
        for x in (-12, 12):
            m.wallrun(x, 28, 3, 17, 32)
        m.jumppad(0, 21, 21)
        m.jumppad(0, 37, 21)
        m.block(0, 58, 18, 6, 6)
        m.block(24, 18, 11, 6, 5)
        m.block(-25, 14, 11, 6, 5)
        m.arch(25, 46, 16, 11, 5)
        m.block(-27, 60, 12, 16, 12)
        m.ramp(-27, 41, 10, 16, 26)
        m.zipline([-27, 24, 60], [-27, 14.5, -30], (16, 0))

    m.pair(half)
    m.spawns(0, 72)
    return m


def tours():
    """Grande, du 2v2 au 4v4 : quatre tours reliées au centre par des tyroliennes."""
    m = Map("Tours", {"JoueursMax": 8, "JoueursMin": 4})
    m.arena(140, 150, wall=30, ceiling=54)
    m.table(0, 0, 28, 16, 28, leg=5.5)

    def half():
        m.block(-40, 38, 14, 18, 14)
        m.ramp(-40, 56, 10, 18, 22, 180)
        m.zipline([-37, 25.5, 35], [-9, 22.5, 9], (18, 16))
        m.block(40, 38, 14, 18, 14)
        m.block(40, 53, 14, 6, 6)
        m.jumppad(40, 53, 15, base=6, size=5.6)
        m.zipline([37, 25.5, 35], [9, 22.5, 9], (18, 16))
        m.wallrun(0, 40, 44, 16, 3)
        m.wallrun(44, 0, 3, 16, 40)
        m.jumppad(19, 0, 19)
        m.block(26, 0, 4, 12, 10)
        m.block(-22, 24, 14, 6, 5, -45)
        m.block(22, 24, 14, 6, 5, 45)
        m.arch(58, 18, 16, 11, 5)
        m.arch(-58, 18, 16, 11, 5)
        m.block(0, 57, 20, 7, 5)

    m.pair(half)
    m.spawns(0, 68)
    return m


def colisee():
    """Ronde et ouverte : un cercle de piliers, et deux tribunes reliées par des tyroliennes."""
    m = Map("Colisee", {"JoueursMax": 4})
    m.arena(92, 92, wall=28)
    m.table(0, 0, 18, 9, 18)

    def half():
        m.block(40.5, 0, 11, 12, 56, name="Tribune")
        m.ramp(40.5, 36, 10, 12, 16, 180)
        m.jumppad(27, 0, 16)
        for z in (-21, 21):
            m.block(23, z, 5, 15, 5, name="Pilier")
        m.block(8, 27, 5, 15, 5, name="Pilier")
        m.block(-12, 32, 14, 6, 4, 20)
        m.zipline([36.5, 20.5, 14], [-36.5, 20.5, 14], (12, 12))

    m.pair(half)
    m.spawns(0, 40)
    return m


def pont():
    """Un grand pont au milieu, deux plateformes de chaque côté : on se bat dessus ou dessous."""
    m = Map("Pont", {"JoueursMax": 6})
    m.arena(84, 132, wall=30, ceiling=54)
    m.table(0, 0, 13, 13, 72, leg=4)

    def half():
        m.ramp(0, 45, 11, 13, 18, 180)
        m.block(30, 0, 13, 13, 26)
        m.jumppad(15, 0, 17)
        m.wallrun(41.8, 0, 0.4, 13, 70, base=13)
        m.block(24, 30, 15, 7, 5, 30)
        m.block(-24, 30, 15, 7, 5, -30)
        m.arch(-29, 48, 16, 11, 5)
        m.block(27, 50, 12, 8, 6)
        m.jumppad(-15, 24, 17, size=6)

    m.pair(half)
    m.spawns(0, 60)
    return m


def pyramide():
    """Une pyramide à étages au centre : celui qui tient le sommet voit tout, mais tout le monde le voit."""
    m = Map("Pyramide", {"JoueursMax": 8})
    m.arena(120, 120, wall=32, ceiling=56)
    for level, size in enumerate((50, 38, 26, 14)):
        m.block(0, 0, size, 5, size, base=level * 5, name="Etage")

    def half():
        for x in (-41, 41):
            m.block(x, 38, 9, 18, 9, name="Obelisque")
            m.zipline([x, 26.5, 38], [math.copysign(5, x), 27.5, 5], (18, 20))
            m.jumppad(x, 26, 21)
        m.wallrun(0, 43, 28, 15, 3)
        m.arch(51, 0, 14, 12, 6)
        m.block(24, 48, 12, 7, 5, 25)
        m.block(-24, 48, 12, 7, 5, -25)

    m.pair(half)
    m.spawns(0, 54)
    return m


def labyrinthe():
    """Des couloirs étroits : en bas on se surprend, en haut des murs on court après l'autre."""
    m = Map("Labyrinthe", {"JoueursMax": 6})
    m.arena(96, 120, wall=26)
    m.jumppad(0, 0, 15)
    m.zipline([36, 22.5, 14], [-36, 22.5, -14], (14, 14))

    def half():
        m.block(0, 10, 30, 9, 3)
        m.block(26, 6, 3, 9, 30)
        m.block(-20, 22, 24, 9, 3)
        m.block(12, 30, 3, 9, 18)
        m.block(34, 34, 20, 9, 3)
        m.block(-36, 38, 3, 9, 22)
        m.block(6, 46, 22, 9, 3)
        m.block(-15, 41, 3, 9, 14)
        m.block(40, 14, 12, 14, 12, name="Tour")
        m.jumppad(40, 26, 17)
        m.jumppad(-26, 32, 15, size=6)

    m.pair(half)
    m.spawns(0, 54)
    return m


INK = [0.05, 0.06, 0.13]
WOOD = [0.52, 0.36, 0.2]
RED = [1.0, 0.2, 0.28]


def panel_edge(m, place, yaw, u, y, out, w, h, color, tube=0.35):
    """Un cadre de néon autour d'un panneau."""
    for side in (-1, 1):
        m.neon([tube, h + tube, tube], place(u + side * w / 2, y, out), color, yaw, name="Cadre")
        m.neon([w, tube, tube], place(u, y + side * h / 2, out), color, yaw, name="Cadre")


def halo(m, x, z, y, width, color, steps=7, step=1.3):
    """Un cône de lumière qui monte du sol, comme un hologramme."""
    for i in range(steps):
        size = width * (1 + i * 0.06)
        m.neon(
            [step, size, size], [x, y + (i + 0.5) * step, z], color, upright=True, name="Halo",
            Transparency=min(0.9 + i * 0.013, 0.98),
        )


def chevrons(m, start, direction, count, spacing, color):
    """Des flèches de lumière au sol, qui avancent dans le sens à suivre. direction : (x, z)."""
    dx, dz = direction
    for i in range(count):
        x, z = start[0] + dx * i * spacing, start[1] + dz * i * spacing
        for side in (-1, 1):
            tail = [x - dx * 2.4 - dz * side * 2.6, 0.3, z - dz * 2.4 + dx * side * 2.6]
            m.neon_line(tail, [x, 0.3, z], 0.5, color, phase=i / count, name="Fleche")


def boxing_ring(m, x, z, size=20):
    """Un petit ring : on peut monter dessus et se battre pour rire. Ses coins sont des modèles Blender (LobbyDecor)."""
    m.block(x, z, size, 2.4, size, name="Ring")
    m.part("Tapis", [size - 2.4, 0.2, size - 2.4], [x, 2.5, z], color=[0.3, 0.45, 0.95])
    m.part("Rond", [0.2, 8, 8], [x, 2.55, z], color=WHITE, grid=False, upright=True)
    half = size / 2 - 0.8
    for sx in (-1, 1):
        for sz in (-1, 1):
            m.part("Poteau", [1.1, 6.5, 1.1], [x + sx * half, 5.6, z + sz * half], color=INK, grid=False)
    for y, color in ((4.4, RED), (5.8, WHITE), (7.2, m.first)):
        for side in (-1, 1):
            m.neon([2 * half, 0.25, 0.25], [x, y, z + side * half], color, name="Corde")
            m.neon([0.25, 0.25, 2 * half], [x + side * half, y, z], color, name="Corde")


def punching_bags(m, x, z, count=3, spacing=7):
    """Un portique pour les sacs de frappe (modèles Blender posés par LobbyDecor)."""
    width = (count - 1) * spacing + 7
    for side in (-1, 1):
        m.part("Portique", [1, 13, 1], [x + side * width / 2, 6.5, z], color=INK, grid=False)
    m.part("Portique", [width + 1, 1, 1], [x, 13, z], color=INK, grid=False)


def lounge(m, x, z):
    """Le tapis du salon. Les canapés et la table sont des modèles Blender (LobbyDecor)."""
    m.part("TapisRond", [0.2, 24, 24], [x, 0.1, z], color=mix(INK, m.second, 0.25), grid=False, upright=True)
    m.neon([0.15, 24.8, 24.8], [x, 0.09, z], m.second, upright=True, name="AnneauSalon")


def truss(m, x, y, start, end, lamps, color):
    """Une poutre de scène métallique le long de z, avec ses projecteurs éteints vers le bas."""
    metal = dict(Material="SmoothPlastic", name="Poutre")
    for dx, dy in ((-1, 0), (1, 0), (0, 1.8)):
        m.neon_line([x + dx, y + dy, start], [x + dx, y + dy, end], 0.4, DARK, **metal)
    count = 12
    step = (end - start) / count
    for i in range(count):
        for side in (-1, 1):
            low, high = start + (i + (i % 2)) * step, start + (i + 1 - (i % 2)) * step
            m.neon_line([x + side, y, low], [x, y + 1.8, high], 0.25, DARK, **metal)
    for i in range(lamps):
        z = start + (i + 0.5) * (end - start) / lamps
        m.part("Lampe", [2, 2.4, 2.4], [x, y - 1.6, z], color=BLACK, upright=True, **DECOR)
        m.neon([0.3, 2, 2], [x, y - 2.8, z], color if i % 2 else WHITE, phase=i / lamps, upright=True, name="Lampe")


# Les lettres de néon : des traits entre des points d'une case de 1 x 1 (y vers le haut)
LETTERS = {
    "T": [((0, 1), (1, 1)), ((0.5, 0.86), (0.5, 0))],
    "R": [((0, 0), (0, 1)), ((0.1, 1), (1, 1)), ((1, 0.95), (1, 0.52)), ((1, 0.46), (0.1, 0.46)), ((0.45, 0.4), (1, 0))],
    "A": [((0, 0), (0, 0.74)), ((0, 0.74), (0.5, 1.02)), ((0.5, 1.02), (1, 0.74)), ((1, 0.74), (1, 0)), ((0.1, 0.4), (0.9, 0.4))],
    "I": [((0, 0), (0, 1))],
    "N": [((0, 0), (0, 1)), ((0.06, 0.95), (0.94, 0.05)), ((1, 0), (1, 1))],
    "G": [((1, 1), (0.1, 1)), ((0, 0.92), (0, 0.08)), ((0.1, 0), (0.92, 0)), ((1, 0.03), (1, 0.45)), ((1, 0.48), (0.5, 0.48))],
    "Z": [((0, 1), (1, 1)), ((0.97, 0.94), (0.03, 0.06)), ((0, 0), (1, 0))],
    "D": [((0, 0), (0, 1)), ((0.06, 1), (0.7, 1)), ((0.7, 1), (1, 0.75)), ((1, 0.75), (1, 0.25)), ((1, 0.25), (0.7, 0)), ((0.7, 0), (0.06, 0))],
    "U": [((0, 1), (0, 0.04)), ((0.06, 0), (0.94, 0)), ((1, 0.04), (1, 1))],
    "L": [((0, 1), (0, 0.04)), ((0.06, 0), (1, 0))],
    "S": [((1, 1), (0.06, 1)), ((0, 0.96), (0, 0.54)), ((0.06, 0.5), (0.94, 0.5)), ((1, 0.46), (1, 0.04)), ((0.94, 0), (0, 0))],
    "B": [((0, 0), (0, 1)), ((0.06, 1), (0.85, 1)), ((0.9, 0.95), (0.9, 0.55)), ((0.06, 0.5), (0.95, 0.5)), ((1, 0.45), (1, 0.05)), ((0.95, 0), (0.06, 0))],
    "O": [((0.06, 1), (0.94, 1)), ((0, 0.95), (0, 0.05)), ((0.06, 0), (0.94, 0)), ((1, 0.05), (1, 0.95))],
    "X": [((0, 1), (1, 0)), ((1, 1), (0, 0))],
    "E": [((0, 0), (0, 1)), ((0.16, 1), (1, 1)), ((0.16, 0.5), (0.85, 0.5)), ((0.16, 0), (1, 0))],
}


def frame(x, z, yaw):
    """Un repère posé dans la map : place(u, y, out) avec u vers la droite et out vers celui qui regarde."""
    a = math.radians(yaw)

    def place(u, y, out=0.0):
        return [x + u * math.cos(a) + out * math.sin(a), y, z - u * math.sin(a) + out * math.cos(a)]

    return place


def neon_text(m, text, place, y, width, height, gap, color, tube=0.56, cible=False):
    """Un mot en tubes de néon, centré sur le repère `place`. cible : le « O » devient une cible rouge."""
    widths = [0 if letter == "I" else width for letter in text]
    x = -(sum(widths) + gap * (len(text) - 1)) / 2
    for letter, letter_width in zip(text, widths):
        if letter == "O" and cible:
            target(m, place, x + width / 2, y + height / 2, height / 2 + 0.3)
        else:
            for start, end in LETTERS[letter]:
                points = [(x + px * letter_width, y + py * height) for px, py in (start, end)]
                m.neon_line(place(*points[0]), place(*points[1]), tube, color, name="Lettre")
                # Le cœur du tube, presque blanc
                m.neon_line(
                    place(*points[0], tube * 0.54), place(*points[1], tube * 0.54), tube * 0.4,
                    mix(color, WHITE, 0.75), name="Lettre",
                )
        x += letter_width + gap


def target(m, place, x, y, radius):
    red = [1.0, 0.2, 0.3]
    for share, sides in ((1, 16), (0.52, 10)):
        ring = [
            place(x + math.cos(i / sides * 2 * math.pi) * radius * share, y + math.sin(i / sides * 2 * math.pi) * radius * share)
            for i in range(sides + 1)
        ]
        for start, end in zip(ring, ring[1:]):
            m.neon_line(start, end, 0.5, red, name="Cible")
    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        m.neon_line(
            place(x + dx * radius * 0.7, y + dy * radius * 0.7), place(x + dx * radius * 1.2, y + dy * radius * 1.2),
            0.4, red, name="Cible",
        )
    m.neon([0.8, 0.8, 0.5], place(x, y), red, name="Cible")


def training_gate(m):
    """La porte de la zone d'entraînement : deux grands battants verts ouverts sur une salle de nuit,
    un quadrillage de néon et « TRAINING ZONE » qui flotte devant."""
    green, light_green, shade = [0.05, 0.3, 0.15], [0.09, 0.42, 0.22], [0.02, 0.14, 0.08]
    night, gold, violet = [0.04, 0.06, 0.2], [1.0, 0.62, 0.18], [0.55, 0.2, 1.0]
    back = -130

    # La salle
    front = -75  # l'arrière du mur du hall
    middle, depth = (back + front) / 2, front - back
    dark = dict(color=night, grid_color=CYAN, grid_transparency=0.6)
    m.part("SolSalle", [44, 2, depth + 5], [0, -1, middle + 2.5], **dark)
    m.part("PlafondSalle", [44, 2, depth], [0, 31, middle], color=night, grid=False)
    m.part("FondSalle", [48, 34, 2], [0, 15, back - 1], color=night, grid=False)
    for side in (-1, 1):
        m.part("MurSalle", [2, 34, depth], [side * 23, 15, middle], color=night, grid=False)

    # Le quadrillage de néon du fond, comme un hologramme
    for i in range(8):
        x = -21 + i * 6
        m.neon([0.25, 30, 0.25], [x, 15, back + 0.4], CYAN, phase=i / 8, name="Quadrillage")
    for i in range(6):
        m.neon([42, 0.25, 0.25], [0, i * 6 + 0.1, back + 0.4], CYAN, phase=i / 6, name="Quadrillage")
    for i in range(6):
        x = -15 + i * 6
        m.neon([0.18, 12, 0.18], [x, 24, -104], CYAN, name="Quadrillage", Transparency=0.35)
    for y in (18, 24, 29.8):
        m.neon([36, 0.18, 0.18], [0, y, -104], CYAN, name="Quadrillage", Transparency=0.35)

    # De chaque côté, des piliers dorés penchés vers le centre, et une lueur violette derrière
    for side in (-1, 1):
        m.neon([0.3, 22, depth - 6], [side * 21.8, 11, middle], violet, name="Lueur", Transparency=0.82)
        for i in range(4):
            z = -90 - i * 11
            m.part("Colonne", [3, 19, 3], [side * 19.5, 9.5, z], color=gold, grid=False)
            m.part(
                "Colonne", [3, 3, 11], [side * 17, 22.3, z], 90, gold, False, pitch=side * math.radians(58),
            )
            m.neon([0.3, 15, 0.6], [side * 17.9, 9.5, z], [1, 0.85, 0.45], name="Filet")
    # Un petit bout de la zone au loin : des blocs blancs quadrillés
    for x, z, w, h in ((-8, -121, 9, 7), (3, -124, 8, 12), (11, -118, 6, 5)):
        m.block(x, z, w, h, 6)

    place_text = frame(0, -81, 0)
    neon_text(m, "TRAINING", place_text, 18.6, 3.5, 6, 2, CYAN)
    neon_text(m, "ZONE", place_text, 10, 4.4, 6, 2.4, CYAN, cible=True)
    m.part("CompteurZone", [16, 2.4, 0.4], [0, 6.6, -81], **DECOR, Transparency=1)
    m.write("0 JOUEUR", WHITE)

    # Les battants, ouverts vers le hall
    angle = 72
    a = math.radians(angle)
    leaf, height, thick = 15, 29.5, 1.6
    for side in (-1, 1):
        yaw = -side * angle

        def place(along, y, out=0.0):
            """along : distance depuis les gonds. out : vers le visiteur (l'autre face si négatif)."""
            return [
                side * (22.2 + along * math.cos(a) - out * math.sin(a)), y, -69 + along * math.sin(a) + out * math.cos(a),
            ]

        m.part("Battant", [leaf, height, thick], place(leaf / 2, height / 2), yaw, shade, False)
        for out in (-thick / 2, thick / 2):
            for along in (0.7, leaf - 0.7):
                m.part("Cadre", [1.4, height, 0.7], place(along, height / 2, out), yaw, light_green, **DECOR)
            for i in range(8):
                m.part("Cadre", [leaf, 0.8, 0.7], place(leaf / 2, 0.4 + i * (height - 0.8) / 7, out), yaw, light_green, **DECOR)
            for i in range(7):
                y = 0.4 + (i + 0.5) * (height - 0.8) / 7
                m.part("Panneau", [leaf - 4.2, 2.1, 0.4], place(leaf / 2, y, out), yaw, green, **DECOR)
        for i in range(6):
            m.part("Gond", [1.3, 1.6, 1.3], place(-0.2, 2.5 + i * 4.9), yaw, DARK, **DECOR)
        m.part("Montant", [1.6, 31, 3], [side * 22.6, 15.5, -69.6], color=BLACK, **DECOR)
        m.part("Montant", [0.3, 30, 7], [side * 21.9, 15, -72.4], color=night, **DECOR)
        m.neon([0.4, 30, 0.4], [side * 21.6, 15, -68.8], CYAN, name="Bordure")
    m.part("Montant", [46.8, 1.6, 3], [0, 30.4, -69.6], color=BLACK, **DECOR)
    m.part("Montant", [44, 0.3, 7], [0, 29.9, -72.4], color=night, **DECOR)
    m.neon([43.6, 0.4, 0.4], [0, 29.4, -68.8], CYAN, name="Bordure")
    m.neon([43, 0.15, 0.8], [0, 0.1, -74], CYAN, name="Seuil")

    m.light([0, 14, -78], CYAN, 34, 2)
    m.light([0, 20, -112], violet, 50, 2)
    for side in (-1, 1):
        m.light([side * 12, 12, -98], gold, 26, 1.6)
    m.part(
        "PortailEntrainement", [44, 30, 1], [0, 15, -84], color=CYAN, grid=False, Material="Neon",
        Transparency=0.94, CanCollide=False, CanQuery=False, CastShadow=False,
    )


def ceiling_rings(m, x, z, y):
    """Un lustre : trois anneaux de néon suspendus."""
    for radius, dy, color in ((14, 0, m.first), (10, -1.5, mix(m.first, m.second, 0.5)), (6, -3, m.second)):
        points = [
            [x + math.cos(i / 20 * 2 * math.pi) * radius, y + dy, z + math.sin(i / 20 * 2 * math.pi) * radius] for i in range(21)
        ]
        for i, (start, end) in enumerate(zip(points, points[1:])):
            m.neon_line(start, end, 0.5, color, phase=i / 20, name="Lustre")


def lobby():
    """Trois espaces. Au milieu, le hall où on apparaît, avec la porte de l'entraînement sous la pyramide.
    À gauche la salle des matchs, à droite la boutique. Les statues, stands, caisses et meubles sont posés par
    src/server/LobbyDecor.luau, avec les modèles Blender."""
    m = Map("Lobby")
    # Une salle de nuit : le même quadrillage que nos blocs, mais en sombre, pour que les blocs blancs et les néons ressortent
    m.wall_style = dict(color=[0.15, 0.16, 0.27], grid_color=[0.45, 0.6, 1.0], grid_transparency=0.84)
    m.floor_style = dict(color=[0.13, 0.14, 0.22], grid_color=[0.4, 0.6, 1.0], grid_transparency=0.8, Reflectance=0.06)
    m.shell(120, 140, wall=44, ceiling=62, door=(44, 30), side_doors=(36, 24))
    m.part("Spawn", [16, 1, 16], [0, 0.1, 48], color=WHITE)
    m.parts[-1]["className"] = "SpawnLocation"
    m.parts[-1]["properties"].update({"Neutral": True, "Duration": 0})

    # Des tapis au sol montrent les trois chemins
    m.part("Tapis", [18, 0.2, 110], [0, 0.1, -15], color=[0.2, 0.3, 0.55], grid_color=CYAN, grid_transparency=0.6)
    for side in (-1, 1):
        m.neon([0.5, 0.3, 110], [side * 9, 0.15, -15], m.first, name="BordTapis")
    chevrons(m, (0, 26), (0, -1), 9, 10, m.first)
    for side, color in ((-1, m.first), (1, m.second)):
        # Le sol sous l'ouverture, entre le hall et la salle
        m.part("SolSeuil", [5, 2, 36], [side * 62.5, -1, 0], color=m.floor_style["color"], grid=False)
        m.part("Tapis", [58, 0.2, 14], [side * 38, 0.1, 0], color=mix(INK, color, 0.3), grid_color=color, grid_transparency=0.6)
        chevrons(m, (side * 16, 0), (side, 0), 6, 8, color)
        for z in (-7, 7):
            m.neon([58, 0.3, 0.5], [side * 38, 0.15, z], color, name="BordTapis")
        # Entrée de la salle : un cadre de néon et une enseigne (son nom est écrit par LobbyDecor)
        for z in (-18, 18):
            m.neon([5.6, 24, 0.6], [side * 62.5, 12, z], color, name="CadreSalle")
        m.neon([5.6, 0.6, 36], [side * 62.5, 24, 0], color, name="CadreSalle")
        m.part("Enseigne", [32, 9, 1], [side * 45.4, 21.5, 0], -90 * side, INK, False)
        sign_place = frame(side * 44.6, 0, -90 * side)
        panel_edge(m, sign_place, -90 * side, 0, 21.5, 0, 32, 9, color)

        # Galerie au-dessus des entrées : on y monte par la rampe, et deux tyroliennes la relient à l'autre
        m.block(side * 53, -8, 14, 2, 64, base=25, name="Galerie")
        for z in (-38, 21.5):
            m.block(side * 47.5, z, 3, 25, 3, name="Pilier")
        m.ramp(side * 53, 46, 12, 27, 44, 180)
        m.wallrun(side * 59.8, -8, 0.4, 12, 60, base=29)
        for i in range(8):
            x, height = side * (14 + i * 5), 12 + 16 * abs(math.sin(i * 1.7 + 1))
            m.neon([1.4, height, 0.4], [x, 7 + height / 2, 69.7], mix(m.first, m.second, i / 7), phase=i / 8)
        m.light([side * 36, 30, 20], color, 60)
        m.light([side * 95, 17, 0], WHITE, 60, 0.6)
        m.light([side * 140, 17, 0], color, 60)
    m.zipline([-49, 36.5, 16], [49, 35, -10], (27, 27))
    m.zipline([49, 36.5, -18], [-49, 35, -34], (27, 27))

    # Autour du départ : un salon d'un côté, un ring et des sacs de frappe de l'autre
    lounge(m, -28, 38)
    boxing_ring(m, 28, 37)
    punching_bags(m, 28, 61)
    for side in (-1, 1):
        truss(m, side * 36, 41, -62, 62, 6, m.first if side < 0 else m.second)
        # Montants lumineux sur les murs du hall
        for z in (-66, 66):
            m.part("Montant", [3, 44, 3], [side * 58.4, 22, z], color=INK, grid=False)
            m.neon([0.5, 40, 0.5], [side * 56.8, 22, z - math.copysign(1.6, z)], m.first if z < 0 else m.second, name="Filet")
        m.light([side * 28, 24, 38], m.second if side < 0 else m.first, 46, 0.9)
        m.light([side * 14, 27, -8], WHITE, 40, 0.8)
    m.light([0, 26, -52], [1, 0.95, 0.85], 44, 0.9)
    # Deux panneaux d'avertissement à côté de la porte
    gate_wall = frame(0, -69.4, 0)
    m.part("Panneau", [6, 4.6, 0.3], gate_wall(30.4, 18), color=[0.8, 0.12, 0.15], grid=False)
    m.write("ATTENTION ! ZONE DE COMBAT")
    m.part("Panneau", [6, 3.6, 0.3], gate_wall(30.4, 13), color=YELLOW, grid=False)
    m.write("NE PAS BLOQUER LA PORTE", BLACK)

    # Salle des matchs
    m.room(-120, 0, 110, 120, 32, -1)
    m.part("RondCentral", [0.2, 30, 30], [-112, 0.1, 0], color=mix(INK, m.first, 0.3), grid=False, upright=True)
    m.neon([0.15, 31, 31], [-112, 0.08, 0], m.first, upright=True, name="AnneauSalle")
    ceiling_rings(m, -112, 0, 27)
    chevrons(m, (-74, 0), (-1, 0), 3, 8, m.first)
    for z in (-45, 45):
        m.light([-112, 16, z], m.first if z < 0 else m.second, 44, 1.2)

    # Boutique
    m.room(120, 0, 110, 120, 32, 1)
    ceiling_rings(m, 112, 0, 27)
    chevrons(m, (74, 0), (1, 0), 3, 8, m.second)

    # La grande pyramide au-dessus de la porte
    m.part("SolStade", [480, 1, 420], [0, -3, -60], color=BLACK, **DECOR)
    m.part("Scene", [180, 4, 92], [0, 34, -123], color=BLACK, **DECOR)
    m.pyramid(0, -123, 84, 72, ground=36)
    m.beams(0, 38, -145, 10, 80, length=170)
    m.lasers(52, -76, 50, 6)
    for i, (x, z) in enumerate(((-58, 68), (58, 68), (-58, -68), (58, -68))):
        m.projector(x, 47, z, i / 4, m.first if i % 2 else m.second)
    for side in (-1, 1):
        for i in range(6):
            height = 24 + 26 * abs(math.sin(i * 1.9 + 1))
            m.neon(
                [2.4, height, 2.4], [side * (50 + i * 7), 36 + height / 2, -123],
                mix(m.first, m.second, i / 5), phase=i / 6, name="Egaliseur",
            )

    # Tableau des joueurs du serveur
    for u, name, title, text, color in (
        (-46.5, "Classement", "CLASSEMENT", "EN LIGNE", m.first),
        (46.5, "Conseils", "ENTRAÎNEMENT", "PASSE LA PORTE POUR T'ENTRAÎNER AVEC TOUT LE SERVEUR", m.second),
    ):
        m.part(name, [20, 17, 1], gate_wall(u, 21), color=INK, grid=False)
        m.write(text, WHITE)
        panel_edge(m, gate_wall, 0, u, 21, 0.7, 20.8, 17.8, color, tube=0.6)
        m.part("Titre", [15, 3.4, 1.2], gate_wall(u, 31.6, 0.3), color=RED if u < 0 else NAVY, grid=False)
        m.write(title)
    training_gate(m)
    return m


def entrainement():
    """La zone d'entraînement de tout le serveur : 260 x 260, avec quatre étages et des tyroliennes partout."""
    m = Map("Entrainement", origin=(-1000, 0))
    m.arena(260, 260, wall=60, ceiling=90, low=14)

    # Citadelle centrale : trois étages (14, 28 et 40)
    m.table(0, 0, 44, 14, 44, leg=7)
    m.table(0, 0, 30, 14, 30, leg=5, base=14)
    m.block(0, 0, 18, 12, 18, base=28, name="Sommet")

    def quarter(x, z):
        """Une tour d'angle : base accessible par une rampe, sommet par un jump pad."""
        sx, sz = (1 if x > 0 else -1), (1 if z > 0 else -1)
        m.block(x, z, 28, 16, 28, name="BaseTour")
        m.block(x, z, 14, 18, 14, base=16, name="Tour")
        m.ramp(x, z + sz * 28, 12, 16, 28, 180 if sz > 0 else 0)
        m.jumppad(x - sx * 10.5, z, 21, base=16, size=5.6)
        m.zipline([x - sx * 4, 41.5, z - sz * 4], [sx * 13, 35, sz * 13], (34, 28))

    def half():
        quarter(85, 85)
        quarter(-85, 85)
        m.ramp(0, 36, 12, 14, 28, 180)
        m.jumppad(18.6, 0, 17, base=14, size=5.6)
        m.jumppad(12.2, 0, 15, base=28, size=4.8)
        # Tyrolienne le long du bord, d'une tour à l'autre
        m.zipline([90, 41.5, 81], [90, 41, -81], (34, 34))
        # Passerelle est / ouest
        m.table(82, 0, 28, 18, 26, leg=6)
        m.ramp(82, 27, 10, 18, 28, 180)
        m.wallrun(56, 34, 3, 24, 40)
        m.wallrun(56, -34, 3, 24, 40)
        # Couloir nord / sud : wall run, et jump pads pour monter sur les murs
        for x in (-15, 15):
            m.wallrun(x, 84, 3, 26, 46)
        m.jumppad(0, 74, 30)
        m.jumppad(0, 94, 30)
        # Couvertures au sol
        m.block(36, 44, 18, 8, 5, 35)
        m.block(-36, 44, 18, 8, 5, -35)
        m.arch(40, 72, 18, 12, 6)
        m.arch(-40, 72, 18, 12, 6)
        m.block(38, 100, 16, 7, 6)
        m.block(-38, 100, 16, 7, 6)
        m.block(112, 40, 8, 9, 18)
        m.block(112, -40, 8, 9, 18)

    m.pair(half)

    invisible = dict(Transparency=1, CanCollide=False, CanQuery=False, CanTouch=False, CastShadow=False)

    # Retour au lobby, au nord et au sud
    def exit_door():
        m.arch(0, 126, 18, 17, 6, leg=3)
        m.part("EnseigneLobby", [14, 3.4, 0.4], [0, 19, 126], 180, NAVY, False)
        m.write("LOBBY")
        m.part(
            "PortailLobby", [12, 14, 1], [0, 7, 126], color=ORANGE, grid=False, Material="Neon",
            Transparency=0.6, CanCollide=False, CanQuery=False, CastShadow=False,
        )

    m.pair(exit_door)
    for x, z in ((118, 0), (118, 60), (118, -60), (60, 118), (-60, 118), (26, 60)):
        m.pair(lambda: m.part(
            "DepartZone", [4, 1, 4], [x, 3.5, z], grid=False, tag="DepartZone", **invisible,
        ))
    # Le dernier est juste devant le mur, pour tester le stun du frontkick
    for x, z, name, behavior in (
        (28, 112, "Mannequin", "Idle"), (38, 112, "Bloqueur", "Block"),
        (48, 112, "Boxeur", "Attack"), (28, 124, "Teste le frontkick", "Idle"),
    ):
        m.pair(lambda: m.part(
            "DepartMannequin", [2, 1, 1], [x, 3.5, z], grid=False, tag="DepartMannequin",
            attrs={"Nom": name, "Comportement": behavior}, **invisible,
        ))
    return m


def tutoriel():
    """La map du tutoriel : un couloir où chaque mouvement a son obstacle, puis une petite arène fermée.
    On avance vers +z. Aucun trou, aucun cul-de-sac. Les points invisibles sont lus par TutorialService."""
    m = Map("Tutoriel")
    m.shell(48, 250, wall=24, low=16, ceiling=46)

    def point(name, z, y=3.2):
        m.part(name, [4, 1, 4], [0, y, z], grid=False, Transparency=1, CanCollide=False, CanQuery=False, CanTouch=False, CastShadow=False)

    def chevrons(start, end):
        """Des flèches de lumière au sol, qui montrent le chemin."""
        for i, z in enumerate(range(start, end, 6)):
            for side in (-1, 1):
                m.neon_line([side * 2.6, 0.12, z], [0, 0.12, z + 2.2], 0.45, mix(m.first, m.second, (z + 125) / 250), phase=-i / 5, name="Chevron")

    def gate(z):
        """Un portique de lumière entre deux parties."""
        for side in (-1, 1):
            m.neon([0.7, 18, 0.7], [side * 23.4, 9, z], m.second, name="Portique")
        m.neon([47.4, 0.7, 0.7], [0, 18, z], m.second, name="Portique")

    point("Depart", -114)
    chevrons(-108, -92)
    point("Marche", -90)
    # Une barrière trop haute pour un seul saut
    m.block(0, -74, 48, 8, 4, name="Barriere")
    point("Saut", -64)
    chevrons(-60, -36)
    point("Glissade", -44)
    gate(-30)
    # Un couloir entre deux murs bleus
    for side in (-1, 1):
        m.wallrun(side * 9, -8, 3, 17, 40)
    point("Couloir", -8)
    # Le jump pad monte sur une plateforme trop haute pour un saut, qui descend dans l'arène
    gate(18)
    m.jumppad(0, 26, 20, size=9)
    m.block(0, 42, 48, 15, 14, name="Plateforme")
    point("Pad", 42, 18.2)
    gate(52)
    point("Centre", 84)
    point("Fond", 117.5)
    for x in (-15, 15):
        for z in (64, 104):
            m.block(x, z, 5, 5, 5)
    for z in (-95, -45, 5, 65, 105):
        m.light([0, 20, z], m.first if z % 20 else m.second, 60)
    # Le spectacle derrière le mur du fond
    m.pyramid(0, 172, 74, 62, ground=6)
    m.beams(0, 6, 150, 6, 30)
    return m


if __name__ == "__main__":
    OUT.mkdir(exist_ok=True)
    for build in (lobby, entrainement, cube, diagonale, canyon, tours, colisee, pont, pyramide, labyrinthe, tutoriel):
        result = build()
        result.save()
        print(f"{result.name} : {len(result.parts)} pièces")
