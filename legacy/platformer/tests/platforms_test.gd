extends SceneTree
## Test physique des plateformes spéciales, dans un petit niveau de test :
## gelée (propulsion), spatule mobile (transport), biscuit (cède), passage secret.
## Usage : godot --headless --path . --script res://tests/platforms_test.gd

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(cond: bool, what: String) -> void:
	print(("  OK   " if cond else "  ÉCHEC ") + what)
	if not cond:
		_failures += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


## Niveau de test : chaque élément à un endroit connu.
##   gelée en (4, 12), passage secret en (10..12, 10..11), spatule « H » en ligne 8,
##   biscuits en (28..30, 10), spatule « V » en colonne 34 (lignes 3 à 11).
func _test_map() -> Array:
	var grid: Array = []
	for y in 14:
		var line := "#".repeat(40) if y == 0 or y == 13 else "#" + " ".repeat(38) + "#"
		grid.append(line)
	var put := func(x: int, y: int, text: String) -> void:
		var line: String = grid[y]
		grid[y] = line.substr(0, x) + text + line.substr(x + text.length())
	put.call(2, 12, "P")
	put.call(4, 12, "j")
	for y in range(9, 13):
		put.call(9, y, "#####")
	put.call(10, 10, "%%%")
	put.call(10, 11, "%%%")
	put.call(16, 8, "H--------")
	put.call(28, 10, "kkk")
	put.call(34, 3, "V")
	for y in range(4, 12):
		put.call(34, y, "|")
	put.call(37, 12, "G")
	return grid


func _level() -> Node:
	var gs: Node = root.get_node("GameState")
	gs.level_override = {"name": "Test", "short": "Test", "theme": "counter", "time": 300.0,
		"rare": "saffron", "map": _test_map(), "seed": 1, "stage": 0}
	var level: Node = load("res://scenes/level/level.tscn").instantiate()
	root.add_child(level)
	await _frames(2)
	return level


func _run() -> void:
	create_timer(60.0).timeout.connect(func() -> void: quit(2))
	var gs: Node = root.get_node("GameState")
	gs.persist = false
	gs.reset()
	# Les spatules sont testées dès le chargement (avant leur première pause en bout de course).
	var level := await _level()
	var player: CharacterBody2D = level.get("player")
	var mover: MovingPlatform = null
	for node in level.get_node("Entities").get_children():
		if node is MovingPlatform and node.from.y == 8 * 16:
			mover = node
	_check(mover != null, "spatule trouvée")
	if mover:
		player.global_position = mover.position + Vector2(16, -2)
		player.velocity = Vector2.ZERO
		await _frames(4)
		var start_x := player.global_position.x
		var plat_start := mover.position.x
		await _frames(90)
		var moved := player.global_position.x - start_x
		var plat_moved := mover.position.x - plat_start
		_check(absf(moved - plat_moved) < 3.0 and absf(plat_moved) > 10.0,
			"spatule : le chef suit la plateforme (%.0f / %.0f px)" % [moved, plat_moved])
		_check(absf(player.global_position.y - mover.position.y) < 3.0, "spatule : le chef reste dessus")

	# Gelée : propulsion très haut.
	player.global_position = Vector2(4 * 16 + 8, 12 * 16 - 4)
	player.velocity = Vector2.ZERO
	var y0 := player.global_position.y
	var min_y := y0
	for i in 50:
		await physics_frame
		min_y = minf(min_y, player.global_position.y)
	_check(y0 - min_y > 100.0, "gelée : propulsion de %.0f px" % (y0 - min_y))

	# Passage secret : révélé quand le chef y entre.
	player.global_position = Vector2(11 * 16 + 8, 12 * 16)
	player.velocity = Vector2.ZERO
	await _frames(5)
	var revealed := false
	for node in level.get_children():
		if node.has_method("is_revealed") and node.call("is_revealed"):
			revealed = true
	_check(revealed, "passage secret révélé quand le chef y entre")

	# Biscuit : il cède sous le chef.
	player.global_position = Vector2(29 * 16 + 8, 10 * 16 - 9)
	player.velocity = Vector2.ZERO
	await _frames(10)
	var y_on := player.global_position.y
	await _frames(60)
	_check(player.global_position.y > y_on + 20.0, "biscuit : il cède sous le chef")
	level.queue_free()
	await process_frame

	# Spatule verticale (niveau rechargé) : elle monte le chef.
	level = await _level()
	player = level.get("player")
	var lift: MovingPlatform = null
	for node in level.get_node("Entities").get_children():
		if node is MovingPlatform and node.from.x == 34 * 16:
			lift = node
	_check(lift != null, "spatule verticale trouvée")
	if lift:
		player.global_position = lift.position + Vector2(16, -2)
		player.velocity = Vector2.ZERO
		await _frames(4)
		var py0 := player.global_position.y
		var p0 := lift.position.y
		await _frames(120)
		_check(absf((player.global_position.y - py0) - (lift.position.y - p0)) < 4.0 and absf(lift.position.y - p0) > 10.0,
			"spatule verticale : le chef suit (%.0f / %.0f px)" % [player.global_position.y - py0, lift.position.y - p0])
	level.queue_free()
	await process_frame
	gs.level_override = {}

	print("TEST DES PLATEFORMES : %d échec(s)" % _failures)
	quit(1 if _failures > 0 else 0)
