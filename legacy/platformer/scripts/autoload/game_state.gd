extends Node
## État global du jeu (autoload "GameState").
##
## Boucle de jeu, façon rogue-like :
##   - une PARTIE enchaîne RUN_STAGES plats (étapes). Chaque niveau est GÉNÉRÉ à
##     partir de la graine de la partie (LevelGen) : il est différent à chaque partie ;
##   - les ingrédients ramassés vont dans le PANIER du niveau, avec l'ingrédient
##     RARE (un par niveau, toujours présent) et les CUILLÈRES D'OR ;
##   - plat servi : le panier rejoint le BUTIN de la partie, on passe à l'étape suivante ;
##   - plat brûlé (ou partie abandonnée) : TOUTE la partie est perdue, butin compris ;
##   - dernière étape servie : le butin entre au GARDE-MANGER pour de bon ;
##   - en cuisine, le garde-manger sert à préparer des RECETTES qui débloquent
##     des améliorations permanentes.
## La progression (garde-manger, recettes, cuillères, partie en cours) est
## sauvegardée dans user://save.json. Quitter en plein niveau = partie abandonnée.

signal basket_changed
signal pantry_changed

const RUN_STAGES := LevelGen.STAGES
## Seuils de note : chaleur atteinte au moment de servir (plus c'est tôt, mieux c'est).
const STAR_THRESHOLDS: Array[float] = [0.5, 0.75]
const SLOW_COOK_FACTOR := 1.25
const SAVE_PATH := "user://save.json"
const SAVE_VERSION := 2

## Faux pendant les tests automatiques : rien n'est lu ni écrit sur le disque.
var persist := true

# Progression permanente
var pantry: Dictionary = {}     ## ingredient_id -> quantité (rares compris)
var upgrades: Dictionary = {}   ## upgrade_id -> true
var cooked: Dictionary = {}     ## recipe_id -> true
var spoons := 0                 ## cuillères d'or rapportées (toutes parties confondues)
var stats := {"runs": 0, "wins": 0, "best_stars": 0}

## Partie en cours ({} si aucune) :
##   seed, stage (étape à jouer), stars (notes des étapes servies),
##   loot (ingrédients gagnés), rares (ids), spoons, in_level (niveau commencé)
var run: Dictionary = {}

## Niveau en cours (perdu si le plat brûle)
var basket: Dictionary = {}     ## ingredient_id commun -> quantité
var level_rare := false
var level_spoons: Array = []    ## index des cuillères ramassées

## Résultat à annoncer sur la carte ({} si rien) : kind = "stage", "won" ou "lost".
var last_result: Dictionary = {}

## Niveau imposé (tests) : remplace le niveau généré s'il n'est pas vide.
var level_override: Dictionary = {}

var _level_cache: Dictionary = {}


func _ready() -> void:
	_setup_inputs()
	load_game()


# --------------------------------------------------------------------- Partie
func has_run() -> bool:
	return not run.is_empty()


## Nouvelle partie : une nouvelle graine (ou celle donnée).
func new_run(seed_value := -1) -> void:
	if seed_value < 0:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		seed_value = rng.randi_range(1, 999_999)
	run = {"seed": seed_value, "stage": 0, "stars": [], "loot": {}, "rares": [], "spoons": 0, "in_level": false}
	_level_cache.clear()
	clear_basket()
	save_game()


func run_seed() -> int:
	return run.get("seed", 0)


func run_stage() -> int:
	return run.get("stage", 0)


## Niveau de l'étape en cours, généré une seule fois.
func current_level_data() -> Dictionary:
	if not level_override.is_empty():
		return level_override
	if not has_run():
		new_run()
	var key := "%d:%d" % [run_seed(), run_stage()]
	if not _level_cache.has(key):
		_level_cache.clear()
		_level_cache[key] = LevelGen.generate(run_seed(), run_stage())
	return _level_cache[key]


## Le niveau commence : s'il est quitté avant la fin, la partie sera perdue.
func start_level() -> void:
	clear_basket()
	if has_run():
		if not run["in_level"] and run_stage() == 0:
			stats["runs"] += 1
		run["in_level"] = true
		save_game()


## Durée de cuisson du niveau courant, améliorations comprises.
func cook_time() -> float:
	var t: float = current_level_data()["time"]
	return t * SLOW_COOK_FACTOR if has_upgrade("slow_cook") else t


func max_dashes() -> int:
	return 2 if has_upgrade("double_dash") else 1


## Note de 1 à 3 toques selon la chaleur au moment de servir.
func stars_for_heat(heat: float) -> int:
	if heat < STAR_THRESHOLDS[0]:
		return 3
	if heat < STAR_THRESHOLDS[1]:
		return 2
	return 1


## Plat servi : le panier rejoint le butin de la partie. Après la dernière
## étape, le butin entre au garde-manger.
func finish_level(stars: int) -> void:
	var level := current_level_data()
	var loot: Dictionary = run["loot"]
	for id: String in basket:
		loot[id] = loot.get(id, 0) + basket[id]
	if level_rare:
		(run["rares"] as Array).append(level["rare"])
	run["spoons"] += level_spoons.size()
	(run["stars"] as Array).append(stars)
	run["stage"] += 1
	run["in_level"] = false
	last_result = {"kind": "stage", "stars": stars, "rare": level["rare"] if level_rare else "",
		"spoons": level_spoons.size()}
	clear_basket()
	if run_stage() >= RUN_STAGES:
		_win_run()
	basket_changed.emit()
	save_game()


func _win_run() -> void:
	var loot: Dictionary = run["loot"]
	for id: String in loot:
		pantry[id] = pantry.get(id, 0) + loot[id]
	for id: String in run["rares"]:
		pantry[id] = pantry.get(id, 0) + 1
	spoons += int(run["spoons"])
	var total := run_stars()
	stats["wins"] += 1
	stats["best_stars"] = maxi(stats["best_stars"], total)
	last_result = {"kind": "won", "stars": total, "loot": loot.duplicate(), "rares": (run["rares"] as Array).duplicate(),
		"spoons": run["spoons"], "seed": run_seed()}
	run = {}
	_level_cache.clear()
	pantry_changed.emit()


## Plat brûlé ou partie abandonnée : tout le butin de la partie est perdu.
func lose_run(reason: String) -> void:
	if not has_run():
		return
	last_result = {"kind": "lost", "reason": reason, "stage": run_stage(), "stars": run_stars(), "seed": run_seed()}
	run = {}
	_level_cache.clear()
	clear_basket()
	save_game()


func run_stars() -> int:
	var total := 0
	for s: int in run.get("stars", []):
		total += s
	return total


## Ingrédients gagnés pendant la partie (rares compris), sans le niveau en cours.
func run_loot() -> Dictionary:
	var out: Dictionary = (run.get("loot", {}) as Dictionary).duplicate()
	for id: String in run.get("rares", []):
		out[id] = out.get(id, 0) + 1
	return out


# ------------------------------------------------------------------ Inventaire
func add_to_basket(id: String) -> void:
	basket[id] = basket.get(id, 0) + 1
	basket_changed.emit()


func pick_rare() -> void:
	level_rare = true
	basket_changed.emit()


func pick_spoon(spoon_index: int) -> void:
	if not level_spoons.has(spoon_index):
		level_spoons.append(spoon_index)
	basket_changed.emit()


func clear_basket() -> void:
	basket.clear()
	level_rare = false
	level_spoons.clear()
	basket_changed.emit()


# -------------------------------------------------------------------- Cuisine
func has_upgrade(id: String) -> bool:
	return upgrades.has(id)


func is_cooked(recipe_id: String) -> bool:
	return cooked.has(recipe_id)


func can_cook(recipe_id: String) -> bool:
	if is_cooked(recipe_id):
		return false
	var needs: Dictionary = Catalog.RECIPES[recipe_id]["needs"]
	for id: String in needs:
		if pantry.get(id, 0) < needs[id]:
			return false
	return true


func cook(recipe_id: String) -> bool:
	if not can_cook(recipe_id):
		return false
	var recipe: Dictionary = Catalog.RECIPES[recipe_id]
	var needs: Dictionary = recipe["needs"]
	for id: String in needs:
		pantry[id] -= needs[id]
	cooked[recipe_id] = true
	upgrades[recipe["upgrade"]] = true
	pantry_changed.emit()
	save_game()
	return true


# ----------------------------------------------------------------- Sauvegarde
func has_save() -> bool:
	return persist and FileAccess.file_exists(SAVE_PATH)


func save_game() -> void:
	if not persist:
		return
	var data := {
		"version": SAVE_VERSION,
		"pantry": pantry,
		"upgrades": upgrades.keys(),
		"cooked": cooked.keys(),
		"spoons": spoons,
		"stats": stats,
		"run": run,
	}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(data, "\t"))


func load_game() -> void:
	if not has_save():
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if not data is Dictionary:
		push_warning("Sauvegarde illisible, nouvelle partie.")
		return
	pantry.clear()
	var saved_pantry: Dictionary = data.get("pantry", {})
	for id: String in saved_pantry:
		if Catalog.INGREDIENTS.has(id):
			pantry[id] = int(saved_pantry[id])
	upgrades = _set_from(data.get("upgrades", []))
	cooked = _set_from(data.get("cooked", []))
	# Version 1 (niveaux faits main) : les cuillères étaient rangées par niveau.
	if int(data.get("version", 1)) < 2:
		spoons = 0
		var by_level: Dictionary = data.get("spoons_found", {})
		for k: String in by_level:
			spoons += (by_level[k] as Array).size()
		run = {}
	else:
		spoons = int(data.get("spoons", 0))
		var saved_stats: Dictionary = data.get("stats", {})
		for k: String in stats:
			stats[k] = int(saved_stats.get(k, 0))
		run = _load_run(data.get("run", {}))
	resolve_interrupted_run()


## Le jeu a été quitté en plein niveau : la partie est perdue (pas de triche
## en quittant juste avant que le plat ne brûle).
func resolve_interrupted_run() -> void:
	if has_run() and run["in_level"]:
		lose_run("quit")


func _load_run(d: Dictionary) -> Dictionary:
	if d.is_empty() or not d.has("seed"):
		return {}
	var loot := {}
	var saved_loot: Dictionary = d.get("loot", {})
	for id: String in saved_loot:
		if Catalog.INGREDIENTS.has(id):
			loot[id] = int(saved_loot[id])
	var stars: Array = []
	for s: Variant in d.get("stars", []):
		stars.append(int(s))
	var rares: Array = []
	for id: Variant in d.get("rares", []):
		if Catalog.INGREDIENTS.has(str(id)):
			rares.append(str(id))
	return {"seed": int(d["seed"]), "stage": int(d.get("stage", 0)), "stars": stars, "loot": loot,
		"rares": rares, "spoons": int(d.get("spoons", 0)), "in_level": bool(d.get("in_level", false))}


## Efface toute la progression.
func reset() -> void:
	pantry.clear()
	upgrades.clear()
	cooked.clear()
	spoons = 0
	stats = {"runs": 0, "wins": 0, "best_stars": 0}
	run = {}
	last_result = {}
	level_override = {}
	_level_cache.clear()
	clear_basket()
	if persist and FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)


static func _set_from(keys: Array) -> Dictionary:
	var out := {}
	for k: Variant in keys:
		out[str(k)] = true
	return out


# -------------------------------------------------------------------- Entrées
## Schéma de contrôle (voir aussi ControlsHelp, affiché dans le jeu).
## Touches PHYSIQUES : la position est la même en AZERTY et en QWERTY
## (KEY_W physique = Z en AZERTY, KEY_A physique = Q).
## Phase 1 : écran de reconfiguration des touches.
func _setup_inputs() -> void:
	_bind("move_left", [KEY_LEFT, KEY_A], [JOY_BUTTON_DPAD_LEFT], JOY_AXIS_LEFT_X, -1.0)
	_bind("move_right", [KEY_RIGHT, KEY_D], [JOY_BUTTON_DPAD_RIGHT], JOY_AXIS_LEFT_X, 1.0)
	_bind("move_up", [KEY_UP, KEY_W], [JOY_BUTTON_DPAD_UP], JOY_AXIS_LEFT_Y, -1.0)
	_bind("move_down", [KEY_DOWN, KEY_S], [JOY_BUTTON_DPAD_DOWN], JOY_AXIS_LEFT_Y, 1.0)
	_bind("jump", [KEY_SPACE, KEY_C, KEY_K], [JOY_BUTTON_A])
	_bind("dash", [KEY_X, KEY_SHIFT, KEY_J], [JOY_BUTTON_X, JOY_BUTTON_B, JOY_BUTTON_RIGHT_SHOULDER])
	_bind("pause", [KEY_ESCAPE, KEY_P], [JOY_BUTTON_START])
	_bind("kitchen", [KEY_TAB], [JOY_BUTTON_Y])


func _bind(action: String, keys: Array, buttons: Array, axis: int = -1, axis_value: float = 0.0) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.3)
	for key: int in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = key as Key
		InputMap.action_add_event(action, ev)
	for button: int in buttons:
		var ev := InputEventJoypadButton.new()
		ev.button_index = button as JoyButton
		InputMap.action_add_event(action, ev)
	if axis >= 0:
		var ev := InputEventJoypadMotion.new()
		ev.axis = axis as JoyAxis
		ev.axis_value = axis_value
		InputMap.action_add_event(action, ev)
