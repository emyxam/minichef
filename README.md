# miniChef

Rogue-like de tir en vue de dessus, en dessin vectoriel HD. Un chef **miniature** descend les étages
d'une cuisine géante tenue par une brigade d'aliments rebelles. Chaque étage est **généré** à partir
de la graine de la partie. Les portes se ferment pendant les combats. On trouve des **armes**
(poivrier, siphon à chantilly, tire-bouchon…) et on choisit des **bonus** (1 parmi 3). Un **boss**
garde la trappe de chaque étage.
Le **plat du jour** cuit pendant l'étage : le servir avant qu'il brûle rapporte une récompense.
Les **frigos** sauvegardent la partie (une fois chacun) : après un KO, on y reprend. Sans frigo, le KO
termine la partie, mais les **ingrédients** ramassés sont gardés : en **cuisine**, ils deviennent des
recettes qui améliorent toutes les parties suivantes.
Tout commence à **la brigade**, la cuisine de départ jouable : on y choisit son arme, on cuisine, on
s'entraîne sur les mannequins, puis le **monte-charge** lance une partie au hasard.
Moteur : **Godot 4.8** (GDScript).

Plan de développement : [docs/PLAN.md](docs/PLAN.md)

## Lancer le jeu

1. Installer [Godot 4.8](https://godotengine.org/download) (version standard, pas .NET).
2. Ouvrir Godot → *Importer* → sélectionner `project.godot`.
3. Appuyer sur **F5**.

### Générer l'exécutable Windows

Prérequis : le modèle d'export `windows_release_x86_64.exe` de Godot 4.8 doit se trouver dans
`%APPDATA%\Godot\export_templates\4.8.stable\` (Godot → *Éditeur* → *Gérer les modèles d'export*).

```
godot --headless --path . --export-release "Windows" build/miniChef.exe
```

Le résultat est un `.exe` autonome (données intégrées), qui ne nécessite pas Godot.

## Contrôles

Les touches lettres suivent leur **position** sur le clavier : ZQSD en AZERTY, WASD en QWERTY.

| Action | Clavier + souris | Manette |
|---|---|---|
| Courir (8 directions) | ZQSD / WASD ou flèches | Stick gauche / croix |
| Viser | Souris | Stick droit |
| Tirer (maintenir) | Clic gauche (ou J) | Gâchette droite |
| **Glissade** (invincible) | Espace, Maj ou clic droit | A / LB |
| Interagir (coffre, cloche, arme, épicerie, trappe, frigo…) | E | X |
| Changer d'arme | Tab, R, molette, ou 1-2-3 | Y |
| Pause | Échap | Start |

## Contenu

- **3 étages** : le Garde-manger, les Fourneaux, la Chambre froide. Chacun a son décor, ses ennemis, son plat du jour et son boss
- **Donjon généré** : 9 à 13 salles reliées en arbre, avec un trésor, une épicerie et le boss au bout du plus long chemin ; obstacles (caisses, sacs de farine, bocaux, tonneaux, comptoirs, fourneaux…) en motifs symétriques, certains cassables
- **7 ennemis** : mouche, boulette (charge), cosse sniper (rafales), piment kamikaze (explose), oignon pleureur (anneaux), carotte tireuse (laser de visée), glaçon fou (rebonds)
- **3 boss** : Mama Boulette, le Piment Furieux, le Chou Givré (attaques enchaînées, phase 2 sous 50 % de vie)
- **12 armes** (3 emplacements) : poivrier, siphon à chantilly, lance-olives, chalumeau, tire-bouchon, batteur électrique (cadence qui monte), lance-œufs (explosions), baguette laser (perce tout), couteaux de lancer, salière chercheuse, pistolet à sorbet (ralentit), wok boomerang (revient)
- **20 bonus** cumulables (dégâts, cadence, rebonds, perforation, brûlure, glace, tirs à tête chercheuse, pop-corn à la glissade…)
- **Pièces** pour l'épicerie (cœur, bonus, arme, ingrédient rare)
- **Plat du jour** : battre le boss à temps soigne, rapporte un pourboire et un ingrédient ; s'il brûle, les ennemis s'énervent
- **Frigos** (points de sauvegarde) : un juste avant le boss, un au départ des étages 2 et 3 ; un usage chacun ; reprise après un KO, ou plus tard depuis le titre ou le frigo de la brigade
- **La brigade** (hub) : monte-charge (partie au hasard), râtelier (arme de départ parmi les armes déjà trouvées), livre de recettes, tableau de service, mannequins d'entraînement
- **Sons et musique** générés par code : un son par arme, impacts, explosions, boss… et 5 musiques en boucle (brigade, un thème par étage, boss) ; volumes dans la pause
- **Cuisine** : 6 recettes (omelette, crêpes, pizza, gratin, risotto, fondant) qui débloquent des améliorations permanentes ; garde-manger, statistiques et armes découvertes dans `user://brigade.json`, partie au frigo dans `user://run.json`, volumes dans `user://settings.json`

## Structure

```
assets/td/          art du rogue-like en SVG (rastérisé ×4) — régénérer : python tools/gen_art_td.py
assets/audio/       bruitages et musiques (WAV) — régénérer : python tools/gen_audio.py (numpy requis)
assets/sprites/     ancien art (icônes d'ingrédients et particules encore utilisées) — python tools/gen_art.py
assets/fonts/       polices Fredoka (titres) et Nunito (texte), licence SIL OFL (fichiers OFL_*.txt)
assets/ui/          thème de l'interface (panneaux et boutons arrondis)
game/autoload/      Game (partie, bonus, garde-manger, recettes, armes découvertes, sauvegardes, touches), Sound (sons, musique)
game/data/          Defs (armes, bonus, ennemis, boss, étages, recettes), Spr (planches de sprites)
game/world/         DungeonGen (génération), World (scène de jeu ; hub.tscn = la brigade), Room, Prop, Pickup, Interactable
game/actors/        Player, Enemy, Boss, Bullet, Dummy (mannequin)
game/ui/            interface en jeu, menus, écran titre, cuisine, fin de partie
scripts/            Art (sprites HD), Fx (particules, hit-stop), Catalog (noms et icônes d'ingrédients)
tools/              gen_art_td.py, gen_audio.py, gen_art.py, preview_art.gd (aperçu des SVG), screenshot.tscn (captures)
tests/              godot --headless --fixed-fps 60 --path . res://tests/<test>.tscn
                      smoke_test.tscn  compilation, génération en masse (-- 300 pour 300 graines),
                                       partie simulée, 12 armes, frigo et reprise, brigade, écrans
                      bot_test.tscn    robot joueur : dégâts subis par salle et par boss (-- 6 graines)
legacy/platformer/  ancienne version « jeu de plateforme », ignorée par Godot (voir legacy/README.md)
docs/               plan de développement
```
