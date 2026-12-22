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
| les touches | `src/client/Controls.luau` |
| les mannequins | `src/server/TrainingDummies.luau` |

## Touches

| Action | Clavier (AZERTY) | Manette |
| --- | --- | --- |
| Poing / coup chargé | clic / clic maintenu | R2 |
| Garde | clic droit | L2 |
| Kick (aussi en l'air et en glissade) | E | X |
| Frontkick | F | Y |
| Esquive | A | R1 |
| Sprint | Maj | L3 |
| Accroupi, ou glissade en sprintant | C ou Ctrl | B |
| Wall run | sauter le long d'un mur en avançant | |

## Tests

`luau tests/run.luau` vérifie les règles de combat sans Roblox.
