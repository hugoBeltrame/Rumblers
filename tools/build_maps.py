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
NAVY = [0.12, 0.17, 0.33]
CYAN = [0.25, 0.85, 1.0]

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
                "family": "rbxasset://fonts/families/LuckiestGuy.json", "weight": "Regular", "style": "Normal",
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


def attributes(values):
    kinds = {bool: "Bool", int: "Float64", float: "Float64", str: "String"}
    return {name: {kinds[type(value)]: value} for name, value in values.items()}


class Map:
    def __init__(self, name, attributes=None, origin=(0, 0)):
        """origin : position (x, z) dans le monde, pour une map posée directement dans le Workspace."""
        self.name, self.attributes, self.origin, self.parts = name, attributes, origin, []
        self.turned = False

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
            "Color": color,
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

    def bar(self, x, y, z, length, yaw=0, posts=False, ground=0):
        """yaw 0 : barre le long de x. Avec posts, deux poteaux la tiennent."""
        self.part("Barre", [length, 0.6, 0.6], [x, y, z], yaw, ORANGE, False, tag="Barre", CanCollide=False)
        if posts:
            a = math.radians(yaw)
            for side in (-1, 1):
                offset = side * length / 2
                px, pz = x + offset * math.cos(a), z - offset * math.sin(a)
                self.part("Poteau", [0.8, y + 0.6 - ground, 0.8], [px, (y + 0.6 + ground) / 2, pz], yaw, DARK, False)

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

    def shell(self, w, d, wall=24, thick=5, ceiling=46, door=None):
        """Sol, murs, et au-dessus des murs une barrière invisible pour ne pas sortir.
        door : (largeur, hauteur) d'une ouverture dans le mur du fond (-z)."""
        self.part("Sol", [w, 2, d], [0, -1, 0], color=FLOOR)
        for side in (-1, 1):
            z = side * (d + thick) / 2
            if door and side == -1:
                width = (w + 2 * thick - door[0]) / 2
                for left in (-1, 1):
                    self.part("Mur", [width, wall + 2, thick], [left * (door[0] + width) / 2, wall / 2 - 1, z])
                self.part("Mur", [door[0], wall - door[1], thick], [0, (wall + door[1]) / 2, z])
            else:
                self.part("Mur", [w + 2 * thick, wall + 2, thick], [0, wall / 2 - 1, z])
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
            model["properties"] = {"Attributes": attributes(self.attributes)}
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
    m = Map("Diagonale", {"JoueursMax": 6})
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
    m = Map("Canyon", {"JoueursMax": 6})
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
    """Grande, du 2v2 au 4v4 : quatre tours reliées au centre par des tyroliennes."""
    m = Map("Tours", {"JoueursMax": 8, "JoueursMin": 4})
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


def booth(m, side, z, title, key, size, bots=False):
    """Un stand de duel contre un mur : une plateforme ronde et un compteur par équipe."""
    x, yaw = side * 50.5, -90 * side
    m.block(x, z, 19, 0.8, 29, name="Estrade")
    m.part("Enseigne", [22, 5, 1.5], [side * 40.6, 17, z], yaw, NAVY, False)
    m.write(title)
    m.part("Lampe", [0.4, 7, 7], [x, 19.7, z], color=[1, 0.95, 0.8], grid=False, upright=True, Material="Neon")
    m.parts[-1]["children"] = [{
        "name": "Lumiere", "className": "SpotLight",
        "properties": {"Face": "Left", "Angle": 100, "Range": 26, "Brightness": 2, "Color": [1, 0.92, 0.75]},
    }]
    teams = [(1, 0)] if bots else [(1, 6.8), (2, -6.8)]
    for team, offset in teams:
        color = [0.45, 0.85, 0.55] if bots else (BLUE if team == 1 else ORANGE)
        m.part(
            f"Plateforme_{key}_{team}", [0.6, 10, 10], [x, 1.1, z + offset], color=color, grid=False, upright=True,
            tag="PlateformeDuel", attrs={"Stand": key, "Equipe": team, "Taille": size, "Bots": bots},
        )
        m.part(f"Compteur_{key}_{team}", [9, 9, 0.4], [side * 59.6, 9, z + offset], yaw, WHITE, False)
        m.write("SOLO" if bots else f"0/{size}", NAVY)


def lobby():
    """Un hall : les stands de duel sur les côtés, la porte de l'entraînement au fond, des balcons au-dessus."""
    m = Map("Lobby")
    m.shell(120, 170, wall=44, ceiling=62, door=(44, 30))
    m.part("Tapis", [18, 0.2, 134], [0, 0.1, -18], color=[0.72, 0.84, 0.98])
    m.part("Spawn", [16, 1, 16], [0, 0.1, 62], color=WHITE)
    m.parts[-1]["className"] = "SpawnLocation"
    m.parts[-1]["properties"].update({"Neutral": True, "Duration": 0})

    booth(m, -1, 34, "1V1", "1V1_A", 1)
    booth(m, -1, 2, "2V2", "2V2", 2)
    booth(m, -1, -30, "BOTS", "BOTS", 4, bots=True)
    booth(m, 1, 34, "1V1", "1V1_B", 1)
    booth(m, 1, 2, "3V3", "3V3", 3)
    booth(m, 1, -30, "4V4", "4V4", 4)

    # Grande arche avec le nom du jeu
    m.arch(0, 20, 40, 21, 4, leg=5, top=7)
    m.part("Titre", [30, 6, 0.4], [0, 17.5, 22.2], color=NAVY, grid=False)
    m.write("RUMBLERS", ORANGE)

    for side in (-1, 1):
        # Balcon au-dessus des stands : on y monte par la rampe ou par la barre
        m.block(side * 50.5, 2, 19, 2, 100, base=20, name="Balcon")
        for z in (50, 18, -14, -46):
            m.block(side * 42, z, 3, 20, 3, name="Pilier")
        m.ramp(side * 50.5, 68.5, 12, 22, 33, 180)
        m.wallrun(side * 59.8, 2, 0.4, 13, 92, base=24)
        m.block(side * 50, -62, 14, 8, 10)
        m.bar(side * 50, 16, -55, 12, posts=True)
        # Murs de wall run de chaque côté de la porte
        m.wallrun(side * 29, -60, 3, 20, 34)
        # Bancs
        m.block(side * 22, 52, 12, 4, 4, side * 25, name="Banc")
        m.block(side * 26, -28, 4, 4, 14, name="Banc")
    # Poutres du plafond
    for z in (66, 34, 2, -30, -62):
        m.block(0, z, 120, 3, 3, base=40, name="Poutre")
    m.zipline([-44, 31.5, 44], [44, 30, 8], (22, 22))
    m.zipline([44, 31.5, -8], [-44, 30, -44], (22, 22))

    # Tableau des joueurs du serveur
    m.part("Classement", [28, 22, 1], [-41, 31.5, -84.4], color=NAVY, grid=False)
    m.write("EN LIGNE")
    m.part("Conseils", [28, 22, 1], [41, 31.5, -84.4], color=NAVY, grid=False)
    m.write("PASSE LA PORTE POUR T'ENTRAÎNER AVEC TOUT LE SERVEUR", CYAN)

    # Porte de la zone d'entraînement : deux battants ouverts sur une salle bleue
    dark = dict(color=[0.07, 0.12, 0.3], grid_color=CYAN, grid_transparency=0.25)
    m.part("SolSalle", [44, 2, 34], [0, -1, -102], **dark)
    m.part("PlafondSalle", [44, 2, 30], [0, 31, -104], **dark)
    m.part("FondSalle", [48, 34, 2], [0, 15, -118], **dark)
    m.part("Neon", [38, 12, 0.4], [0, 19, -116.7], color=[0.07, 0.12, 0.3], grid=False)
    m.write("ENTRAÎNEMENT", CYAN)
    m.part("CompteurZone", [18, 4, 0.4], [0, 9, -116.7], color=[0.07, 0.12, 0.3], grid=False)
    m.write("0 JOUEUR")
    for side in (-1, 1):
        m.part("MurSalle", [2, 34, 30], [side * 23, 15, -104], **dark)
        m.block(side * 24.5, -80, 2, 30, 14, side * 25, name="Battant")
        m.part("Bordure", [1, 30, 1], [side * 21.5, 15, -84.6], color=CYAN, grid=False, Material="Neon")
    m.part("Bordure", [44, 1, 1], [0, 29.5, -84.6], color=CYAN, grid=False, Material="Neon")
    m.part(
        "PortailEntrainement", [42, 30, 1], [0, 15, -98], color=CYAN, grid=False, Material="Neon",
        Transparency=0.75, CanCollide=False, CanQuery=False, CastShadow=False,
    )
    return m


def entrainement():
    """La zone d'entraînement de tout le serveur : 260 x 260, avec quatre étages et des tyroliennes partout."""
    m = Map("Entrainement", origin=(-1000, 0))
    m.shell(260, 260, wall=60, ceiling=90)

    # Citadelle centrale : trois étages (14, 28 et 40)
    m.table(0, 0, 44, 14, 44, leg=7)
    m.table(0, 0, 30, 14, 30, leg=5, base=14)
    m.block(0, 0, 18, 12, 18, base=28, name="Sommet")

    def quarter(x, z):
        """Une tour d'angle : base accessible par une rampe, sommet par une barre."""
        sx, sz = (1 if x > 0 else -1), (1 if z > 0 else -1)
        m.block(x, z, 28, 16, 28, name="BaseTour")
        m.block(x, z, 14, 18, 14, base=16, name="Tour")
        m.ramp(x, z + sz * 28, 12, 16, 28, 180 if sz > 0 else 0)
        m.bar(x - sx * 10.5, 28, z, 7)
        m.zipline([x - sx * 4, 41.5, z - sz * 4], [sx * 13, 35, sz * 13], (34, 28))

    def half():
        quarter(85, 85)
        quarter(-85, 85)
        m.ramp(0, 36, 12, 14, 28, 180)
        m.bar(18.5, 21.5, 0, 7)
        m.bar(12, 35, 0, 6)
        # Tyrolienne le long du bord, d'une tour à l'autre
        m.zipline([90, 41.5, 81], [90, 41, -81], (34, 34))
        # Passerelle est / ouest
        m.table(82, 0, 28, 18, 26, leg=6)
        m.ramp(82, 27, 10, 18, 28, 180)
        m.wallrun(56, 34, 3, 24, 40)
        m.wallrun(56, -34, 3, 24, 40)
        # Couloir nord / sud : wall run et barres sur deux niveaux
        for x in (-15, 15):
            m.wallrun(x, 84, 3, 26, 46)
        m.bar(0, 10, 72, 27)
        m.bar(0, 20, 84, 27)
        m.bar(0, 10, 96, 27)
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


if __name__ == "__main__":
    OUT.mkdir(exist_ok=True)
    for build in (lobby, entrainement, cube, diagonale, canyon, tours):
        result = build()
        result.save()
        print(f"{result.name} : {len(result.parts)} pièces")
