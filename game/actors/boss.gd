class_name Boss
extends Enemy
## Boss d'étage : enchaîne les attaques de sa liste (Defs.BOSSES), entrecoupées
## de déplacements. Sous 50 % de vie, il passe en phase 2 : plus de projectiles,
## pauses plus courtes.

signal health_changed(ratio: float)

var bdata: Dictionary
var max_hp := 100.0
var phase2 := false
var _pattern := ""
var _queue: Array[String] = []
var _move_to := Vector2.ZERO
var _angle := 0.0
var _count := 0


func setup_boss(index: int, room_in: Room) -> void:
	bdata = Defs.BOSSES[index]
	kind = "boss"
	boss = true
	room = room_in
	data = {"row": bdata["row"], "coin": 0.0}
	max_hp = bdata["hp"]
	hp = max_hp
	radius = bdata["radius"]
	speed = bdata["speed"]
	_rng.seed = hash([Game.seed_value, index, "boss"])


func _ready() -> void:
	collision_layer = 4
	collision_mask = 1 | 8
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 13.0
	shape.shape = circle
	shape.position = Vector2(0, -12)
	add_child(shape)
	_shadow = Spr.shadow(46)
	_shadow.z_index = -2
	add_child(_shadow)
	sprite = Spr.sprite("bosses", 3, 3, Vector2(0, -27))
	sprite.frame = int(bdata["row"]) * 3
	add_child(sprite)
	_state = "intro"


func center() -> Vector2:
	return global_position + Vector2(0, -24)


func _physics_process(delta: float) -> void:
	if not alive:
		return
	_t += delta
	_anim += delta
	_flash -= delta
	_update_status(delta)
	if not alive:
		return
	var p := _player()
	if p == null or not p.alive:
		velocity = Vector2.ZERO
		_draw_frame()
		return
	match _state:
		"intro":
			if _t > 1.6:
				_next_move()
		"move":
			var to := _move_to - global_position
			if to.length() > 4.0:
				_steer(to.normalized(), speed * (1.3 if phase2 else 1.0), delta, 300.0)
			else:
				velocity = velocity.move_toward(Vector2.ZERO, 400.0 * delta)
			if _t > (0.9 if phase2 else 1.5):
				_start_pattern()
		"attack":
			_attack(p, delta)
	move_and_slide()
	if p.can_be_hit():
		var r := radius + Player.HIT_RADIUS - 4.0
		if center().distance_squared_to(p.center()) < r * r:
			p.hurt(1, (p.global_position - global_position).normalized())
	_draw_frame()


func _next_move() -> void:
	var r := room.interior_rect().grow(-56)
	_move_to = Vector2(_rng.randf_range(r.position.x, r.end.x), _rng.randf_range(r.position.y, r.end.y))
	_set_state("move")


func _start_pattern() -> void:
	if _queue.is_empty():
		for pat: String in bdata["patterns"]:
			_queue.append(pat)
		# Ordre mélangé à chaque cycle (graine de la partie : reproductible)
		for i in range(_queue.size() - 1, 0, -1):
			var j := _rng.randi_range(0, i)
			var tmp := _queue[i]
			_queue[i] = _queue[j]
			_queue[j] = tmp
	_pattern = _queue.pop_front()
	_count = 0
	_angle = _rng.randf() * TAU
	_dir = Vector2.ZERO
	_set_state("attack")


func _attack(p: Player, delta: float) -> void:
	var bf: int = bdata["bullet"]
	var extra := 1.35 if phase2 else 1.0
	match _pattern:
		"ring", "ring_double":
			velocity = velocity.move_toward(Vector2.ZERO, 500.0 * delta)
			var waves := 2 if _pattern == "ring" else 4
			if _count < waves and _t > 0.35 + _count * 0.32:
				_ring(int(14 * extra), 80.0 + 8.0 * _count, bf, _angle + (PI / 14.0) * (_count % 2))
				_count += 1
			if _t > 0.5 + waves * 0.32:
				_next_move()
		"spread", "spread_fan":
			velocity = velocity.move_toward(Vector2.ZERO, 500.0 * delta)
			var n := int((5 if _pattern == "spread" else 9) * extra)
			var arc := 0.9 if _pattern == "spread" else 1.6
			if _count < 3 and _t > 0.3 + _count * 0.45:
				var base := (p.center() - center()).angle()
				for i in n:
					var a := base + lerpf(-arc / 2.0, arc / 2.0, float(i) / float(maxi(n - 1, 1)))
					_fire(Vector2.from_angle(a) * 110.0, bf)
				_count += 1
				World.current.sfx("enemy_shot")
			if _t > 1.8:
				_next_move()
		"spiral", "spiral_double":
			velocity = velocity.move_toward(Vector2.ZERO, 500.0 * delta)
			var arms := (2 if _pattern == "spiral" else 3) + (1 if phase2 else 0)
			if _t > 0.3 + _count * 0.07 and _t < 2.8:
				for k in arms:
					_fire(Vector2.from_angle(_angle + TAU * k / arms) * 85.0, bf)
					if _pattern == "spiral_double" and _count % 2 == 0:
						_fire(Vector2.from_angle(-_angle * 0.8 + TAU * k / arms + 0.3) * 65.0, bf)
				_angle += 0.33
				_count += 1
			if _t > 3.1:
				_next_move()
		"leaf_wall":
			velocity = velocity.move_toward(Vector2.ZERO, 500.0 * delta)
			if _count < 3 and _t > 0.4 + _count * 0.8:
				var base := (p.center() - center()).angle()
				var n := 22
				var gap := _rng.randi_range(4, n - 6)
				for i in n:
					if i >= gap and i < gap + (5 if not phase2 else 4):
						continue
					var a := base + lerpf(-1.4, 1.4, float(i) / float(n - 1))
					_fire(Vector2.from_angle(a) * 68.0, bf)
				_count += 1
				World.current.sfx("enemy_shot")
			if _t > 2.9:
				_next_move()
		"charge", "dash_fire":
			var dashes := 1 if _pattern == "charge" else 3
			var dash_t := 0.75 if _pattern == "charge" else 0.45
			var aim_t := 0.6 if _pattern == "charge" else 0.35
			var cycle := aim_t + dash_t
			var local := _t - _count * cycle
			if local < aim_t:
				velocity = velocity.move_toward(Vector2.ZERO, 900.0 * delta)
				sprite.position.x = sin(_t * 70.0) * 1.5
				_dir = (p.global_position - global_position).normalized()
			elif local < cycle:
				sprite.position.x = 0.0
				velocity = _dir * (240.0 if _pattern == "charge" else 210.0)
				if _pattern == "dash_fire" and int(local * 30.0) % 3 == 0:
					_fire(Vector2.from_angle(_rng.randf() * TAU) * 14.0, bf, 1.6)
				if get_slide_collision_count() > 0:
					World.current.shake(6.0)
					_ring(int(10 * extra), 90.0, bf, _rng.randf() * TAU)
					_count += 1
					_t = _count * cycle
			else:
				_count += 1
			if _count >= dashes:
				_next_move()
		_:
			if _pattern.begins_with("summon_"):
				velocity = velocity.move_toward(Vector2.ZERO, 500.0 * delta)
				if _count == 0 and _t > 0.5:
					# Pas plus de 3 renforts en même temps (2 pour les glaçons, qui tirent beaucoup).
					var k := _pattern.substr(7)
					var cap := 2 if k == "ice" else 3
					var alive := 0
					for e: Node in room.enemies:
						if e != self and (e as Enemy).alive:
							alive += 1
					for i in mini(2 if phase2 else 1 + int(k != "ice"), cap - alive):
						room.spawn_enemy(k, global_position + Vector2.from_angle(_rng.randf() * TAU) * 40.0)
					_count = 1
				if _t > 1.2:
					_next_move()
			else:
				_next_move()


func _fire(v: Vector2, frame: int, life := 6.0) -> void:
	Bullet.spawn(World.current.bullets, center() + v.normalized() * 10.0, v, frame,
		{"from_player": false, "radius": 3.4, "life": life, "orient": frame == 7 or frame == 10})


func hurt(dmg: float, dir: Vector2, burn := 0.0, slow := 0.0) -> void:
	if not alive or _state == "intro":
		return
	hp -= dmg
	_flash = 0.06
	if burn > 0.0 and _rng.randf() < burn * 0.5:
		_burn_t = 2.0
	if slow > 0.0 and _rng.randf() < slow * 0.5:
		_slow_t = 1.0
	if not phase2 and hp < max_hp * 0.5:
		phase2 = true
		World.current.shake(5.0)
		World.current.fx(center(), Fx.Kind.STEAM, 12)
	health_changed.emit(maxf(hp, 0.0) / max_hp)
	if hp <= 0.0:
		_die(false)


func _update_status(delta: float) -> void:
	super(delta)
	health_changed.emit(maxf(hp, 0.0) / max_hp)


func _die(_drop: bool) -> void:
	if not alive:
		return
	alive = false
	collision_layer = 0
	Game.kills += 1
	Game.stats["bosses"] += 1
	World.current.clear_enemy_bullets(Vector2.ZERO, 99999.0)
	World.current.sfx("boss_die")
	killed.emit(self)
	for i in 6:
		await get_tree().create_timer(0.12).timeout
		World.current.fx(center() + Vector2(randf_range(-18, 18), randf_range(-18, 18)), Fx.Kind.STAR, 10)
		World.current.shake(5.0)
	World.current.fx(center(), Fx.Kind.FLOUR, 20)
	var tw := create_tween()
	tw.tween_property(sprite, "scale", Vector2(Art.DOWN.x * 1.6, 0.0), 0.25)
	tw.tween_callback(queue_free)


func _draw_frame() -> void:
	var row := int(bdata["row"])
	var col := int(_anim * 2.5) % 2
	if _state == "attack" or _state == "intro" and _t > 1.0:
		col = 2
	sprite.frame = row * 3 + col
	sprite.modulate = Color(3, 3, 3) if _flash > 0.0 else (Color(1.15, 0.85, 0.85) if phase2 else Color.WHITE)
