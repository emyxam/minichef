extends SceneTree
## Capture des écrans du jeu pour vérifier le rendu (fenêtre visible requise).
## Usage : godot --path . --script res://tools/screenshot.gd -- <dossier_de_sortie>

var _out := "user://screenshots"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _shot(name: String) -> void:
	await process_frame
	await process_frame
	var img := root.get_texture().get_image()
	img.save_png(_out.path_join(name + ".png"))
	print("capture : ", name)


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _swap(path: String) -> Node:
	for child in root.get_children():
		if child.name != "GameState":
			child.queue_free()
	await process_frame
	var node: Node = load(path).instantiate()
	root.add_child(node)
	return node


func _look(level: Node, pos: Vector2, heat_ratio: float, name: String) -> void:
	var gs: Node = root.get_node("GameState")
	var player: Node2D = level.get("player")
	player.set("has_moved", true)
	level.set("_elapsed", gs.cook_time() * heat_ratio)
	player.global_position = pos
	player.get("camera").reset_smoothing()
	await _wait(30)
	await _shot(name)


func _level(stage: int) -> Node:
	root.get_node("GameState").run["stage"] = stage
	return await _swap("res://scenes/level/level.tscn")


## Une capture par salle du chemin (au plus `count`), la cuisson avançant.
func _tour(stage: int, count: int) -> void:
	var gs: Node = root.get_node("GameState")
	var level: Node = await _level(stage)
	await _wait(30)
	await _shot("s%d_0_start" % (stage + 1))
	var data: Dictionary = gs.current_level_data()
	var cells: Array = data["room_cells"]
	for k in mini(count, cells.size() - 1):
		var cell: Vector2i = cells[k + 1]
		var pos := Vector2(cell.x * Rooms.W * 16 + 160, cell.y * Rooms.H * 16 + 11 * 16)
		await _look(level, pos, 0.1 + 0.15 * k, "s%d_%d_%s" % [stage + 1, k + 1, data["rooms"][k + 1]])
	if stage == 1:
		var pause: Node = level.get_node("PauseMenu")
		pause.call("toggle")
		await _wait(5)
		await _shot("s2_pause")
		pause.call("toggle")


func _run() -> void:
	var gs: Node = root.get_node("GameState")
	# Jamais la vraie sauvegarde : progression de démonstration en mémoire.
	gs.persist = false
	gs.reset()

	await _swap("res://scenes/ui/title.tscn")
	await _wait(10)
	await _shot("01_title")

	gs.new_run(2026)
	await _swap("res://scenes/ui/world_map.tscn")
	await _wait(20)
	await _shot("02_map_new_run")

	for stage in gs.RUN_STAGES:
		await _tour(stage, 4)

	# Carte en milieu de partie, avec du butin et l'annonce de l'étape suivante.
	gs.run = {"seed": 2026, "stage": 2, "stars": [3, 2], "loot": {"egg": 2, "tomato": 3}, "rares": ["truffle"],
		"spoons": 1, "in_level": false}
	gs.last_result = {"kind": "stage", "stars": 2}
	await _swap("res://scenes/ui/world_map.tscn")
	await _wait(90)
	await _shot("03_map_stage3")
	gs.last_result = {"kind": "lost", "reason": "burnt", "stage": 2}
	await _swap("res://scenes/ui/world_map.tscn")
	await _wait(10)
	await _shot("04_map_lost")
	gs.last_result = {"kind": "won", "stars": 10, "loot": {"egg": 3, "cheese": 2, "flour": 4}, "rares": ["saffron", "vanilla", "truffle", "truffle"], "spoons": 5}
	await _swap("res://scenes/ui/world_map.tscn")
	await _wait(10)
	await _shot("05_map_won")

	gs.pantry = {"egg": 3, "cheese": 2, "tomato": 4, "flour": 2, "saffron": 1}
	await _swap("res://scenes/ui/kitchen.tscn")
	await _wait(10)
	await _shot("06_kitchen")
	quit(0)
