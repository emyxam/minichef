extends Node
## Captures d'écran du jeu pour relire le rendu (fenêtre visible requise).
## Usage : godot --path . res://tools/screenshot.tscn -- <dossier_de_sortie>

var _out := "user://screenshots"


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _shot(name: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	img.save_png(_out.path_join(name + ".png"))
	print("capture : ", name)


func _wait(frames: int) -> void:
	for i in frames:
		await get_tree().process_frame


func _clear() -> void:
	for child in get_tree().root.get_children():
		if child != self and child.name != "Game" and child.name != "Sound":
			child.queue_free()
	await _wait(2)


func _scene(path: String) -> Node:
	await _clear()
	var node: Node = load(path).instantiate()
	get_tree().root.add_child(node)
	return node


func _room_of(world: World, kind: int) -> Room:
	for r: Room in world.rooms.values():
		if r.kind == kind:
			return r
	return null


func _goto(world: World, r: Room, offset := Vector2(0, 50)) -> void:
	world.player.global_position = r.interior_center() + offset
	world.camera.position = world.player.global_position
	await _wait(3)


func _run() -> void:
	var game: Node = get_tree().root.get_node("Game")
	game.persist = false
	await _scene("res://game/ui/title.tscn")
	await _wait(20)
	await _shot("01_title")
	# La brigade (hub)
	for id in ["cork", "eggs", "wok", "knives"]:
		game.discover(id)
	var hub: World = await _scene("res://game/world/hub.tscn")
	await _wait(40)
	await _shot("02_hub")
	var c := hub.room.interior_center()
	hub.player.global_position = c + Vector2(-60, 40)
	hub.player.bot_aim = Vector2.LEFT
	game.weapons = ["knives"] as Array[String]
	game.changed.emit()
	await _wait(3)
	Input.action_press("fire")
	await _wait(40)
	await _shot("03_hub_dummy")
	Input.action_release("fire")
	hub.player.bot_aim = Vector2.ZERO
	hub.player.global_position = c + Vector2(136, 60)
	await _wait(20)
	await _shot("04_hub_lift")
	hub.add_child(RackMenu.new())
	await _wait(10)
	await _shot("05_rack")
	get_tree().paused = false
	# Galerie d'armes, sur un mannequin
	game.new_run(2024)
	var gw: World = await _scene("res://game/world/world.tscn")
	await _wait(20)
	var sr := gw.room
	var dummy := Dummy.new()
	dummy.room = sr
	dummy.position = sr.interior_center() + Vector2(60, 0) - sr.global_position
	sr.enemies.append(dummy)
	sr.add_child(dummy)
	for id in ["mixer", "eggs", "baguette", "knives", "salt", "sorbet", "wok"]:
		for b in gw.bullets.get_children():
			b.queue_free()
		game.weapons = ["pepper", id] as Array[String]
		game.weapon_slot = 1
		game.changed.emit()
		gw.player.global_position = sr.interior_center() + Vector2(-40, 18)
		gw.player.bot_aim = Vector2.RIGHT
		await _wait(3)
		gw.player.bot_aim = (dummy.center() - gw.player.muzzle()).normalized()
		Input.action_press("fire")
		await _wait(28 if id != "wok" else 20)
		await _shot("w_" + id)
		Input.action_release("fire")
		await _wait(40)
	gw.player.bot_aim = Vector2.ZERO
	# Salle du frigo, puis KO avec reprise possible
	var save_room := _room_of(gw, DungeonGen.Kind.SAVE)
	await _goto(gw, save_room, Vector2(0, 20))
	await _wait(20)
	await _shot("f1_8_fridge_room")
	for child in save_room.get_children():
		if child is Interactable and child.kind == Interactable.Kind.SAVE:
			child.activate(gw)
	await _wait(20)
	await _shot("f1_9_saved")
	game.hp = 1
	gw.player.hurt(1, Vector2.LEFT)
	await _wait(130)
	await _shot("f1_10_ko_menu")
	for f in Defs.FLOORS.size():
		game.new_run(2024)
		game.floor_index = f
		var world: World = await _scene("res://game/world/world.tscn")
		await _wait(30)
		await _shot("f%d_1_start" % (f + 1))
		# Une salle de combat, ennemis en place
		var fight: Room = null
		for r: Room in world.rooms.values():
			if r.kind == DungeonGen.Kind.COMBAT and r.layout.size() >= 4:
				fight = r
				break
		if fight == null:
			fight = _room_of(world, DungeonGen.Kind.COMBAT)
		await _goto(world, fight, Vector2(-40, 50))
		await _wait(80)
		Input.action_press("fire")
		await _wait(12)
		await _shot("f%d_2_combat" % (f + 1))
		Input.action_release("fire")
		for e: Node in fight.enemies.duplicate():
			if is_instance_valid(e):
				(e as Enemy).hurt(9999.0, Vector2.RIGHT)
		await _wait(60)
		for e: Node in fight.enemies.duplicate():
			if is_instance_valid(e):
				(e as Enemy).hurt(9999.0, Vector2.RIGHT)
		await _wait(40)
		if f == 0:
			await _goto(world, _room_of(world, DungeonGen.Kind.TREASURE), Vector2(0, 30))
			await _wait(20)
			await _shot("f1_3_treasure")
			await _goto(world, _room_of(world, DungeonGen.Kind.SHOP), Vector2(0, 40))
			await _wait(20)
			await _shot("f1_4_shop")
		var boss_room := _room_of(world, DungeonGen.Kind.BOSS)
		game.hp = 99
		await _goto(world, boss_room, Vector2(0, 70))
		await _wait(240)
		await _shot("f%d_5_boss" % (f + 1))
		game.hp = game.max_hp
		if f == 0:
			world.offer_bonuses("Cloche de service : choisis un bonus")
			await _wait(10)
			await _shot("f1_6_choice")
			for child in world.get_children():
				if child is ChoiceMenu:
					child.call("_close")
			await _wait(5)
			world.add_child(PauseMenu.new())
			await _wait(10)
			await _shot("f1_7_pause")
			get_tree().paused = false
	game.add_ingredient("tomato", 3)
	game.add_ingredient("truffle", 1)
	game.end_run(false, "ko")
	await _scene("res://game/ui/end_screen.tscn")
	await _wait(10)
	await _shot("08_end")
	await _scene("res://game/ui/kitchen.tscn")
	await _wait(10)
	await _shot("09_kitchen")
	get_tree().quit()
