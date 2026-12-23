# Ancienne version : jeu de plateforme

Avant le virage vers le rogue-like en vue de dessus (décembre 2026), miniChef était
un jeu de plateforme de côté (« le niveau cuit en temps réel »), avec des niveaux
générés par salles. Son code est rangé ici tel quel, pour mémoire.

Le fichier `.gdignore` empêche Godot d'importer ce dossier : rien ici n'est chargé
par le jeu actuel. Pour le relancer, il faudrait remettre les dossiers à leur place
d'origine (`scenes/`, `scripts/autoload`, `scripts/gen`, `scripts/ui`,
`scripts/data/levels.gd`, `tests/`, `tools/screenshot.gd`), l'autoload `GameState`,
la scène principale `res://scenes/ui/title.tscn` et la résolution 320 × 180.
