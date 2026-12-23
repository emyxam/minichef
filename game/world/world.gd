class_name World
extends Node2D
## Scène de jeu : construit l'étage courant (Game.floor_index) à partir de la
## graine de la partie, gère la caméra, le plat du jour, les récompenses, les
## interactions, les frigos (points de sauvegarde) et les transitions.
##
## Avec `hub = true` (scène game/world/hub.tscn), la même scène devient LA
## BRIGADE : la cuisine de départ, une seule salle où l'on choisit son arme,
## cuisine ses recettes, s'entraîne sur un mannequin et descend au donjon par
## le monte-charge (partie générée au hasard).

static var current: World

const VIEW := Vector2(480, 270)
const DROP_INGREDIENT := 0.05
const WORLD_SCENE := "res://game/world/world.tscn"
const HUB_SCENE := "res://game/world/hub.tscn"

@export var hub := false

var plan: Dictionary
var rooms := {}               ## Vector2i -> Room
var room: Room                ## salle où se trouve le chef
var player: Player
var actors: Node2D
var bullets: Node2D
var _fx_layer: Node2D
var camera: Camera2D
var hud: Hud
var boss: Boss

var cook_time := 240.0
var cook_elapsed := 0.0
var dish_done := false        ## servi ou brûlé
## État de l'étage qu'on enregistre au frigo : objets utilisés, frigos ouverts.
## Clés : Interactable.key ; valeur "" = utilisé, sinon l'objet posé à sa place.
var floor_state := {"used": {}}
var _shake := 0.0
var _focus: Interactable
var _ending := false
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	current = self
	Spr.preload_all()
	if hub:
		Game.hub_loadout()
	elif not Game.run_active:
		Game.new_run()
	var restore := Game.restore_floor
	Game.restore_floor = {}
	if not restore.is_empty():
		floor_state["used"] = (restore.get("used", {}) as Dictionary).duplicate()
	var fdata := Game.floor_data()
	RenderingServer.set_default_clear_color(Color(0.1, 0.06, 0.07) if hub else fdata["bg"])
	_rng.seed = hash([Game.seed_value, Game.floor_index, "world"])
	cook_time = float(fdata["cook"]) / Game.stat("cook")
	actors = Node2D.new()
	actors.y_sort_enabled = true
	add_child(actors)
	bullets = Node2D.new()
	bullets.z_index = 4
	add_child(bullets)
	_fx_layer = Node2D.new()
	_fx_layer.z_index = 5
	add_child(_fx_layer)
	if hub:
		_build_hub()
	else:
		_build_floor()
	var start_room: Room = rooms[plan["start"]]
	var start_pos := start_room.interior_center() + Vector2(0, 40 if hub else 8)
	if not restore.is_empty():
		start_room = _apply_restore(restore)
		start_pos = start_room.interior_center() + Vector2(0, 18)
	player = Player.new()
	player.position = start_pos
	player.died.connect(_on_player_died)
	actors.add_child(player)
	camera = Camera2D.new()
	camera.process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
	camera.position = player.position
	add_child(camera)
	camera.make_current()
	hud = Hud.new()
	add_child(hud)
	hud.setup(self)
	_enter_room(start_room)
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	if hub:
		Sound.music("hub")
		toast("Bienvenue à la brigade : le monte-charge lance une partie au hasard")
		return
	Sound.music(fdata["theme"])
	if not restore.is_empty():
		banner("Retour au frigo", "La partie reprend là où tu l'avais sauvegardée.")
		Sound.play("save")
	else:
		banner(fdata["name"], "Étage %d / %d · Plat du jour : %s" % [Game.floor_index + 1, Defs.FLOORS.size(), fdata["dish"]])
		if Game.floor_index == 0 and Game.bonuses.is_empty() and Game.unlocked.has("start_bonus"):
			offer_bonuses.call_deferred("Recette du fondant : un bonus pour commencer")


func _exit_tree() -> void:
	if current == self:
		current = null
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _build_floor() -> void:
	plan = DungeonGen.generate(Game.seed_value, Game.floor_index)
	for c: Vector2i in plan["rooms"]:
		var r := Room.new()
		r.setup(c, plan["rooms"][c], Game.floor_index, Game.seed_value)
		rooms[c] = r
		actors.add_child(r)
	for c: Vector2i in rooms:
		var r: Room = rooms[c]
		for name: String in r.doors:
			r.neighbours[name] = rooms[c + DungeonGen.DIRS[name]]
	for r: Room in rooms.values():
		r.mark_boss_doors()


func _build_hub() -> void:
	var data := {"kind": DungeonGen.Kind.HUB, "doors": [] as Array[String], "dist": 0, "theme": "brigade",
		"layout": Room.HUB_LAYOUT}
	plan = {"rooms": {Vector2i.ZERO: data}, "start": Vector2i.ZERO, "boss": Vector2i.ZERO, "size": Vector2i.ONE}
	var r := Room.new()
	r.setup(Vector2i.ZERO, data, 0, 0)
	rooms[Vector2i.ZERO] = r
	actors.add_child(r)


func enemies() -> Array[Node]:
	return room.enemies if room else ([] as Array[Node])


# ------------------------------------------------------------------ boucle
func _physics_process(delta: float) -> void:
	if player == null:
		return
	if not hub:
		Game.run_time += delta
	# Salle courante
	var c := Vector2i(floori(player.global_position.x / (Room.W * Room.T)), floori(player.global_position.y / (Room.H * Room.T)))
	if rooms.has(c) and rooms[c] != room:
		_enter_room(rooms[c])
	if room and player.alive:
		room.check_trigger(player)
	# Plat du jour
	if not hub and not dish_done and player.alive:
		cook_elapsed += delta
		if cook_elapsed >= cook_time:
			_dish_burnt()
	_update_focus()
	if Input.is_action_just_pressed("interact") and _focus and player.alive:
		_focus.activate(self)
		_focus = null
	_update_camera(delta)


## Caméra : suit le chef (un peu vers le viseur), sans sortir de la salle.
## Mise à jour au rythme de la physique : avec l'interpolation activée dans le
## projet, caméra et personnages glissent sans à-coups quel que soit l'écran.
func _update_camera(delta: float) -> void:
	var look := player.global_position + Vector2(0, -8)
	if player.alive:
		look += (get_global_mouse_position() - look).limit_length(60.0) * 0.18 if player._use_mouse else player.aim * 10.0
	var target := look
	if room:
		var r := room.cell_rect()
		var half := VIEW / 2.0
		target.x = r.get_center().x if r.size.x <= VIEW.x else clampf(target.x, r.position.x + half.x, r.end.x - half.x)
		target.y = r.get_center().y if r.size.y <= VIEW.y else clampf(target.y, r.position.y + half.y, r.end.y - half.y)
	camera.position = camera.position.lerp(target, 1.0 - exp(-9.0 * delta))
	_shake = move_toward(_shake, 0.0, 30.0 * delta)
	camera.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and not _ending and player.alive:
		get_viewport().set_input_as_handled()
		var menu := PauseMenu.new()
		add_child(menu)


func _enter_room(r: Room) -> void:
	room = r
	r.enter()
	hud.refresh_map()


func _update_focus() -> void:
	var best: Interactable = null
	var best_d := Interactable.RANGE
	if room and player.alive:
		for child in room.get_children():
			var it := child as Interactable
			if it == null or it.used:
				continue
			var d := it.global_position.distance_to(player.global_position)
			if d < best_d + it.extra_range:
				best_d = d - it.extra_range
				best = it
	if best != _focus:
		if _focus and is_instance_valid(_focus):
			_focus.show_prompt(false)
		_focus = best
		if _focus:
			_focus.show_prompt(true)
			sfx("ui_move")


func add_interactable(it: Interactable) -> void:
	room.add_child(it)
	it.global_position = it.position


# --------------------------------------------------------------- effets
func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


func sfx(name: String, volume_db := 0.0) -> void:
	Sound.play(name, volume_db)


## Particules dans le repère du monde.
func fx(pos: Vector2, kind: Fx.Kind, amount := 6) -> void:
	Fx.burst(_fx_layer, pos, kind, amount)


## Onde de choc (explosion d'œuf).
func ring(pos: Vector2, radius: float) -> void:
	var r := Shockwave.new()
	r.radius = radius
	r.position = pos
	_fx_layer.add_child(r)


## Petit chiffre qui monte puis s'efface (dégâts sur le mannequin).
func float_text(pos: Vector2, text: String, color := Color.WHITE) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 7)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Hud.INK)
	l.add_theme_constant_override("outline_size", 3)
	l.position = pos + Vector2(-8, -10)
	l.z_index = 20
	_fx_layer.add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", l.position.y - 12.0, 0.5).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.25).set_delay(0.3)
	tw.tween_callback(l.queue_free)


func clear_enemy_bullets(center: Vector2, radius: float) -> void:
	for b: Node in bullets.get_children():
		var bullet := b as Bullet
		if bullet and not bullet.from_player and bullet.global_position.distance_to(center) < radius:
			fx(bullet.global_position, Fx.Kind.SPARKLE, 2)
			bullet.queue_free()


func toast(text: String, icon: Texture2D = null) -> void:
	hud.toast(text, icon)


func banner(title: String, sub := "") -> void:
	hud.banner(title, sub)


# -------------------------------------------------------------- récompenses
func _coins(pos: Vector2, base: int) -> void:
	var n := maxi(1, roundi(base * Game.stat("coins")))
	for i in n:
		var p := Pickup.spawn(room, pos - room.global_position, Pickup.Kind.COIN)
		p.position = pos - room.global_position


func enemy_drop(pos: Vector2, coin_chance: float) -> void:
	if _rng.randf() < coin_chance:
		_coins(pos, 1)
	if _rng.randf() < DROP_INGREDIENT:
		_ingredient(pos)


func prop_drop(pos: Vector2, chance: float) -> void:
	if hub or _rng.randf() >= chance:
		return
	if _rng.randf() < 0.25:
		_ingredient(pos)
	else:
		_coins(pos, 1)


func _ingredient(pos: Vector2, rare := false) -> void:
	var list := Defs.RARE_INGREDIENTS if rare else Defs.COMMON_INGREDIENTS
	var id: String = list[_rng.randi_range(0, list.size() - 1)]
	var p := Pickup.spawn(room, pos - room.global_position, Pickup.Kind.INGREDIENT, {"ingredient": id})
	p.position = pos - room.global_position


func room_cleared(r: Room) -> void:
	var c := r.interior_center()
	var roll := _rng.randf()
	if roll < 0.08:
		r.add_child(Interactable.create(Interactable.Kind.CHEST, c - r.global_position))
	elif roll < 0.45:
		_coins(c, _rng.randi_range(2, 4))
	elif roll < 0.55:
		var p := Pickup.spawn(r, c - r.global_position, Pickup.Kind.HALF_HEART)
		p.position = c - r.global_position
	if _rng.randf() < Game.stat("salt"):
		var p := Pickup.spawn(r, c - r.global_position, Pickup.Kind.HALF_HEART)
		p.position = c - r.global_position
	hud.refresh_map()


func open_chest(pos: Vector2) -> void:
	sfx("chest")
	var pool := Game.weapon_pool().filter(func(w: String) -> bool: return not Game.weapons.has(w))
	if not pool.is_empty() and _rng.randf() < 0.45:
		add_interactable(Interactable.create(Interactable.Kind.WEAPON, pos + Vector2(0, 20), pool[_rng.randi_range(0, pool.size() - 1)]))
	else:
		_coins(pos + Vector2(0, 10), _rng.randi_range(5, 9))
		if _rng.randf() < 0.5:
			_ingredient(pos + Vector2(0, 10))
	fx(pos + Vector2(0, -10), Fx.Kind.SPARKLE, 10)


func offer_bonuses(title: String) -> void:
	var menu := ChoiceMenu.new()
	add_child(menu)
	menu.open(title, Game.roll_bonuses(3))


# ------------------------------------------------------------ frigo
## Un objet de salle a changé (utilisé, ou arme échangée) : on le note pour la
## prochaine sauvegarde.
func note_interactable(it: Interactable) -> void:
	if it.key == "":
		return
	floor_state["used"][it.key] = "" if it.used else it.item


## État de l'étage enregistré au frigo.
func floor_snapshot(save_room: Room) -> Dictionary:
	var cleared: Array = []
	var visited: Array = []
	for c: Vector2i in rooms:
		var r: Room = rooms[c]
		if r.is_cleared:
			cleared.append([c.x, c.y])
		if r.visited:
			visited.append([c.x, c.y])
	return {"save_room": [save_room.cell.x, save_room.cell.y], "cleared": cleared, "visited": visited,
		"used": floor_state["used"].duplicate(), "cook_elapsed": cook_elapsed, "dish_done": dish_done}


## Frigo activé : la partie est enregistrée (le frigo est noté comme utilisé
## avant la copie, pour qu'il ne resserve pas après une reprise).
func save_at(fridge: Interactable) -> void:
	note_interactable(fridge)
	var r: Room = fridge.get_parent()
	Game.save_run(floor_snapshot(r))
	sfx("save")
	fx(fridge.global_position + Vector2(0, -20), Fx.Kind.SPARKLE, 14)
	banner("Partie sauvegardée", "En cas de KO, ou si tu quittes, tu reprendras ici. Chaque frigo ne sert qu'une fois.")


## Remet l'étage dans l'état du frigo ; renvoie la salle du frigo.
func _apply_restore(state: Dictionary) -> Room:
	for pair: Variant in state.get("visited", []):
		var c := Vector2i(int(pair[0]), int(pair[1]))
		if rooms.has(c):
			(rooms[c] as Room).visited = true
			(rooms[c] as Room).visible = true
	for pair: Variant in state.get("cleared", []):
		var c := Vector2i(int(pair[0]), int(pair[1]))
		if rooms.has(c):
			(rooms[c] as Room).restore_cleared()
	cook_elapsed = float(state.get("cook_elapsed", 0.0))
	dish_done = bool(state.get("dish_done", false))
	var sr: Array = state.get("save_room", [plan["start"].x, plan["start"].y])
	var c := Vector2i(int(sr[0]), int(sr[1]))
	return rooms.get(c, rooms[plan["start"]])


# --------------------------------------------------------------------- boss
func boss_started(b: Boss) -> void:
	boss = b
	hud.show_boss(b)
	banner(b.bdata["name"], b.bdata["title"])
	sfx("boss_roar")
	Sound.music("boss")


func boss_defeated(r: Room) -> void:
	boss = null
	hud.hide_boss()
	Sound.music(Game.floor_data()["theme"])
	_ingredient(r.interior_center() + Vector2(0, 30), true)
	if not dish_done:
		dish_done = true
		Game.dishes_served += 1
		Game.heal(Game.max_hp)
		_coins(r.interior_center() + Vector2(0, 30), 10)
		_ingredient(r.interior_center() + Vector2(0, 30))
		sfx("victory")
		banner("Plat servi !", "%s, juste à temps : cœurs soignés, pourboire et ingrédient en prime." % Game.floor_data()["dish"])
	else:
		banner("Boss vaincu !", "Choisis un bonus, puis descends par la trappe.")


func _dish_burnt() -> void:
	dish_done = true
	Game.enraged = true
	banner("Le plat a brûlé !", "La fumée énerve la brigade adverse : ennemis plus rapides jusqu'au prochain étage.")
	sfx("explode", -6.0)
	shake(4.0)


# ------------------------------------------------------------ transitions
func descend() -> void:
	if _ending:
		return
	_ending = true
	sfx("descend")
	await hud.fade(true)
	if Game.next_floor():
		get_tree().reload_current_scene()
	else:
		Game.end_run(true)
		get_tree().change_scene_to_file("res://game/ui/end_screen.tscn")


## Monte-charge de la brigade : nouvelle partie, donjon tiré au hasard.
func start_run() -> void:
	if _ending:
		return
	_ending = true
	Game.new_run()
	sfx("descend")
	await hud.fade(true)
	get_tree().change_scene_to_file(WORLD_SCENE)


## Frigo de la brigade : reprend la partie sauvegardée.
func continue_run() -> void:
	if _ending or not Game.load_run():
		return
	_ending = true
	sfx("save")
	await hud.fade(true)
	get_tree().change_scene_to_file(WORLD_SCENE)


func _on_player_died() -> void:
	if _ending:
		return
	_ending = true
	Sound.music("")
	sfx("ko")
	banner("Le chef est KO…", "Les ingrédients ramassés restent au garde-manger.")
	await get_tree().create_timer(1.6).timeout
	if Game.has_run_save():
		var menu := KoMenu.new()
		add_child(menu)
		return
	Game.end_run(false, "ko")
	await hud.fade(true)
	get_tree().change_scene_to_file("res://game/ui/end_screen.tscn")


## Après un KO : reprise au dernier frigo (la sauvegarde est consommée).
func resume_from_fridge() -> void:
	if not Game.load_run():
		return
	await hud.fade(true)
	get_tree().reload_current_scene()


func give_up_after_ko() -> void:
	Game.end_run(false, "ko")
	await hud.fade(true)
	get_tree().change_scene_to_file("res://game/ui/end_screen.tscn")


func abandon() -> void:
	if _ending:
		return
	_ending = true
	get_tree().paused = false
	Game.end_run(false, "abandon")
	get_tree().change_scene_to_file("res://game/ui/end_screen.tscn")


## Quitte vers la brigade. Avec un frigo utilisé, la partie reste sauvegardée
## (on la reprend depuis le frigo de la brigade) ; sinon elle est abandonnée.
func quit_to_hub() -> void:
	if _ending:
		return
	_ending = true
	get_tree().paused = false
	if hub:
		get_tree().change_scene_to_file("res://game/ui/title.tscn")
		return
	if Game.has_run_save():
		Game.run_active = false
		Game.save_game()
		get_tree().change_scene_to_file(HUB_SCENE)
	else:
		Game.end_run(false, "abandon")
		get_tree().change_scene_to_file("res://game/ui/end_screen.tscn")


# =================================================================== dessin
class Shockwave extends Node2D:
	var radius := 30.0
	var _t := 0.0

	func _process(delta: float) -> void:
		_t += delta
		if _t > 0.3:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		var k := clampf(_t / 0.3, 0.0, 1.0)
		draw_circle(Vector2.ZERO, radius * k, Color(1, 0.75, 0.35, 0.25 * (1.0 - k)))
		draw_arc(Vector2.ZERO, radius * k, 0.0, TAU, 32, Color(1, 0.95, 0.7, 0.9 * (1.0 - k)), 2.0)
