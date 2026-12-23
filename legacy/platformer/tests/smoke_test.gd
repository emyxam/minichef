extends SceneTree
## Test de fumée : joue les 4 étapes d'une partie générée (graine fixe) en
## faisant courir le chef vers la droite en sautant et en dashant, vérifie que la
## cuisson transforme bien le terrain, puis la progression (partie gagnée,
## perdue, quittée), les recettes et le chargement des écrans d'interface.
## Usage : godot --headless --path . --script res://tests/smoke_test.gd

const SIM_FRAMES := 240

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(cond: bool, what: String) -> void:
	print(("  OK   " if cond else "  ÉCHEC ") + what)
	if not cond:
		_failures += 1


func _run() -> void:
	# Garde-fou : le test ne doit jamais bloquer indéfiniment.
	create_timer(120.0).timeout.connect(func() -> void:
		push_error("Délai dépassé")
		quit(2))
	var gs: Node = root.get_node_or_null("GameState")
	if gs == null:
		push_error("Autoload GameState introuvable")
		quit(1)
		return
	# Jamais la vraie sauvegarde du joueur : progression vierge, rien n'est écrit.
	gs.persist = false
	gs.reset()

	# Une partie complète de niveaux générés (graine fixe : le test est reproductible).
	gs.new_run(12345)
	for stage: int in gs.RUN_STAGES:
		gs.run["stage"] = stage
		var level: Node = load("res://scenes/level/level.tscn").instantiate()
		root.add_child(level)
		await physics_frame
		var data: Dictionary = gs.current_level_data()
		var i := stage + 1
		_check(level.get("heat") == 0.0, "étape %d : la cuisson attend le premier mouvement" % i)
		_check(gs.run["in_level"], "étape %d : niveau commencé (quitter = partie perdue)" % i)
		Input.action_press("move_right")
		for f in SIM_FRAMES:
			if f % 40 == 0:
				Input.action_press("jump")
			elif f % 40 == 20:
				Input.action_release("jump")
			if f % 50 == 10:
				Input.action_press("dash")
			elif f % 50 == 11:
				Input.action_release("dash")
			await physics_frame
		Input.action_release("move_right")
		var player: Node2D = level.get("player")
		print("%s (%d×%d, %s) : chef en %s, chaleur %.2f, morts %d" % [
			data["name"], (data["map"][0] as String).length(), data["map"].size(), ", ".join(data["rooms"]),
			player.global_position, level.get("heat"), level.get("deaths")])
		_check(level.get("heat") > 0.0, "étape %d : la cuisson a démarré" % i)

		# Avance la cuisson à 65 % : beurre fondu, caramel durci, pâte levée, pop-corn éclaté.
		level.set("_elapsed", gs.cook_time() * 0.65)
		await physics_frame
		await physics_frame
		var checks := {"is_melted": "beurre fondu", "is_hard": "caramel durci", "is_popped": "pop-corn éclaté"}
		for method: String in checks:
			for node in level.get_tree().get_nodes_in_group("cooking"):
				if node.has_method(method):
					_check(node.call(method), "étape %d : %s à 65 %%" % [i, checks[method]])
					break
		for node in level.get_tree().get_nodes_in_group("cooking"):
			if node.has_method("current_rise"):
				_check(node.current_rise() > 60.0, "étape %d : pâte levée (%.0f px)" % [i, node.current_rise()])
				break
		level.queue_free()
		await process_frame

	# Génération : même graine = même niveau ; autre graine = autre niveau.
	var a := LevelGen.generate(777, 2)
	_check(a["map"] == LevelGen.generate(777, 2)["map"], "même graine, même niveau")
	_check(a["map"] != LevelGen.generate(778, 2)["map"], "autre graine, autre niveau")
	_check(Levels.count_char(a, "R") == 1 and Catalog.is_rare(a["rare"]), "un ingrédient rare par niveau")

	# Partie perdue : tout le butin de la partie disparaît.
	gs.reset()
	gs.new_run(42)
	gs.start_level()
	_check(gs.stats["runs"] == 1, "la partie compte dès la première étape")
	gs.add_to_basket("egg")
	gs.pick_rare()
	gs.pick_spoon(0)
	var rare: String = gs.current_level_data()["rare"]
	gs.finish_level(3)
	_check(gs.run_stage() == 1 and gs.run_loot().get("egg", 0) == 1 and gs.run_loot().get(rare, 0) == 1,
		"plat servi : le panier rejoint le butin de la partie")
	_check(gs.pantry.is_empty() and gs.spoons == 0, "le butin n'est pas encore au garde-manger")
	gs.start_level()
	gs.lose_run("burnt")
	_check(not gs.has_run() and gs.pantry.is_empty() and gs.last_result.get("kind") == "lost",
		"plat brûlé : toute la partie est perdue")

	# Partie gagnée : le butin entre au garde-manger.
	gs.new_run(43)
	for stage in gs.RUN_STAGES:
		gs.start_level()
		gs.add_to_basket("cheese")
		gs.pick_rare()
		gs.pick_spoon(0)
		gs.finish_level(2)
	_check(not gs.has_run() and gs.last_result.get("kind") == "won", "4 étapes servies : partie gagnée")
	var rares := 0
	for id: String in Catalog.RARE_ORDER:
		rares += gs.pantry.get(id, 0)
	_check(gs.pantry.get("cheese", 0) == 4 and rares == 4 and gs.spoons == 4, "le butin entre au garde-manger")
	_check(gs.stats["wins"] == 1 and gs.stats["best_stars"] == 8, "statistiques de la partie")

	# Quitter en plein niveau = partie perdue.
	gs.new_run(44)
	gs.start_level()
	gs.resolve_interrupted_run()
	_check(not gs.has_run() and gs.last_result.get("reason") == "quit", "jeu quitté en plein niveau : partie perdue")

	gs.pantry = {"egg": 4, "cheese": 5, "tomato": 3, "flour": 4, "saffron": 1, "truffle": 1, "vanilla": 1, "chocolate": 1}
	_check(gs.cook("omelette") and gs.has_upgrade("slow_cook"), "omelette → feu doux")
	_check(gs.cook("pizza") and gs.max_dashes() == 2, "pizza → double dash")
	_check(gs.cook("risotto") and gs.has_upgrade("flair"), "risotto → flair du chef")
	_check(gs.cook("fondant") and gs.has_upgrade("second_chance"), "fondant → seconde chance")
	_check(gs.stars_for_heat(0.3) == 3 and gs.stars_for_heat(0.9) == 1, "notes en toques")

	gs.new_run(45)
	gs.last_result = {"kind": "lost", "reason": "burnt", "stage": 2}
	for path: String in ["res://scenes/ui/kitchen.tscn", "res://scenes/ui/title.tscn", "res://scenes/ui/world_map.tscn"]:
		var node: Node = load(path).instantiate()
		root.add_child(node)
		await process_frame
		node.queue_free()
		print(path, " OK")

	print("SMOKE TEST TERMINÉ : %d échec(s)" % _failures)
	quit(1 if _failures > 0 else 0)
