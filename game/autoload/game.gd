extends Node
## État global du rogue-like (autoload « Game »).
##
## Boucle de jeu :
##   - une PARTIE traverse Defs.FLOORS étages générés (donjon de salles) ;
##     chaque étage finit par un boss, puis une trappe mène plus bas ;
##   - le chef trouve des ARMES, choisit des BONUS (1 parmi 3) et ramasse des
##     pièces (boutique) et des INGRÉDIENTS ;
##   - mort ou victoire, la partie s'arrête, mais les ingrédients sont GARDÉS :
##     ils servent en cuisine à préparer des RECETTES qui débloquent des
##     améliorations permanentes (progression entre les parties) ;
##   - le PLAT DU JOUR cuit pendant chaque étage : battre le boss avant qu'il
##     ne brûle rapporte une récompense ; s'il brûle, les ennemis s'énervent ;
##   - les FRIGOS sont des points de sauvegarde : chacun sert une fois et
##     enregistre la partie. KO ou partie quittée, on reprend au dernier frigo
##     (la sauvegarde est alors consommée).
## La progression est sauvegardée dans user://brigade.json, la partie en cours
## (au dernier frigo) dans user://run.json.

signal changed            ## pièces, cœurs, armes ou bonus modifiés
signal pantry_changed

const SAVE_PATH := "user://brigade.json"
const RUN_PATH := "user://run.json"
const SAVE_VERSION := 1

## Statistiques de base d'une partie, modifiées par les bonus.
const STAT_DEFAULTS := {
	"dmg": 1.0, "rate": 1.0, "move": 1.0, "size": 1.0, "shots": 0, "pierce": 0, "bounce": 0,
	"burn": 0.0, "slow": 0.0, "magnet": 0.0, "dodge_cd": 1.0, "popcorn": 0, "homing": 0.0,
	"range": 1.0, "shot_speed": 1.0, "coins": 1.0, "cook": 1.0, "lastcall": 0.0, "salt": 0.0,
}
const BASE_HP := 6   ## en demi-cœurs

## Faux pendant les tests automatiques : rien n'est lu ni écrit sur le disque.
var persist := true

# Progression permanente
var pantry: Dictionary = {}      ## ingredient_id -> quantité
var unlocked: Dictionary = {}    ## unlock_id -> true
var cooked: Dictionary = {}      ## recipe_id -> true
var stats := {"runs": 0, "wins": 0, "best_floor": 0, "kills": 0, "bosses": 0}
var discovered: Dictionary = {Defs.STARTER_WEAPON: true}   ## armes déjà tenues (râtelier de la brigade)
var starter := Defs.STARTER_WEAPON                          ## arme de départ choisie au râtelier

# Partie en cours
var run_active := false
var seed_value := 0
var floor_index := 0
var hp := BASE_HP
var max_hp := BASE_HP
var coins := 0
var weapons: Array[String] = [Defs.STARTER_WEAPON]
var weapon_slot := 0
var bonuses: Array[String] = []
var run_stats: Dictionary = {}
var loot: Dictionary = {}        ## ingrédients ramassés pendant la partie
var kills := 0
var hits_taken := 0           ## demi-cœurs perdus pendant la partie
var run_time := 0.0
var dishes_served := 0
var enraged := false             ## le plat de l'étage a brûlé
var last_end: Dictionary = {}    ## résumé de la dernière partie (écran de fin)
## État d'étage à restaurer au prochain chargement du monde (reprise au frigo).
var restore_floor: Dictionary = {}

var rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_inputs()
	load_game()


# --------------------------------------------------------------------- partie
func new_run(seed_in := -1) -> void:
	if seed_in < 0:
		var r := RandomNumberGenerator.new()
		r.randomize()
		seed_in = r.randi_range(1, 999_999)
	seed_value = seed_in
	rng.seed = hash([seed_value, "brigade"])
	run_active = true
	floor_index = 0
	max_hp = BASE_HP + (2 if unlocked.has("heart") else 0)
	hp = max_hp
	coins = 20 if unlocked.has("coins") else 0
	weapons = [starter if discovered.has(starter) else Defs.STARTER_WEAPON]
	weapon_slot = 0
	bonuses = []
	run_stats = STAT_DEFAULTS.duplicate()
	if unlocked.has("dodge"):
		run_stats["dodge_cd"] = 0.75
	loot = {}
	kills = 0
	hits_taken = 0
	run_time = 0.0
	dishes_served = 0
	enraged = false
	stats["runs"] += 1
	restore_floor = {}
	clear_run_save()
	save_game()
	changed.emit()


## Dans la brigade (hub) : le chef tient seulement son arme de départ,
## sans bonus ; aucune partie n'est en cours.
func hub_loadout() -> void:
	run_active = false
	floor_index = 0
	max_hp = BASE_HP
	hp = max_hp
	weapons = [starter if discovered.has(starter) else Defs.STARTER_WEAPON]
	weapon_slot = 0
	bonuses = []
	run_stats = STAT_DEFAULTS.duplicate()
	enraged = false
	changed.emit()


func floor_data() -> Dictionary:
	return Defs.FLOORS[floor_index]


func next_floor() -> bool:
	floor_index += 1
	enraged = false
	stats["best_floor"] = maxi(stats["best_floor"], floor_index + 1)
	return floor_index < Defs.FLOORS.size()


func stat(name: String) -> float:
	return float(run_stats.get(name, STAT_DEFAULTS[name]))


func weapon() -> String:
	return weapons[clampi(weapon_slot, 0, weapons.size() - 1)]


func swap_weapon(dir := 1) -> void:
	if weapons.size() > 1:
		weapon_slot = posmod(weapon_slot + dir, weapons.size())
		changed.emit()


func select_weapon(slot: int) -> bool:
	if slot < 0 or slot >= weapons.size() or slot == weapon_slot:
		return false
	weapon_slot = slot
	changed.emit()
	return true


## Prend une arme ; renvoie celle qui est lâchée ("" si aucune). Tant qu'il
## reste un emplacement libre, on garde tout ; sinon l'arme en main est posée
## (jamais l'arme de départ, emplacement 0).
func take_weapon(id: String) -> String:
	var dropped := ""
	if weapons.size() < Defs.WEAPON_SLOTS:
		weapons.append(id)
		weapon_slot = weapons.size() - 1
	else:
		var slot := weapon_slot if weapon_slot > 0 else weapons.size() - 1
		dropped = weapons[slot]
		weapons[slot] = id
		weapon_slot = slot
	discover(id)
	changed.emit()
	return dropped


## Arme vue pour la première fois : elle rejoint le râtelier de la brigade.
func discover(id: String) -> void:
	if not discovered.has(id):
		discovered[id] = true
		save_game()


func weapon_pool() -> Array[String]:
	var pool: Array[String] = Defs.BASE_WEAPON_POOL.duplicate()
	if unlocked.has("olives"):
		pool.append("olives")
	if unlocked.has("torch"):
		pool.append("torch")
	return pool


func apply_bonus(id: String) -> void:
	var b: Dictionary = Defs.BONUSES[id]
	bonuses.append(id)
	for key: String in b.get("mul", {}):
		run_stats[key] = stat(key) * float(b["mul"][key])
	for key: String in b.get("add", {}):
		run_stats[key] = stat(key) + float(b["add"][key])
	match b.get("special", ""):
		"max_hp":
			max_hp += 2
			hp = mini(hp + 2, max_hp)
		"heal":
			hp = max_hp
	changed.emit()


## Trois bonus différents tirés au hasard (les non cumulables déjà pris exclus).
func roll_bonuses(count := 3) -> Array[String]:
	var pool: Array[String] = []
	for id: String in Defs.BONUSES:
		if Defs.BONUSES[id].get("stack", true) == false and bonuses.has(id):
			continue
		if id == "broth" and hp >= max_hp:
			continue
		pool.append(id)
	var out: Array[String] = []
	while out.size() < count and not pool.is_empty():
		var i := rng.randi_range(0, pool.size() - 1)
		out.append(pool[i])
		pool.remove_at(i)
	return out


func heal(amount: int) -> void:
	hp = mini(hp + amount, max_hp)
	changed.emit()


## Renvoie vrai si le chef tombe KO.
func damage(amount: int) -> bool:
	hp = maxi(hp - amount, 0)
	hits_taken += amount
	changed.emit()
	return hp <= 0


func add_coins(amount: int) -> void:
	coins += amount
	changed.emit()


func spend(amount: int) -> bool:
	if coins < amount:
		return false
	coins -= amount
	changed.emit()
	return true


## Les ingrédients rejoignent tout de suite le garde-manger : ils sont gardés
## même si la partie est perdue.
func add_ingredient(id: String, amount := 1) -> void:
	loot[id] = loot.get(id, 0) + amount
	pantry[id] = pantry.get(id, 0) + amount
	pantry_changed.emit()
	changed.emit()


func damage_mult() -> float:
	var m := stat("dmg")
	if hp <= 2:
		m *= 1.0 + stat("lastcall")
	return m


func end_run(won: bool, reason := "") -> void:
	if not run_active:
		return
	run_active = false
	if won:
		stats["wins"] += 1
	stats["kills"] += kills
	stats["best_floor"] = maxi(stats["best_floor"], floor_index + 1)
	clear_run_save()
	restore_floor = {}
	last_end = {"won": won, "reason": reason, "floor": floor_index, "kills": kills, "time": run_time,
		"loot": loot.duplicate(), "coins": coins, "hits": hits_taken, "bonuses": bonuses.duplicate(), "dishes": dishes_served,
		"seed": seed_value}
	save_game()


# ------------------------------------------------------------------ cuisine
func can_cook(recipe_id: String) -> bool:
	if cooked.has(recipe_id):
		return false
	var needs: Dictionary = Defs.RECIPES[recipe_id]["needs"]
	for id: String in needs:
		if pantry.get(id, 0) < needs[id]:
			return false
	return true


func cook(recipe_id: String) -> bool:
	if not can_cook(recipe_id):
		return false
	var r: Dictionary = Defs.RECIPES[recipe_id]
	for id: String in r["needs"]:
		pantry[id] -= r["needs"][id]
	cooked[recipe_id] = true
	unlocked[r["unlock"]] = true
	save_game()
	pantry_changed.emit()
	return true


# ---------------------------------------------------------------- sauvegarde
func save_game() -> void:
	if not persist:
		return
	var data := {"version": SAVE_VERSION, "pantry": pantry, "unlocked": unlocked, "cooked": cooked, "stats": stats,
		"discovered": discovered, "starter": starter}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(data, "\t"))


func load_game() -> void:
	if not persist or not FileAccess.file_exists(SAVE_PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var data: Dictionary = parsed
	for id: String in data.get("pantry", {}):
		pantry[id] = int(data["pantry"][id])
	unlocked = data.get("unlocked", {})
	cooked = data.get("cooked", {})
	for key: String in data.get("stats", {}):
		stats[key] = int(data["stats"][key])
	for id: String in data.get("discovered", {}):
		if Defs.WEAPONS.has(id):
			discovered[id] = true
	starter = str(data.get("starter", starter))
	if not Defs.WEAPONS.has(starter):
		starter = Defs.STARTER_WEAPON


# ------------------------------------------------------------ frigo (partie)
## Champs de la partie en cours copiés tels quels dans la sauvegarde.
const RUN_FIELDS := ["seed_value", "floor_index", "hp", "max_hp", "coins", "weapon_slot", "run_stats", "loot",
	"kills", "hits_taken", "run_time", "dishes_served", "enraged"]


## Enregistre la partie au frigo. `floor_state` : état de l'étage (voir World.floor_snapshot).
func save_run(floor_state: Dictionary) -> void:
	var data := {"version": SAVE_VERSION, "weapons": weapons.duplicate(), "bonuses": bonuses.duplicate(),
		"rng_state": str(rng.state), "floor": floor_state}
	for key: String in RUN_FIELDS:
		data[key] = get(key)
	_run_save = data
	if persist:
		var file := FileAccess.open(RUN_PATH, FileAccess.WRITE)
		if file:
			file.store_string(JSON.stringify(data))


var _run_save: Dictionary = {}   ## copie en mémoire (les tests n'écrivent rien)


func has_run_save() -> bool:
	return not _read_run_save().is_empty()


func run_save_info() -> Dictionary:
	return _read_run_save()


func _read_run_save() -> Dictionary:
	if not _run_save.is_empty() or not persist:
		return _run_save
	if not FileAccess.file_exists(RUN_PATH):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(RUN_PATH))
	if typeof(parsed) != TYPE_DICTIONARY or int(parsed.get("version", 0)) != SAVE_VERSION:
		return {}
	_run_save = parsed
	return _run_save


## Recharge la partie du dernier frigo et consomme la sauvegarde.
## Le monde lit ensuite `restore_floor` pour remettre l'étage en état.
func load_run() -> bool:
	var data := _read_run_save()
	if data.is_empty():
		return false
	for key: String in RUN_FIELDS:
		if not data.has(key):
			continue
		var v: Variant = data[key]
		match typeof(get(key)):
			TYPE_INT: set(key, int(v))
			TYPE_FLOAT: set(key, float(v))
			TYPE_BOOL: set(key, bool(v))
			_: set(key, v)
	weapons.assign((data.get("weapons", [Defs.STARTER_WEAPON]) as Array).map(func(w: Variant) -> String: return str(w)))
	bonuses.assign((data.get("bonuses", []) as Array).map(func(b: Variant) -> String: return str(b)))
	weapon_slot = clampi(weapon_slot, 0, weapons.size() - 1)
	for id: String in loot.keys():
		loot[id] = int(loot[id])
	rng.seed = hash([seed_value, "brigade"])
	rng.state = int(str(data.get("rng_state", "0")))
	restore_floor = data.get("floor", {})
	run_active = true
	clear_run_save()
	changed.emit()
	return true


func clear_run_save() -> void:
	_run_save = {}
	if persist and FileAccess.file_exists(RUN_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(RUN_PATH))


func reset() -> void:
	pantry = {}
	unlocked = {}
	cooked = {}
	stats = {"runs": 0, "wins": 0, "best_floor": 0, "kills": 0, "bosses": 0}
	discovered = {Defs.STARTER_WEAPON: true}
	starter = Defs.STARTER_WEAPON
	run_active = false
	clear_run_save()
	save_game()
	pantry_changed.emit()


# --------------------------------------------------------------------- touches
## Clavier (ZQSD/WASD physiques) + souris, ou manette (deux sticks).
func _setup_inputs() -> void:
	_bind("move_left", [KEY_A, KEY_LEFT], [JOY_BUTTON_DPAD_LEFT], JOY_AXIS_LEFT_X, -1.0)
	_bind("move_right", [KEY_D, KEY_RIGHT], [JOY_BUTTON_DPAD_RIGHT], JOY_AXIS_LEFT_X, 1.0)
	_bind("move_up", [KEY_W, KEY_UP], [JOY_BUTTON_DPAD_UP], JOY_AXIS_LEFT_Y, -1.0)
	_bind("move_down", [KEY_S, KEY_DOWN], [JOY_BUTTON_DPAD_DOWN], JOY_AXIS_LEFT_Y, 1.0)
	_bind("aim_left", [], [], JOY_AXIS_RIGHT_X, -1.0)
	_bind("aim_right", [], [], JOY_AXIS_RIGHT_X, 1.0)
	_bind("aim_up", [], [], JOY_AXIS_RIGHT_Y, -1.0)
	_bind("aim_down", [], [], JOY_AXIS_RIGHT_Y, 1.0)
	_bind("fire", [KEY_J], [], JOY_AXIS_TRIGGER_RIGHT, 1.0, [MOUSE_BUTTON_LEFT])
	_bind("dodge", [KEY_SPACE, KEY_SHIFT, KEY_K], [JOY_BUTTON_A, JOY_BUTTON_LEFT_SHOULDER], -1, 0.0, [MOUSE_BUTTON_RIGHT])
	_bind("interact", [KEY_E, KEY_ENTER], [JOY_BUTTON_X])
	_bind("swap", [KEY_TAB, KEY_R], [JOY_BUTTON_Y], -1, 0.0, [MOUSE_BUTTON_WHEEL_DOWN])
	_bind("swap_back", [], [], -1, 0.0, [MOUSE_BUTTON_WHEEL_UP])
	_bind("weapon_1", [KEY_1], [])
	_bind("weapon_2", [KEY_2], [])
	_bind("weapon_3", [KEY_3], [])
	_bind("pause", [KEY_ESCAPE, KEY_P], [JOY_BUTTON_START])


func _bind(action: String, keys: Array, buttons: Array, axis := -1, axis_value := 0.0, mouse: Array = []) -> void:
	if InputMap.has_action(action):
		InputMap.action_erase_events(action)
	else:
		InputMap.add_action(action, 0.3)
	for key: int in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = key as Key
		InputMap.action_add_event(action, ev)
	for button: int in buttons:
		var ev := InputEventJoypadButton.new()
		ev.button_index = button as JoyButton
		InputMap.action_add_event(action, ev)
	for button: int in mouse:
		var ev := InputEventMouseButton.new()
		ev.button_index = button as MouseButton
		InputMap.action_add_event(action, ev)
	if axis >= 0:
		var ev := InputEventJoypadMotion.new()
		ev.axis = axis as JoyAxis
		ev.axis_value = axis_value
		InputMap.action_add_event(action, ev)
