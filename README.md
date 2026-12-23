# Rumblers

Jeu Roblox de combat à mains nues (R15, première personne, style cartoon).

## Ouvrir le jeu

- Le plus simple : ouvrir `Rumblers.rbxl` dans Roblox Studio et appuyer sur Play.
- Avec [Rojo](https://rojo.space) : `rojo serve`, puis connecter le plugin Rojo dans Studio.
  Pour recréer le fichier : `rojo build -o Rumblers.rbxl`, puis importer les modèles 3D (voir « Les modèles Blender »),
  sans quoi le lobby et les gants manquent.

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
| le mode ranked : rangs, points, adversaires | `src/shared/Ranks.luau`, et `Config.Ranked` pour le vote |
| le nom et la phrase des maps dans le vote | `src/shared/Maps.luau` |
| la hauteur d'un jump pad | `tools/build_maps.py` (`jumppad`) |
| les mannequins | leur place : `tools/build_maps.py` (`DepartMannequin`), leur comportement : `src/server/TrainingDummies.luau` |
| le décor du lobby (stands, statues, caisses, vitrines...) | `src/server/LobbyDecor.luau` |
| les skins, finishers, effets, caisses, prix et chances | `src/shared/Cosmetics.luau` |
| les pièces, niveaux, quêtes et la boutique du jour | `src/shared/Progress.luau` |
| les achats en Robux | `src/shared/Products.luau` |
| le passe de combat : paliers, récompenses, XP, saison | `src/shared/BattlePass.luau` |
| les règles des échanges entre joueurs | `src/shared/Trading.luau` |
| les lumières, projecteurs, lasers et le spectacle après un K.O. | `src/shared/Config.luau` (`Scene`) |
| les couleurs de néon de chaque map, les gradins, la pyramide | `tools/build_maps.py` (`NEONS`, `stadium`) |
| la zone d'entraînement et ses portails | `src/server/ZoneService.luau` |
| le tutoriel : l'enlever dans Studio, la récompense, les durées | `src/shared/Config.luau` (`Tutorial`) |
| les étapes du tutoriel | leur ordre et ce qu'il faut réussir : `src/shared/Lessons.luau`, les phrases : `src/client/TutorialHud.luau`, la map : `tools/build_maps.py` (`tutoriel`) |
| le temps avant que les bots arrivent en UNRANKED | `src/shared/Config.luau` (`Match.BotDelay...`) |

## Le tutoriel

Un nouveau joueur y arrive tout seul : une petite map rien que pour lui, onze étapes d'environ cinq secondes, puis le retour au
lobby avec 100 pièces. On ne peut pas y perdre : la vie ne descend jamais à zéro. Il n'y a pas de bouton pour le passer en entier, mais un bouton
permet de sauter une étape au bout de 12 secondes (N). Il se rejoue depuis le menu JOUER, page TRAINING.
Dans Studio, rien n'est sauvegardé : il se lance donc à chaque test. Pour l'enlever, mettre `Config.Tutorial.InStudio` à `false`.

## Les duels

Dans la salle des matchs du lobby, chaque stand (1v1, 2v2, 3v3, 4v4) a une plateforme par équipe : bleue et orange. Le duel part
quand les deux équipes sont complètes. Le stand BOTS (plateforme verte) se joue seul ou en groupe, contre autant
de bots. Le premier à 5 manches gagne.
Pour jouer contre des bots tout de suite, il y a la page BOTS du menu JOUER (1v1 à 4v4, avec tout son groupe).
S'il manque toujours du monde sur un stand UNRANKED, des bots complètent au bout de 2 minutes. Tous ceux qui
attendent ce mode sont d'abord réunis, quel que soit leur stand : s'ils tiennent dans une équipe, ils jouent ensemble contre
les bots, sinon ils se partagent les deux équipes. Un groupe n'est jamais séparé.
Après un K.O., on voit par les yeux d'un allié encore en vie (`src/client/Spectator.luau`) : coup de poing et garde changent
d'allié. Les alliés sont en surbrillance bleue, même derrière un mur (`src/client/EnemyBars.luau`).
Les victoires et K.O. contre de vrais joueurs sont sauvegardés une fois le jeu publié
(contre le bot, rien n'est compté).

Le lobby a trois espaces : le hall de départ avec la porte de l'entraînement, la salle des matchs à gauche et la
boutique à droite. Les murs et les néons viennent de `tools/build_maps.py`, les objets de `LobbyDecor.luau`.

Le bouton JOUER du lobby emmène directement au bon stand, de préférence face à quelqu'un qui attend déjà. À la fin d'un
duel, « Rejouer » remet chacun au stand du même mode.

## Le mode ranked

Menu JOUER, page RANKED : 1V1 ou 2V2. On cherche des adversaires au nombre de points proche, tout le monde vote pour une
map parmi trois, puis le match commence. Gagner rapporte environ 28 points, perdre en coûte environ 20, un peu plus ou
un peu moins selon la force d'en face. Quitter en plein match, c'est le perdre.

Rangs : Bronze, Argent, Or, Platine, Diamant, Maître, Légende (trois divisions de 100 points chacun), puis Divin à 2100.
Les trois Divins qui ont le plus de points sont TOP 1, TOP 2 et TOP 3.

- La recherche se fait entre les joueurs du même lobby.
- Dans Studio, sans adversaire, un bot prend la place au bout de 6 secondes pour pouvoir tester.

## Les serveurs privés

Une fois le jeu publié, chaque match part sur son propre serveur, sans le lobby, et ramène ensuite les joueurs avec leur
groupe (`src/server/Servers.luau`). Dans Studio, ou si Roblox n'arrive pas à ouvrir un serveur, le match se joue sur le
serveur du lobby.

## Progression et skins

On gagne des pièces et de l'XP à chaque match (moins contre les bots), avec les trois quêtes du jour et à chaque niveau.
Les pièces ouvrent six caisses ou achètent un objet de la boutique du jour, la même pour tout le monde. La septième
caisse, premium, s'achète en Robux. Un doublon est remplacé par des pièces.

- Le serveur décide de tout (`ProgressService.luau`) : tirage, prix, sauvegarde. Le joueur ne fait que demander.
- Ne jamais changer l'`Id` d'un objet : il est écrit dans les sauvegardes.
- Achats en Robux : les 6 produits existent sur create.roblox.com (leurs prix se changent là-bas), leurs numéros sont dans
  `Products.luau`. Pour en ajouter un, le créer sur le site puis mettre son numéro. À 0, le
  bouton affiche « BIENTÔT » (dans Studio, l'achat est gratuit pour tester).
- Les chances de chaque caisse sont affichées avant l'achat, comme Roblox le demande.
- Le passe de combat (`BattlePass.luau`) avance avec la même XP que les niveaux : 30 paliers, une rangée gratuite et une
  payante. Nouvelle saison : augmenter `SEASON` et changer les récompenses ; les paliers et l'achat repartent à zéro, les
  objets gagnés restent.
- Les titres se portent dans l'inventaire et se voient au-dessus de la tête des autres joueurs, au lobby seulement.
- Échanges (V) : seulement les objets des caisses, quatre par joueur. Toute modification annule les deux accords, et
  l'échange se fait quelques secondes après (`TradeService.luau`). Pas d'échange si Roblox l'interdit dans le pays du joueur.

## Les modèles Blender

Les gants, caisses et décors sont dessinés par `tools/blender` (`gants.py`, `caisses.py`, `decor.py`, `ouvertures.py`, `passe.py`).
`exporter.py` fait un `.glb` ; après l'import dans Studio, `tools/studio/pose_modeles.luau` range tout dans
`ReplicatedStorage.Modeles`. Les couleurs sont dans `Cosmetics.luau` : un nouveau skin ne demande pas de nouveau modèle.

Les supporters des gradins, les oiseaux de l'étourdissement et leurs animations viennent de `supporters.py` : il fait son
propre `.glb` (à ranger aussi avec `pose_modeles.luau`) et écrit `src/shared/ScenePoses.luau`. Les maps ne contiennent que
des blocs « Public », remplacés sur l'écran de chaque joueur par `Supporters.luau` (réglages : `Config.Supporters`).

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

## La musique

C'est « Brute Force » (`sons/musique_combat.mp3`). Elle baisse quelques secondes après un K.O. pour laisser parler
l'annonceur. L'importer dans Roblox, puis coller son numéro dans `SoundIds.luau` (`Music1`). Avec plusieurs morceaux
(`Music2`, `Music3`...), le jeu en tire un au hasard à chaque duel.
Au lobby, elle joue un peu moins fort (`Config.Music.LobbyShare`).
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
| Zone d'entraînement / retour au lobby | L | menu Jouer |
| Liste des touches (réglages, page Touches) | H | |
| Inspecter ses gants (animation spéciale pour les gants premium) | F | L1 |
| Menu de groupe | G | flèche haut |
| Inventaire / boutique / quêtes et passe | T / B / K | |
| Échanger avec un joueur (page ÉCHANGER du menu de groupe) | V | |
| Tableau des scores : dégâts, kills, morts, K/D (en match) | Tab maintenu | flèche droite |
| Wall run | sauter le long d'un mur en avançant | |
| Jump pad (orange) | marcher dessus | marcher dessus |
| Tyrolienne (jaune) | Espace à côté, encore Espace pour lâcher | A |

## Les déplacements

Ils s'inspirent de Rivals : on court sans rien appuyer, et l'élan se garde.

- Glisser puis sauter garde la vitesse. Accroupi maintenu en l'air, on repart en glissade à l'atterrissage.
- Les petits coups ne cassent pas l'élan ; les gros reculs et étourdissements, si.
- L'esquive est un dash, au sol comme en l'air, qui peut couper la fin d'un coup.
- Tout se règle dans `Config.Movement` (gravité, vitesses, élan).

## Tests

`luau tests/run.luau` vérifie les règles de combat sans Roblox. `tests/progression.luau` vérifie les caisses, la boutique,
les quêtes, les niveaux, le passe et les échanges, `tests/ranked.luau` vérifie les rangs et la file ranked : à coller dans la barre de commandes de Studio.

Pour mettre les scripts et les maps dans Studio sans Rojo : `node tools/studio/livraison.js`, puis `tools/studio/pose_maps.luau`.
