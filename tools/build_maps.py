#!/usr/bin/env python3
"""Fabrique le lobby et les arènes (maps/*.model.json). Lancer : python3 tools/build_maps.py

x = largeur, z = longueur, y = hauteur ; tout est en studs et posé sur le sol (y = 0).
Un saut normal monte de 6 studs, une barre de 14. `pair` ajoute aussi la copie tournée de 180°,
pour que les deux équipes aient exactement le même terrain.
"""
import json
import math
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent / "maps"

WHITE = [0.93, 0.94, 0.96]
FLOOR = [0.82, 0.84, 0.88]
BLUE = [0.45, 0.72, 1.0]  # murs conseillés pour le wall run
ORANGE = [1.0, 0.55, 0.15]  # barres
YELLOW = [1.0, 0.82, 0.2]  # tyroliennes
DARK = [0.35, 0.37, 0.43]
GREEN = [0.45, 0.85, 0.55]
RED = [0.95, 0.38, 0.42]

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


def sign(text):
    """Texte sur la face arrière (+z) d'une pièce."""
    label = {
        "name": "Texte",
        "className": "TextLabel",
        "properties": {
            "Size": {"UDim2": [[1, 0], [1, 0]]},
            "BackgroundTransparency": 1,
            "FontFace": {"family": "rbxasset://fonts/families/LuckiestGuy.json", "weight": "Regular", "style": "Normal"},
            "Text": text,
            "TextScaled": True,
            "TextColor3": ORANGE,
        },
    }
    return {
        "name": "Affiche",
        "className": "SurfaceGui",
        "properties": {"Face": "Back", "SizingMode": "PixelsPerStud", "PixelsPerStud": 20, "LightInfluence": 0},
        "children": [label],
    }


class Map:
    def __init__(self, name, attributes=None):
        self.name, self.attributes, self.parts = name, attributes, []
        self.turned = False

    def pair(self, build):
        build()
        self.turned = True
        build()
        self.turned = False

    def part(self, name, size, position, yaw=0, color=WHITE, grid=True, pitch=0.0, wedge=False, tag=None, **props):
        x, y, z = position
        if self.turned:
            x, z, yaw = -x, -z, yaw + 180
        properties = {
            "Anchored": True,
            "Size": rounded(size),
            "CFrame": rounded([x, y, z] + rotation(yaw, pitch)),
            "Color": color,
            "Material": "SmoothPlastic",
            "TopSurface": "Smooth",
            "BottomSurface": "Smooth",
            **props,
        }
        if tag:
            properties["Tags"] = [tag]
        item = {"name": name, "className": "WedgePart" if wedge else "Part", "properties": properties}
        if grid:
            item["children"] = [
                {
                    "name": "Grille",
                    "className": "Texture",
                    "properties": {
                        "Face": face,
                        "Texture": GRID,
                        "Color3": [0, 0, 0],
                        "Transparency": 0.8,
                        "StudsPerTileU": 8,
                        "StudsPerTileV": 8,
                    },
                }
                for face in FACES
            ]
        self.parts.append(item)

    # --- Pièces simples ---
    def block(self, x, z, w, h, d, yaw=0, base=0, color=WHITE, name="Bloc"):
        self.part(name, [w, h, d], [x, base + h / 2, z], yaw, color)

    def ramp(self, x, z, w, h, length, yaw=0):
        """yaw 0 : monte vers +z. 180 : vers -z. 90 : vers +x. -90 : vers -x."""
        self.part("Rampe", [w, h, length], [x, h / 2, z], yaw, wedge=True)

    def arch(self, x, z, w, h, d, yaw=0, leg=3, top=2.5):
        a = math.radians(yaw)
        for side in (-1, 1):
            offset = side * (w - leg) / 2
            self.block(x + offset * math.cos(a), z - offset * math.sin(a), leg, h - top, d, yaw, name="Pied")
        self.block(x, z, w, top, d, yaw, base=h - top, name="Arche")

    def table(self, x, z, w, h, d, leg=4.5, top=3):
        for sx in (-1, 1):
            for sz in (-1, 1):
                self.block(x + sx * (w - leg) / 2, z + sz * (d - leg) / 2, leg, h - top, leg, name="Pied")
        self.block(x, z, w, top, d, base=h - top, name="Table")

    def wallrun(self, x, z, w, h, d, base=0):
        self.block(x, z, w, h, d, base=base, color=BLUE, name="MurWallRun")

    def bar(self, x, y, z, length, yaw=0, posts=False):
        """yaw 0 : barre le long de x. Avec posts, deux poteaux la tiennent."""
        self.part("Barre", [length, 0.6, 0.6], [x, y, z], yaw, ORANGE, False, tag="Barre", CanCollide=False)
        if posts:
            a = math.radians(yaw)
            for side in (-1, 1):
                offset = side * length / 2
                px, pz = x + offset * math.cos(a), z - offset * math.sin(a)
                self.part("Poteau", [0.8, y + 0.6, 0.8], [px, (y + 0.6) / 2, pz], yaw, DARK, False)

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

    def shell(self, w, d, wall=24, thick=5, ceiling=46):
        """Sol, murs, et au-dessus des murs une barrière invisible pour ne pas sortir."""
        self.part("Sol", [w, 2, d], [0, -1, 0], color=FLOOR)
        for side in (-1, 1):
            self.part("Mur", [w + 2 * thick, wall + 2, thick], [0, wall / 2 - 1, side * (d + thick) / 2])
            self.part("Mur", [thick, wall + 2, d], [side * (w + thick) / 2, wall / 2 - 1, 0])
            hidden = dict(grid=False, Transparency=1, CanQuery=False, CastShadow=False)
            high = ceiling - wall
            self.part("Limite", [w + 2 * thick, high, thick], [0, wall + high / 2, side * (d + thick) / 2], **hidden)
            self.part("Limite", [thick, high, d], [side * (w + thick) / 2, wall + high / 2, 0], **hidden)
        self.part("Limite", [w, 2, d], [0, ceiling + 1, 0], grid=False, Transparency=1, CanQuery=False, CastShadow=False)

    def spawns(self, x, z):
        for team, side in ((1, 1), (2, -1)):
            self.part(
                f"Depart{team}", [4, 1, 4], [side * x, 3.5, side * z], grid=False,
                Transparency=1, CanCollide=False, CanQuery=False, CanTouch=False, CastShadow=False,
            )

    def model(self):
        model = {"className": "Model", "children": self.parts}
        if self.attributes:
            model["properties"] = {"Attributes": {k: {"Float64": v} for k, v in self.attributes.items()}}
        return model

    def save(self):
        text = json.dumps(self.model(), ensure_ascii=False, separators=(",", ":"))
        (OUT / f"{self.name}.model.json").write_text(text.replace('{"name"', '\n{"name"') + "\n")


def cube():
    """Petite et nerveuse : une table au centre, tout est à portée de saut."""
    m = Map("Cube", {"JoueursMax": 2})
    m.shell(72, 96)
    m.table(0, 0, 22, 12, 22)

    def half():
        m.block(22, 0, 6, 9, 18)
        m.bar(15, 8, 0, 8)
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
    m = Map("Diagonale", {"JoueursMax": 4})
    m.shell(90, 130, wall=26)
    m.table(0, 0, 20, 12, 16)

    def half():
        m.block(20, 0, 12, 9, 8)
        m.block(39, 0, 12, 9, 8)
        m.bar(29.5, 8, 0, 7)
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
    """Longue et étroite : un couloir de wall run au milieu, avec des barres pour monter sur les murs."""
    m = Map("Canyon", {"JoueursMax": 4})
    m.shell(72, 160, wall=28, ceiling=50)
    m.table(0, 0, 16, 12, 16)

    def half():
        for x in (-12, 12):
            m.wallrun(x, 28, 3, 17, 32)
        m.bar(0, 10, 22, 21)
        m.bar(0, 10, 36, 21)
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
    """Grande, pour le 2v2 : quatre tours reliées au centre par des tyroliennes."""
    m = Map("Tours", {"JoueursMax": 4, "JoueursMin": 4})
    m.shell(140, 150, wall=30, ceiling=54)
    m.table(0, 0, 28, 16, 28, leg=5.5)

    def half():
        m.block(-40, 38, 14, 18, 14)
        m.ramp(-40, 56, 10, 18, 22, 180)
        m.zipline([-37, 25.5, 35], [-9, 22.5, 9], (18, 16))
        m.block(40, 38, 14, 18, 14)
        m.block(40, 53, 14, 6, 6)
        m.bar(40, 13, 48, 12, posts=True)
        m.zipline([37, 25.5, 35], [9, 22.5, 9], (18, 16))
        m.wallrun(0, 40, 44, 16, 3)
        m.wallrun(44, 0, 3, 16, 40)
        m.bar(19, 11, 0, 10)
        m.block(26, 0, 4, 12, 10)
        m.block(-22, 24, 14, 6, 5, -45)
        m.block(22, 24, 14, 6, 5, 45)
        m.arch(58, 18, 16, 11, 5)
        m.arch(-58, 18, 16, 11, 5)
        m.block(0, 57, 20, 7, 5)

    m.pair(half)
    m.spawns(0, 68)
    return m


def lobby():
    """On apparaît face au grand portail des duels. Derrière : mannequins. À gauche : wall run. À droite : parcours."""
    m = Map("Lobby")
    m.shell(136, 150, wall=26, ceiling=50)
    m.part("Spawn", [14, 1, 14], [0, 0.1, 42], grid=True, color=WHITE)
    m.parts[-1]["className"] = "SpawnLocation"
    m.parts[-1]["properties"].update({"Neutral": True, "Duration": 0})

    # Portail : une arche par file d'attente, et le nom du jeu au-dessus
    for name, x, color in (("Bot", -25, GREEN), ("Duel1v1", 0, ORANGE), ("Duel2v2", 25, RED)):
        m.arch(x, 0, 20, 15, 6, leg=3.5, top=3)
        m.part(name, [12.5, 0.4, 12.5], [x, 0.2, 0], color=color)
    m.block(0, 0, 70, 9, 6, base=15, name="Panneau")
    m.parts[-1]["children"].append(sign("RUMBLERS"))
    for side in (-1, 1):
        m.block(side * 24, 30, 14, 5, 5, side * 30)
        m.block(side * 18, 58, 12, 7, 6, side * -20)
        m.arch(side * 40, 62, 18, 11, 5)

    # Salle d'entraînement, derrière le portail (positions des mannequins : TrainingDummies.luau)
    m.block(0, -58, 44, 14, 3, name="MurStun")
    for side in (-1, 1):
        m.block(side * 27, -34, 5, 7, 16)

    # Couloir de wall run avec une barre, à gauche
    m.wallrun(-61, -4, 3, 18, 64)
    m.wallrun(-43, -4, 3, 18, 64)
    m.bar(-52, 10, -20, 15)
    m.block(-52, -58, 18, 9, 10)

    # Parcours, à droite : rampe, plateforme, barre, puis tyrolienne au-dessus de la place
    m.table(54, -44, 20, 12, 20)
    m.block(54, -16, 14, 9, 10)
    m.bar(54, 8, -27.5, 13, 90)
    m.ramp(54, 12, 12, 16, 26)
    m.block(54, 33, 14, 16, 16)
    m.zipline([54, 23.5, 36], [-38, 13, 46], (16, 0))
    return m


if __name__ == "__main__":
    OUT.mkdir(exist_ok=True)
    for build in (lobby, cube, diagonale, canyon, tours):
        result = build()
        result.save()
        print(f"{result.name} : {len(result.parts)} pièces")
