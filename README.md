# Rumblers

Jeu Roblox de combat à mains nues (R15, première personne, style cartoon).

## Ouvrir le jeu

- Le plus simple : ouvrir `Rumblers.rbxl` dans Roblox Studio et appuyer sur Play.
- Avec [Rojo](https://rojo.space) : `rojo serve`, puis connecter le plugin Rojo dans Studio.
  Pour recréer le fichier : `rojo build -o Rumblers.rbxl`.

Dans les paramètres du jeu, le type d'avatar doit être **R15**.

## Où changer quoi

| Je veux changer... | Fichier |
| --- | --- |
| dégâts, vitesses, reculs, durées, caméra | `src/shared/Config.luau` |
| les animations | `src/shared/AnimationIds.luau` |
| les sons | `src/shared/SoundIds.luau` |
| la voix de l'annonceur, le volume du public | `src/shared/Config.luau` (`Announcer` et `Crowd`) |
| les manches, le temps, la force du bot | `src/shared/Config.luau` (`Match` et `Bot`) |
| les maps | `tools/build_maps.py`, puis `python3 tools/build_maps.py` |
| les touches et réglages par défaut | `src/shared/PlayerSettings.luau` |
| la manette | `src/client/Controls.luau` |
| les boutons du téléphone | `src/client/TouchButtons.luau` |
| le style des interfaces (couleurs, polices, boutons) | `src/client/Ui.luau` |
| les icônes | `tools/build_icons.js` |
| les mannequins | leur place : `tools/build_maps.py` (`DepartMannequin`), leur comportement : `src/server/TrainingDummies.luau` |
| les stands de duel du lobby | `tools/build_maps.py` (`booth`) |
| les lumières, projecteurs, lasers et le spectacle après un K.O. | `src/shared/Config.luau` (`Scene`) |
| les couleurs de néon de chaque map, les gradins, la pyramide | `tools/build_maps.py` (`NEONS`, `stadium`) |
| la zone d'entraînement et ses portails | `src/server/ZoneService.luau` |

## Les duels

Dans la salle des duels du lobby, chaque stand (1v1, 2v2, 3v3, 4v4) a une plateforme par équipe : bleue et orange. Le duel part
quand les deux équipes sont complètes. Le stand BOTS (plateforme verte) se joue seul ou en groupe, contre autant
de bots. Le premier à 5 manches gagne.
Les victoires et K.O. contre de vrais joueurs sont sauvegardés une fois le jeu publié
(contre le bot, rien n'est compté).

Le décor du lobby (poings géants, ring, bornes d'arcade, salon, sacs de frappe...) est dans `tools/build_maps.py` : une fonction
par objet, placés dans `lobby()`.

Le lobby a trois espaces : le hall de départ avec la porte de l'entraînement, la salle des duels à gauche et la salle
des box à droite. Dans celle-ci, les 6 socles (`EmplacementBox_1` à `6`) et l'estrade (`EspaceLibre_1`) sont vides
exprès : ils attendent les box, la boutique, etc.

Le bouton JOUER du lobby emmène directement au bon stand, de préférence face à quelqu'un qui attend déjà. À la fin d'un
duel, « Rejouer » remet chacun au stand du même mode.

## Les interfaces

Tout est en style néon : fond bleu nuit, bleu pour soi, rose pour l'adversaire et le bouton principal. Les pièces
communes (panneaux, boutons, icônes, menus) sont dans `Ui.luau`, les lasers et néons animés des menus dans `NeonFx.luau`, et tout s'adapte à la taille de l'écran.
Le lobby est dans `LobbyHud.luau`, le combat dans `Hud.luau`, le score dans `MatchHud.luau`, la fin de duel dans
`EndScreen.luau`. Les icônes viennent de Phosphor (licence MIT).

## La zone d'entraînement

La grande porte au fond du lobby mène à une très grande map où tout le serveur peut se battre librement, avec des
mannequins. Après un K.O., on réapparaît sur place, protégé 2 secondes ou jusqu'à sa première attaque. Rien n'y est
compté. Les portails orange ramènent au lobby. Dans le lobby, les coups ne font pas de dégâts.

## Les sons du public

Les fichiers sont dans `sons/` (sources : `sons/CREDITS.md`). Pour les entendre dans le jeu : les importer
dans Roblox avec le compte qui publie le jeu, puis coller leurs numéros dans `src/shared/SoundIds.luau` (`Crowd...`).
L'annonceur n'a besoin d'aucun fichier : c'est la voix de synthèse de Roblox.

## La musique de combat

C'est « Brute Force » (`sons/musique_combat.mp3`). Elle baisse quelques secondes après un K.O. pour laisser parler
l'annonceur. L'importer dans Roblox, puis coller son numéro dans `SoundIds.luau` (`Music1`). Avec plusieurs morceaux
(`Music2`, `Music3`...), le jeu en tire un au hasard à chaque duel.
Chaque joueur règle son volume avec P, « Musique (%) ».

## Les groupes

Touche G : inviter les joueurs du serveur (4 maximum), exclure, quitter. Y / N pour répondre à une invitation.
Le chef se place sur une plateforme et tout son groupe part avec lui dans cette équipe, même depuis la zone
d'entraînement. Pour jouer l'un contre l'autre, chacun se met sur sa plateforme. Un duel entre membres d'un même groupe ne compte pas dans les statistiques.

## Touches

Chaque joueur peut changer ses touches, sa sensibilité et son champ de vision avec P.

| Action | Clavier (AZERTY) | Manette |
| --- | --- | --- |
| Poing / coup chargé | clic / clic maintenu | R2 |
| Garde | clic droit | L2 |
| Frontkick (au sol) | E | X |
| Coup de pied vers le sol (en l'air) : gros impact autour de soi | E | X |
| Esquive | A | R1 |
| Sprint | Maj | L3 |
| Glissade (en bougeant), sinon accroupi | C ou Ctrl | B |
| Double saut | Espace en l'air | A |
| Réglages | P | flèche bas |
| Choisir un mode de jeu | J | Y |
| Zone d'entraînement / retour au lobby | T | menu Jouer |
| Liste des touches (réglages, page Touches) | H | |
| Menu de groupe | G | flèche haut |
| Wall run | sauter le long d'un mur en avançant | |
| Barre (orange) | sauter dessous, puis encore Espace près d'elle | A |
| Tyrolienne (jaune) | Espace à côté, encore Espace pour lâcher | A |

## Les déplacements

Ils s'inspirent de Rivals : on court sans rien appuyer, et l'élan se garde.

- Glisser puis sauter garde la vitesse. Accroupi maintenu en l'air, on repart en glissade à l'atterrissage.
- Les petits coups ne cassent pas l'élan ; les gros reculs et étourdissements, si.
- L'esquive est un dash, au sol comme en l'air, qui peut couper la fin d'un coup.
- Tout se règle dans `Config.Movement` (gravité, vitesses, élan).

## Tests

`luau tests/run.luau` vérifie les règles de combat sans Roblox.
