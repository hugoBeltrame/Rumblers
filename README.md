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
| les manches, le temps, la force du bot | `src/shared/Config.luau` (`Match` et `Bot`) |
| les maps | `tools/build_maps.py`, puis `python3 tools/build_maps.py` |
| les touches et réglages par défaut | `src/shared/PlayerSettings.luau` |
| la manette et les boutons du téléphone | `src/client/Controls.luau` |
| les mannequins | `src/server/TrainingDummies.luau` |

## Les duels

Dans le lobby, se placer sur une plateforme : contre un bot, 1v1 ou 2v2. Le premier à 5 manches gagne.
Les victoires et K.O. contre de vrais joueurs sont sauvegardés une fois le jeu publié
(contre le bot, rien n'est compté).

## Les groupes

Touche G : inviter les joueurs du serveur (4 maximum), exclure, quitter. Y / N pour répondre à une invitation.
Le chef se place sur une plateforme et tout son groupe part avec lui, dans la même équipe si elle est assez
grande. Un duel entre membres d'un même groupe ne compte pas dans les statistiques.

## Touches

Chaque joueur peut changer ses touches, sa sensibilité et son champ de vision avec P.

| Action | Clavier (AZERTY) | Manette |
| --- | --- | --- |
| Poing / coup chargé | clic / clic maintenu | R2 |
| Garde | clic droit | L2 |
| Kick (aussi en l'air et en glissade) | E | X |
| Frontkick | F | Y |
| Esquive | A | R1 |
| Sprint | Maj | L3 |
| Accroupi, ou glissade en sprintant | C ou Ctrl | B |
| Réglages | P | flèche bas |
| Menu de groupe | G | flèche haut |
| Wall run | sauter le long d'un mur en avançant | |
| Barre (orange) | sauter dessous, puis encore Espace près d'elle | A |
| Tyrolienne (jaune) | Espace à côté, encore Espace pour lâcher | A |

## Tests

`luau tests/run.luau` vérifie les règles de combat sans Roblox.
