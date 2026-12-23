# Vidéos TikTok

L'enregistreur vidéo de Studio ne marche pas sur ce PC (« NoDeviceSupport »). On enregistre donc les mouvements d'un
vrai match de bots, puis on le rejoue image par image avec une caméra libre.

1. Dans Studio (Edit) : mettre `Tournage.luau` dans un ModuleScript temporaire `ReplicatedStorage.TikKitTemp`, et faire
   renvoyer `false` à `Servers.available()` (sinon le match ouvre un autre serveur, sans le module).
2. Écran : simulateur d'appareil « Tiktok » 1536x864, portrait, échelle ActualResolution, qualité 21.
3. Lancer Play, choisir la map côté serveur (attributs JoueursMin/JoueursMax), quitter le tutoriel, lancer `BOTS_4V4`.
4. Côté client : `R.arena = la map`, `R.record(66)`, puis couper les scripts du serveur avant la fin du match.
5. `R.build()`, `R.voiles()`, `R.find()` classe les meilleurs coups, `R.preview(liste)` en prend une image chacun,
   `R.render({ {plan, images}, ... })` les filme. `Pov.luau` : vue du joueur. `Gants.luau` : gants qui tournent.
6. Les images arrivent dans `%LOCALAPPDATA%\Roblox\tmp-capture-storage` (des numéros peuvent manquer).
   `node prends.js dossier nombre [à sauter]` copie les dernières dans l'ordre.
7. `scen.js` et `mk.js` écrivent les scénarios `v_nom.json`, puis `bash lot.sh nom` monte et exporte (coupes à 110 BPM).
   Il faut `mus.npy` (la musique du jeu, 44100 Hz, stéréo) à côté des scripts.
8. À la fin : supprimer `TikKitTemp`, remettre `Servers`, retirer l'appareil, remettre la qualité sur Automatic.

## Vidéo 9 : « ce jeu en 15 secondes »

- `Scenes15s.luau` : les scènes et le tournage, bloc par bloc, à lancer en Play.
- `prends2.js dossier numéro` : récupère toutes les captures à partir d'un numéro, dans l'ordre.
- `scen.js` contient le montage (`tiktok_9_en_15_secondes`). On peut monter les premières parties pendant que la fin se filme (`film2.py -- images v_NOM.json début fin`).
- La lumière n'est calculée qu'autour du personnage du joueur : il suit la caméra, avec 3,4 s d'attente après chaque changement de lieu.
