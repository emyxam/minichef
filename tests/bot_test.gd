extends Node
## Robot joueur : traverse chaque étage pour de vrai (aucun ennemi tué par le
## test) et mesure les dégâts subis par salle et par boss. Sert à régler la
## difficulté : un joueur humain attentif fait en général mieux que ce robot.
## Il a des cœurs illimités pour aller au bout ; on compte ce qu'il aurait perdu.
## Usage : godot --headless --path . res://tests/bot_test.tscn [-- <nb de graines>]

const ROOM_LIMIT := 60.0
const BOSS_LIMIT := 150.0

var game: Node
var world: World
var _strafe := 1.0
var _strafe_t := 0.0


func _ready() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _run() -> void:
	game = get_tree().root.get_node("Game")
	game.persist = false
	var seeds := 3
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		seeds = int(args[0])
	for f in Defs.FLOORS.size():
		var room_dmg: Array[float] = []
		var room_time: Array[float] = []
		var boss_dmg: Array[float] = []
		var boss_time: Array[float] = []
		var timeouts := 0
		for sd in range(1, seeds + 1):
			game.new_run(sd * 31)
			game.floor_index = f
			# Le robot gagne un bonus par étage déjà passé, comme un joueur moyen.
			for i in f * 2:
				game.apply_bonus(game.roll_bonuses(1)[0])
			game.max_hp = 100000
			game.hp = 100000
			world = load("res://game/world/world.tscn").instantiate()
			get_tree().root.add_child(world)
			await _frames(5)
			if OS.get_cmdline_user_args().has("nohud"):
				world.hud.set_process(false)
			for r: Room in world.rooms.values():
				if r.kind != DungeonGen.Kind.COMBAT and r.kind != DungeonGen.Kind.BOSS:
					continue
				var real0 := Time.get_ticks_msec()
				var res := await _fight(r, BOSS_LIMIT if r.kind == DungeonGen.Kind.BOSS else ROOM_LIMIT)
				if OS.get_cmdline_user_args().has("verbose"):
					print("  salle %s : %.1f cœurs, %.1f s de jeu, %d ms réels" % [str(r.cell), res[0], res[1], Time.get_ticks_msec() - real0])
				if res[1] < 0.0:
					timeouts += 1
					continue
				if r.kind == DungeonGen.Kind.BOSS:
					boss_dmg.append(res[0])
					boss_time.append(res[1])
				else:
					room_dmg.append(res[0])
					room_time.append(res[1])
			world.queue_free()
			await _frames(3)
		print("Étage %d (%s) : salle = %.2f cœurs perdus en %.1f s (pire %.1f) · boss = %.2f cœurs en %.1f s (pire %.1f) · temps dépassé : %d" % [
			f + 1, Defs.FLOORS[f]["name"], _avg(room_dmg), _avg(room_time), _max(room_dmg), _avg(boss_dmg), _avg(boss_time), _max(boss_dmg), timeouts])
	get_tree().quit()


## Renvoie [cœurs perdus, durée] (durée -1 si le temps est dépassé).
func _fight(r: Room, limit: float) -> Array:
	var p := world.player
	p.global_position = r.interior_center() + Vector2(0, 60)
	await _frames(3)
	var hits0: int = game.hits_taken
	var t := 0.0
	while not r.is_cleared and t < limit:
		if OS.get_cmdline_user_args().has("verbose") and int(t * 60.0) % 120 == 0:
			print("    t=%.1f scale=%.2f phys=%.1fms proc=%.1fms objets=%d balles=%d ennemis=%d" % [t, Engine.time_scale,
				Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
				Performance.get_monitor(Performance.OBJECT_NODE_COUNT), world.bullets.get_child_count(), r.enemies.size()])
		_think(r, 1.0 / 60.0)
		await get_tree().physics_frame
		t += 1.0 / 60.0
	_release()
	await _frames(2)
	var lost := float(game.hits_taken - hits0) / 2.0
	return [lost, t if r.is_cleared else -1.0]


func _think(r: Room, delta: float) -> void:
	var p := world.player
	var target: Enemy = null
	var best := INF
	for e: Node in r.enemies:
		var en := e as Enemy
		if en and en.alive:
			var d := en.global_position.distance_squared_to(p.global_position)
			if d < best:
				best = d
				target = en
	_strafe_t -= delta
	if _strafe_t <= 0.0:
		_strafe_t = randf_range(1.2, 2.5)
		_strafe = -_strafe
	var want := Vector2.ZERO
	if target:
		var to := target.center() - p.center()
		p.bot_aim = to
		Input.action_press("fire")
		var d := to.length()
		want += to.normalized().orthogonal() * _strafe
		if d < 80.0:
			want -= to.normalized() * 1.2
		elif d > 140.0:
			want += to.normalized()
	else:
		Input.action_release("fire")
	# Esquive : s'écarte des projectiles proches, glisse si l'un arrive dessus.
	var dodge := false
	for b: Node in world.bullets.get_children():
		var bullet := b as Bullet
		if bullet == null or bullet.from_player:
			continue
		var rel := p.center() - bullet.global_position
		var dist := rel.length()
		if dist < 46.0 and bullet.velocity.dot(rel) > 0.0:
			want += rel.normalized() * (46.0 - dist) / 20.0
			if dist < 16.0:
				dodge = true
	# Murs : revient vers le centre près des bords.
	var inner := r.interior_rect().grow(-28)
	if not inner.has_point(p.global_position):
		want += (r.interior_center() - p.global_position).normalized() * 1.5
	want = want.limit_length(1.0)
	_move(want)
	if dodge:
		Input.action_press("dodge")
	else:
		Input.action_release("dodge")


func _move(v: Vector2) -> void:
	for pair: Array in [["move_left", -v.x], ["move_right", v.x], ["move_up", -v.y], ["move_down", v.y]]:
		if pair[1] > 0.05:
			Input.action_press(pair[0], minf(pair[1], 1.0))
		else:
			Input.action_release(pair[0])


func _release() -> void:
	for a in ["move_left", "move_right", "move_up", "move_down", "fire", "dodge"]:
		Input.action_release(a)


func _avg(a: Array[float]) -> float:
	var s := 0.0
	for v in a:
		s += v
	return s / maxf(a.size(), 1.0)


func _max(a: Array[float]) -> float:
	var m := 0.0
	for v in a:
		m = maxf(m, v)
	return m
