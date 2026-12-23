"""Les animations d'ouverture des caisses, une par rareté, posées sur des objets vides dans Blender.
Écrit src/shared/CrateAnimations.luau : les clés de chaque courbe, avec leur courbe d'accélération.

Pistes : Hauteur, Tour (degrés), Penche (degrés), Taille, Ecrase (écrasement, 1 = normal), Ouvert (0 à 1),
Vol (le couvercle s'envole), Lumiere (0 à 1), Skin (hauteur du lot), SkinTaille."""
import os

import bpy

# (temps, valeur, arrivée) ; arrivée = accélération pour rejoindre cette clé
Q, S, B, R, L, I = "QUAD OUT", "SINE IN_OUT", "BACK OUT", "BOUNCE OUT", "LINEAR IN", "QUAD IN"


def secousses(debut, nombre, force, pas=0.09, monte=0.0):
    cles = [(debut, 0, L)]
    for i in range(nombre):
        cles.append((debut + (i + 1) * pas, force * (1 + monte * i) * (-1) ** i, S))
    cles.append((debut + (nombre + 1) * pas, 0, S))
    return cles


OUVERTURES = {
    # Un petit saut et le couvercle s'ouvre
    "Commun": dict(
        Duree=1.5, Eclat=0.75,
        Hauteur=[(0, 6, L), (0.35, 0, R), (0.5, 0, L), (0.65, 0.7, Q), (0.78, 0, I)],
        Ecrase=[(0.3, 1, L), (0.38, 0.86, Q), (0.5, 1, B), (0.76, 1, L), (0.82, 0.88, Q), (0.95, 1, B)],
        Ouvert=[(0.72, 0, L), (1.05, 1, B)],
        Lumiere=[(0.72, 0, L), (0.9, 0.45, Q), (1.5, 0.3, S)],
        Skin=[(0.75, 0.6, L), (1.3, 3.6, B)], SkinTaille=[(0.75, 0, L), (1.2, 1, B)],
    ),
    # Elle frémit deux fois et fait un demi-tour
    "Rare": dict(
        Duree=2.3, Eclat=1.55,
        Hauteur=[(0, 6, L), (0.35, 0, R), (1.15, 0, L), (1.38, 1.6, Q), (1.55, 0, I)],
        Penche=secousses(0.5, 4, 5) + secousses(0.95, 3, 7)[1:],
        Tour=[(1.1, 0, L), (1.55, 360, S)],
        Ecrase=[(0.3, 1, L), (0.38, 0.86, Q), (0.5, 1, B), (1.52, 1, L), (1.6, 0.8, Q), (1.8, 1, B)],
        Ouvert=[(1.53, 0, L), (1.85, 1.05, B)],
        Lumiere=[(0.5, 0, L), (1.1, 0.25, S), (1.5, 0.3, L), (1.62, 0.75, Q), (2.3, 0.45, S)],
        Skin=[(1.55, 0.6, L), (2.1, 3.7, B)], SkinTaille=[(1.55, 0, L), (2.0, 1.05, B)],
    ),
    # Elle s'élève en tournant, puis s'écrase au sol et s'ouvre d'un coup
    "Epique": dict(
        Duree=3.3, Eclat=2.35,
        Hauteur=[(0, 7, L), (0.38, 0, R), (0.7, 0, L), (1.9, 3.4, S), (2.15, 3.6, Q), (2.35, 0, I)],
        Tour=[(0.7, 0, L), (2.1, 720, S)],
        Penche=secousses(1.75, 4, 6, 0.07),
        Ecrase=[(0.33, 1, L), (0.42, 0.84, Q), (0.56, 1, B), (2.34, 1, L), (2.42, 0.62, Q), (2.7, 1, B)],
        Taille=[(1.9, 1, L), (2.15, 1.12, B), (2.35, 1, Q)],
        Ouvert=[(2.35, 0, L), (2.62, 1.15, B)],
        Lumiere=[(0.7, 0, L), (2.1, 0.5, S), (2.34, 0.5, L), (2.42, 1, Q), (3.3, 0.6, S)],
        Skin=[(2.36, 0.5, L), (3.0, 4, B)], SkinTaille=[(2.36, 0, L), (2.9, 1.12, B)],
    ),
    # Trois bonds de plus en plus hauts, un silence, puis le couvercle s'arrache
    "Legendaire": dict(
        Duree=4.4, Eclat=3.3,
        Hauteur=[(0, 8, L), (0.4, 0, R), (0.75, 0, L), (0.95, 0.9, Q), (1.12, 0, I), (1.25, 0, L), (1.5, 1.9, Q), (1.72, 0, I), (1.85, 0, L), (2.2, 3.6, Q), (2.5, 0, I)],
        Tour=[(0.75, 0, L), (1.12, 90, S), (1.25, 90, L), (1.72, 270, S), (1.85, 270, L), (2.5, 720, S)],
        Penche=secousses(2.62, 7, 3, 0.08, 0.35),
        Ecrase=[(1.1, 1, L), (1.18, 0.85, Q), (1.3, 1, B), (1.7, 1, L), (1.78, 0.78, Q), (1.92, 1, B), (2.48, 1, L), (2.58, 0.6, Q), (2.8, 1, B), (3.05, 1, L), (3.28, 0.7, S), (3.45, 1.12, B), (3.7, 1, S)],
        Ouvert=[(3.28, 0, L), (3.5, 1.2, Q)],
        Vol=[(3.28, 0, L), (3.9, 1, Q)],
        Lumiere=[(0.75, 0, L), (2.5, 0.35, S), (3.2, 0.85, S), (3.28, 0.85, L), (3.36, 1.4, Q), (4.4, 0.8, S)],
        Skin=[(3.3, 0.5, L), (4.05, 4.3, B)], SkinTaille=[(3.3, 0, L), (3.95, 1.2, B)],
    ),
    # Elle flotte, tourne de plus en plus vite, se replie jusqu'à disparaître… et explose
    "Mythique": dict(
        Duree=6, Eclat=4.5,
        Hauteur=[(0, 9, L), (0.45, 0, R), (0.8, 0, L), (2.2, 3, S), (3.9, 3.8, S), (4.3, 3.8, L), (4.75, 0, I)],
        Tour=[(0.8, 0, L), (2.2, 360, S), (3.3, 1440, I), (4.0, 3240, L), (4.75, 3600, Q)],
        Penche=secousses(1.6, 6, 4, 0.1, 0.2),
        Ecrase=[(0.4, 1, L), (0.5, 0.8, Q), (0.66, 1, B), (4.73, 1, L), (4.84, 0.7, Q), (5.1, 1, B)],
        Taille=[(2.6, 1, L), (3.4, 1.15, S), (4.05, 0.12, I), (4.45, 0.12, L), (4.62, 1.35, B), (5.0, 1.1, S)],
        Ouvert=[(4.48, 0, L), (4.7, 1.3, Q)],
        Vol=[(4.48, 0, L), (5.3, 1.6, Q)],
        Lumiere=[(0.8, 0, L), (3.4, 0.8, S), (4.05, 0.05, I), (4.45, 0.05, L), (4.55, 2, Q), (6, 1, S)],
        Skin=[(4.5, 2, L), (5.4, 4.8, B)], SkinTaille=[(4.5, 0, L), (5.3, 1.35, B)],
    ),
}
PISTES = ("Hauteur", "Tour", "Penche", "Taille", "Ecrase", "Ouvert", "Vol", "Lumiere", "Skin", "SkinTaille")
LUAU = {"QUAD": "Quad", "SINE": "Sine", "BACK": "Back", "BOUNCE": "Bounce", "LINEAR": "Linear"}
SENS = {"IN": "In", "OUT": "Out", "IN_OUT": "InOut"}


def anime():
    """Pose les clés sur un objet vide par rareté : on peut les regarder et les retoucher dans Blender."""
    bpy.context.scene.render.fps = 100
    for nom, ouverture in OUVERTURES.items():
        vide = bpy.data.objects.new(f"Ouverture_{nom}", None)
        bpy.context.scene.collection.objects.link(vide)
        for piste in PISTES:
            for temps, valeur, _ in ouverture.get(piste, []):
                vide[piste] = float(valeur)
                vide.keyframe_insert(f'["{piste}"]', frame=temps * 100)


def exporte():
    anime()
    ici = os.path.dirname(os.path.abspath(__file__))
    lignes = [
        "--!strict", "-- stylua: ignore start",
        "-- Créé par tools/blender/ouvertures.py. Ne pas modifier à la main.",
        "-- Une clé : { temps, valeur, accélération pour y arriver }.",
        "local L, S, Q, I, B, R = \"Linear In\", \"Sine InOut\", \"Quad Out\", \"Quad In\", \"Back Out\", \"Bounce Out\"", "return {",
    ]
    court = {L: "L", S: "S", Q: "Q", I: "I", B: "B", R: "R"}
    for nom, o in OUVERTURES.items():
        lignes.append(f"\t{nom} = {{ Duree = {o['Duree']}, Eclat = {o['Eclat']}, Pistes = {{")
        for piste in PISTES:
            if piste in o:
                cles = ", ".join(f"{{ {round(t, 3):g}, {round(v, 3):g}, {court[a]} }}" for t, v, a in o[piste])
                lignes.append(f"\t\t{piste} = {{ {cles} }},")
        lignes.append("\t} },")
    lignes.append("}")
    with open(os.path.join(ici, "..", "..", "src", "shared", "CrateAnimations.luau"), "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lignes) + "\n")
