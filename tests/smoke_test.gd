extends Node
## Test de fumée du rogue-like :
##   1. tous les scripts de game/ se compilent ;
##   2. génération d'étages pour de nombreuses graines (plan valable, boss loin
##      du départ, salles spéciales présentes, obstacles qui laissent tout accessible,
##      résultat identique pour une même graine) ;
##   3. une partie simulée : le chef parcourt l'étage 1, nettoie les salles de
##      combat (ennemis éliminés par le test), bat le boss, descend ; puis mort,
##      progression (ingrédients gardés, recettes) et écrans d'interface.
## Usage : godot --headless --path . res://tests/smoke_test.tscn [-- <graines>]
## (une scène plutôt qu'un --script : les autoloads doivent être chargés avant
## que les scripts du jeu ne se compilent).

var _failures := 0


func _ready() -> void:
	_run.call_deferred()


func _check(cond: bool, what: String) -> void:
	print(("  OK   " if cond else "  ÉCHEC ") + what)
	if not cond:
		_failures += 1


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _run() -> void:
	get_tree().create_timer(240.0).timeout.connect(func() -> void:
		push_error("Délai dépassé")
		get_tree().quit(2))
	var game: Node = get_tree().root.get_node_or_null("Game")
	if game == null:
		push_error("Autoload Game introuvable")
		get_tree().quit(1)
		return
	game.persist = false
	game.reset()
	var sound: Node = get_tree().root.get_node_or_null("Sound")
	if sound:
		sound.enabled = false

	print("1. Compilation")
	var count := 0
	for path in _scripts("res://game"):
		var s: GDScript = load(path)
		_check(s != null and s.can_instantiate(), "compile : " + path)
		count += 1

	print("2. Génération")
	var seeds := 200
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		seeds = int(args[0])
	var problems := 0
	var attempts := 0
	var t0 := Time.get_ticks_msec()
	for sd in range(1, seeds + 1):
		for f in Defs.FLOORS.size():
			var plan := DungeonGen.generate(sd, f)
			attempts += int(plan.get("attempts", 0))
			var why := _plan_problem(plan, f)
			if why != "":
				problems += 1
				if problems <= 5:
					print("    graine %d étage %d : %s" % [sd, f, why])
	var ms := Time.get_ticks_msec() - t0
	_check(problems == 0, "%d étages générés sans problème (%.1f ms/étage, %.2f essais en moyenne)" % [
		seeds * Defs.FLOORS.size(), float(ms) / (seeds * Defs.FLOORS.size()), float(attempts) / (seeds * Defs.FLOORS.size())])
	var a := DungeonGen.generate(777, 1)
	var b := DungeonGen.generate(777, 1)
	_check(var_to_str(a) == var_to_str(b), "même graine, même étage")

	print("3. Partie simulée")
	game.new_run(4242)
	_check(game.hp == game.max_hp and game.weapons == ["pepper"], "nouvelle partie : cœurs pleins, poivrier")
	var world: World = load("res://game/world/world.tscn").instantiate()
	get_tree().root.add_child(world)
	await _frames(10)
	_check(world.player != null and world.room != null, "étage 1 construit (%d salles)" % world.rooms.size())
	# Le chef tire un moment : des projectiles apparaissent.
	Input.action_press("fire")
	await _frames(20)
	Input.action_release("fire")
	_check(world.bullets.get_child_count() > 0, "le poivrier tire")
	await _test_weapons(world)
	# Visite de toutes les salles : combat déclenché, ennemis éliminés.
	var fought := 0
	var boss_room: Room = null
	for c: Vector2i in world.rooms:
		var r: Room = world.rooms[c]
		if r.kind == DungeonGen.Kind.BOSS:
			boss_room = r
			continue
		world.player.global_position = r.interior_center() + Vector2(0, 40)
		await _frames(4)
		if r.kind == DungeonGen.Kind.COMBAT:
			_check(r.in_combat, "combat déclenché en entrant (%s)" % str(c))
			for i in 8:
				await _frames(50)
				for e: Node in r.enemies.duplicate():
					if is_instance_valid(e) and (e as Enemy).alive:
						(e as Enemy).hurt(9999.0, Vector2.RIGHT)
				if r.is_cleared:
					break
			_check(r.is_cleared, "salle nettoyée, portes rouvertes (%s)" % str(c))
			fought += 1
	_check(fought > 0, "%d salles de combat nettoyées" % fought)
	_check(game.kills > 0, "%d ennemis vaincus" % game.kills)
	# Frigo avant le boss : sauvegarde.
	var save_room: Room = world.rooms[world.plan["save"]]
	_check(save_room.kind == DungeonGen.Kind.SAVE, "salle du frigo à côté du boss")
	var fridge: Interactable = null
	for child in save_room.get_children():
		if child is Interactable and child.kind == Interactable.Kind.SAVE:
			fridge = child
	world.player.global_position = save_room.interior_center() + Vector2(0, 18)
	await _frames(3)
	_check(fridge != null and fridge.activate(world) and game.has_run_save(), "frigo : partie sauvegardée")
	var saved_hp: int = game.hp
	var saved_coins: int = game.coins
	var saved_cleared := fought
	_check(not fridge.activate(world), "un frigo ne sert qu'une fois")
	# Boss
	game.hp = game.max_hp
	world.player.global_position = boss_room.interior_center() + Vector2(0, 60)
	await _frames(6)
	_check(world.boss != null, "le boss apparaît : %s" % (world.boss.bdata["name"] if world.boss else "?"))
	await _frames(120)
	if world.boss:
		world.boss.hurt(99999.0, Vector2.RIGHT)
	await _frames(150)
	var trapdoor := false
	for child in boss_room.get_children():
		if child is Interactable and child.kind == Interactable.Kind.TRAPDOOR:
			trapdoor = true
	_check(trapdoor, "boss vaincu : la trappe apparaît")
	_check(world.dish_done, "plat du jour servi (ou brûlé)")
	var rare := 0
	for id in Defs.RARE_INGREDIENTS:
		rare += int(game.pantry.get(id, 0))
	# L'ingrédient rare est au sol : on vérifie qu'il existe un ramassable.
	var pickups := 0
	for child in boss_room.get_children():
		if child is Pickup:
			pickups += 1
	_check(pickups > 0, "le boss laisse des objets (%d)" % pickups)
	# Bonus
	var before: float = game.stat("dmg")
	game.apply_bonus("cayenne")
	_check(game.stat("dmg") > before, "bonus appliqué (dégâts ×%.2f)" % game.stat("dmg"))
	game.apply_bonus("apron")
	_check(game.max_hp == Game.BASE_HP + 2, "tablier : +1 cœur maximum")
	_check(game.roll_bonuses(3).size() == 3, "tirage de 3 bonus")
	# Étage suivant
	_check(game.next_floor() and game.floor_index == 1, "passage à l'étage 2")
	world.queue_free()
	await _frames(3)
	var world2: World = load("res://game/world/world.tscn").instantiate()
	get_tree().root.add_child(world2)
	await _frames(10)
	_check(world2.rooms.size() == int(Defs.FLOORS[1]["rooms"]) + 1, "étage 2 construit (%d salles, thème %s)" % [world2.rooms.size(), Defs.FLOORS[1]["theme"]])
	# Mort : les ingrédients restent.
	game.add_ingredient("egg", 2)
	game.add_ingredient("cheese", 2)
	game.hp = 1
	world2.player.hurt(1, Vector2.LEFT)
	await _frames(5)
	_check(not world2.player.alive, "le chef tombe KO à 0 cœur")
	await _frames(120)
	var ko_menu := false
	for child in world2.get_children():
		if child is KoMenu:
			ko_menu = true
	_check(ko_menu, "KO avec un frigo utilisé : menu de reprise")
	# Reprise au frigo (comme le bouton « Reprendre au frigo »).
	game.coins = 999
	_check(game.load_run() and not game.has_run_save(), "reprise : sauvegarde chargée puis consommée")
	_check(game.floor_index == 0 and game.hp == saved_hp and game.coins == saved_coins, "reprise : étage, cœurs et pièces du frigo")
	world2.queue_free()
	await _frames(3)
	world2 = load("res://game/world/world.tscn").instantiate()
	get_tree().root.add_child(world2)
	await _frames(10)
	var cleared := 0
	for r: Room in world2.rooms.values():
		if r.kind == DungeonGen.Kind.COMBAT and r.is_cleared:
			cleared += 1
	_check(world2.room.kind == DungeonGen.Kind.SAVE and world2.player.alive, "reprise : le chef repart du frigo")
	_check(cleared == saved_cleared, "reprise : salles déjà nettoyées restées nettoyées (%d)" % cleared)
	var used_fridge := false
	for child in world2.room.get_children():
		if child is Interactable and child.kind == Interactable.Kind.SAVE:
			used_fridge = child.used
	_check(used_fridge, "reprise : le frigo utilisé reste vide")
	game.hp = 1
	world2.player.hurt(1, Vector2.LEFT)
	await _frames(5)
	game.end_run(false, "ko")
	_check(not game.run_active and game.pantry.get("egg", 0) >= 2, "partie perdue : ingrédients gardés")
	_check(game.can_cook("omelette") and game.cook("omelette"), "recette cuisinée : omelette")
	game.new_run(1)
	_check(game.max_hp == Game.BASE_HP + 2, "amélioration permanente : +1 cœur au départ")
	world2.queue_free()
	await _frames(3)
	await _test_hub()
	# Écrans
	for path in ["res://game/ui/title.tscn", "res://game/ui/kitchen.tscn", "res://game/ui/end_screen.tscn"]:
		var scene: Node = load(path).instantiate()
		get_tree().root.add_child(scene)
		await _frames(3)
		_check(is_instance_valid(scene), "écran chargé : " + path)
		scene.queue_free()
		await _frames(2)

	print("")
	print("Échecs : %d" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


## Chaque arme tire sur un mannequin posé devant le chef et le touche.
func _test_weapons(world: World) -> void:
	var game: Node = get_tree().root.get_node("Game")
	var keep: Array[String] = game.weapons.duplicate()
	var p := world.player
	var r := world.room
	var target := Dummy.new()
	target.room = r
	target.position = r.interior_center() + Vector2(-10, 20) - r.global_position
	r.enemies.append(target)
	r.add_child(target)
	for id: String in Defs.WEAPONS:
		game.weapons = [id] as Array[String]
		game.weapon_slot = 0
		game.changed.emit()
		for b in world.bullets.get_children():
			b.queue_free()
		p.global_position = target.global_position + Vector2(-60, 0)
		p.bot_aim = Vector2.RIGHT
		await _frames(2)   # la main s'oriente avant qu'on vise précisément
		p.bot_aim = (target.center() - p.muzzle()).normalized()
		target._hits.clear()
		Input.action_press("fire")
		await _frames(90)
		Input.action_release("fire")
		var total := 0.0
		for h in target._hits:
			total += h.y
		_check(total > 0.0, "arme %s : touche (%d dégâts en 1,5 s)" % [id, roundi(total)])
		if id == "wok":
			await _frames(90)
			var woks := 0
			for b in world.bullets.get_children():
				if b is Bullet and (b as Bullet).boomerang:
					woks += 1
			_check(woks == 0, "le wok revient dans la main")
	r.enemies.erase(target)
	target.queue_free()
	p.bot_aim = Vector2.ZERO
	game.weapons = keep
	game.weapon_slot = 0
	game.hp = game.max_hp
	game.changed.emit()
	# Trois emplacements : la quatrième arme remplace celle en main.
	game.weapons = ["pepper"] as Array[String]
	game.take_weapon("cork")
	game.take_weapon("eggs")
	_check(game.weapons.size() == 3 and game.weapon_slot == 2, "trois armes portées")
	var dropped: String = game.take_weapon("wok")
	_check(dropped == "eggs" and game.weapons[0] == "pepper", "pleine : l'arme en main est posée, jamais celle de départ")
	_check(game.discovered.has("wok"), "arme prise : ajoutée au râtelier")
	game.weapons = keep
	game.weapon_slot = 0
	game.changed.emit()


## La brigade : une salle, des postes, des mannequins qui encaissent.
func _test_hub() -> void:
	var game: Node = get_tree().root.get_node("Game")
	var hub: World = load("res://game/world/hub.tscn").instantiate()
	get_tree().root.add_child(hub)
	await _frames(10)
	_check(hub.hub and hub.rooms.size() == 1 and not game.run_active, "la brigade se charge (aucune partie en cours)")
	var kinds := {}
	for child in hub.room.get_children():
		if child is Interactable:
			kinds[child.kind] = true
	_check(kinds.has(Interactable.Kind.LIFT) and kinds.has(Interactable.Kind.RACK) and kinds.has(Interactable.Kind.COOKBOOK)
		and kinds.has(Interactable.Kind.CONTINUE), "brigade : monte-charge, râtelier, livre de recettes, frigo")
	var dummy: Dummy = null
	for e in hub.room.enemies:
		if e is Dummy:
			dummy = e
	_check(dummy != null, "brigade : mannequin d'entraînement")
	if dummy:
		hub.player.global_position = dummy.global_position + Vector2(70, 0)
		hub.player.bot_aim = Vector2.LEFT
		await _frames(2)
		hub.player.bot_aim = (dummy.center() - hub.player.muzzle()).normalized()
		Input.action_press("fire")
		await _frames(60)
		Input.action_release("fire")
		hub.player.bot_aim = Vector2.ZERO
		_check(dummy._hits.size() > 0 and dummy.alive, "le mannequin encaisse sans tomber (%d coups)" % dummy._hits.size())
	game.starter = "cork"
	game.discovered["cork"] = true
	game.new_run(5)
	_check(game.weapons == ["cork"], "arme de départ choisie au râtelier")
	game.end_run(false, "abandon")
	game.starter = "pepper"
	var rack := RackMenu.new()
	hub.add_child(rack)
	await _frames(2)
	_check(is_instance_valid(rack), "râtelier : menu ouvert")
	rack._close()
	hub.queue_free()
	await _frames(3)


func _plan_problem(plan: Dictionary, f: int) -> String:
	if plan.is_empty():
		return "aucun plan"
	var rooms: Dictionary = plan["rooms"]
	if rooms.size() != int(Defs.FLOORS[f]["rooms"]) + 1:
		return "%d salles" % rooms.size()
	var kinds := {}
	for c: Vector2i in rooms:
		var r: Dictionary = rooms[c]
		kinds[r["kind"]] = kinds.get(r["kind"], 0) + 1
		for d: String in r["doors"]:
			var n: Vector2i = c + DungeonGen.DIRS[d]
			if not rooms.has(n) or not (rooms[n]["doors"] as Array).has(DungeonGen.OPPOSITE[d]):
				return "porte sans vis-à-vis en %s" % str(c)
		if not DungeonGen._connected(r["layout"], r["doors"]):
			return "obstacles qui bloquent la salle %s" % str(c)
	for k in [DungeonGen.Kind.START, DungeonGen.Kind.BOSS, DungeonGen.Kind.TREASURE, DungeonGen.Kind.SHOP, DungeonGen.Kind.SAVE]:
		if kinds.get(k, 0) != 1:
			return "salle spéciale %d manquante" % k
	var boss: Dictionary = rooms[plan["boss"]]
	if (boss["doors"] as Array).size() != 1 or int(boss["dist"]) < 3:
		return "boss mal placé"
	var sv: Vector2i = plan["save"]
	if rooms[sv]["kind"] != DungeonGen.Kind.SAVE or (sv - plan["boss"]).length_squared() != 1:
		return "frigo mal placé"
	return ""


func _scripts(dir: String) -> Array[String]:
	var out: Array[String] = []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_scripts(dir.path_join(d)))
	return out
