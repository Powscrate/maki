# Lemur Run — projet Godot 4

## Lancer
1. Installe Godot 4.7 ou plus récent (https://godotengine.org).
2. Ouvre `project.godot` dans Godot.
3. Appuie sur F5 (ou le bouton ▶).

## Contrôles
- ZQSD / WASD / flèches : se déplacer (relatif à la caméra)
- Maj : courir
- Espace : sauter (appuie une 2e fois en l'air pour un double saut)
- Clic gauche : capture la souris pour tourner la caméra, Échap pour la libérer
- Manette : stick gauche = bouger, stick droit = caméra, A = sauter, X = courir

## Contenu
- `assets/lemur.glb` : lémurien 3D riggé (squelette de 43 os, couleurs par sommets)
  avec les clips **idle**, **walk**, **run**, **jump**, **fall** (et `salut` en bonus).
  Le GLB source mesurait 1,87 m ; il est réduit à 78 % dans le jeu (~1,46 m).
- `scripts/lemur_model.gd` : charge le GLB, corrige son orientation (le modèle source
  regarde vers +Z, le jeu vers -Z), active les couleurs de sommets et pilote
  l'`AnimationPlayer` (fondus entre les états + cadence calée sur la vitesse).
- `scripts/player.gd` : contrôleur (CharacterBody3D) + caméra 3e personne + touches.
- `scripts/main.gd` : niveau de démo (sol, plateformes, escalier, baobabs, ciel, lumière).
- `reference/` : ton image d'origine.

## Animations
Clips de base (pilotés par `player.gd`) :
| Clip  | Boucle | Utilisé pour |
|-------|--------|--------------|
| idle  | oui | immobile |
| walk  | oui | marche |
| run   | oui | course |
| jump  | non | impulsion / montée |
| fall  | oui | chute |
| land  | non | réception (prêt à brancher) |

Clips ajoutés (disponibles dans le GLB, à brancher selon le gameplay) :
- **Locomotion/parkour** : `run_stop`, `turn_left`, `turn_right`, `balance`
- **Grimper / accroche** : `climb_idle`, `climb_up`, `climb_down`, `climb_shimmy`, `ledge_grab`, `ledge_hang`, `ledge_pullup`
- **Actions** : `interact`, `pickup`, `eat`
- **Dégâts/état** : `hit`, `knockback`, `death`, `respawn`
- **Émotes/personnalité lémur** : `look_around`, `call`, `scent`, `sit`, `groom`, `sun_bask`
- **Bonus** : `salut`

Les clips walk/run sont accélérés selon la vitesse réelle du personnage, et les
transitions utilisent un fondu de 0,16 s.

## Régler le feeling
Sélectionne le nœud Player pendant que le jeu tourne, ou modifie les `@export` en haut de
`player.gd` : `walk_speed`, `run_speed`, `jump_velocity`, `max_jumps` (mettre 1 = pas de double saut),
`gravity`.
