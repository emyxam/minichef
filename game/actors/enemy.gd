class_name Enemy
extends CharacterBody2D
## Ennemi générique ; le comportement dépend de `kind` (voir Defs.ENEMIES) :
##   fly      : vole vers le chef en zigzaguant, par-dessus les obstacles
##   meatball : marche vers le chef puis fonce en ligne droite
##   pea      : se déplace peu, tire des rafales de 3 petits pois
##   chili    : court vers le chef et explose en couronne de flammes
##   onion    : garde ses distances, lâche des anneaux de rondelles
##   carrot   : vise (laser) puis tire un pépin très rapide
##   ice      : glisse en diagonale, rebondit et projette des éclats à chaque rebond
## La position du nœud est celle des pieds.

signal killed(enemy: Enemy)

var kind := "fly"
var data: Dictionary
var room: Room
var alive := true
var hp := 10.0
var radius := 6.0
var speed := 40.0
var flying := false
var boss := false

var _state := "spawn"
var _t := 0.0                 ## temps dans l'état courant
var _cd := 0.0                ## recharge de l'attaque
var _dir := Vector2.ZERO
var _burn_t := 0.0
var _burn_tick := 0.0
var _slow_t := 0.0
var _flash := 0.0
var _anim := 0.0
var _phase := 0.0
var _aim_line := Vector2.ZERO
var _shots := 0
var _rng := RandomNumberGenerator.new()

var sprite: Sprite2D
var _shadow: Sprite2D


func setup(kind_in: String, room_in: Room, hp_mult: float) -> void:
	kind = kind_in
	room = room_in
	data = Defs.ENEMIES[kind]
	hp = float(data["hp"]) * hp_mult
	radius = data["radius"]
	speed = data["speed"]
	flying = data.get("fly", false)
	if Game.enraged:
		speed *= 1.25
	_rng.seed = hash([get_instance_id(), kind])
	_phase = _rng.randf() * TAU


func _ready() -> void:
	collision_layer = 4
	collision_mask = 1 if flying else 1 | 8
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = maxf(radius * 0.7, 3.5)
	shape.shape = circle
	shape.position = Vector2(0, -circle.radius)
	add_child(shape)
	_shadow = Spr.shadow(radius * 2.4)
	_shadow.z_index = -2
	add_child(_shadow)
	sprite = Spr.sprite("enemies", 4, 7, Vector2(0, -16 if flying else -10))
	sprite.frame = int(data["row"]) * 4
	add_child(sprite)
	sprite.scale = Vector2.ZERO
	var tw := create_tween()
	tw.tween_property(sprite, "scale", Art.DOWN, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_cd = _rng.randf_range(0.8, 1.8)
	if kind == "ice":
		_dir = Vector2([-1, 1][_rng.randi_range(0, 1)], [-1, 1][_rng.randi_range(0, 1)]).normalized()


func center() -> Vector2:
	return global_position + Vector2(0, -15.0 if flying else -radius - 2.0)


func _player() -> Player:
	return World.current.player if World.current else null


func _physics_process(delta: float) -> void:
	if not alive:
		return
	_t += delta
	_cd -= delta
	_flash -= delta
	_anim += delta
	_update_status(delta)
	if not alive:
		return
	var p := _player()
	if _state == "spawn":
		if _t > 0.45:
			_set_state("move")
		_draw_frame()
		return
	if p == null or not p.alive:
		velocity = velocity.move_toward(Vector2.ZERO, 300.0 * delta)
		move_and_slide()
		_draw_frame()
		return
	var spd := speed * (0.5 if _slow_t > 0.0 else 1.0)
	var rate := 0.8 if Game.enraged else 1.0
	match kind:
		"fly": _fly(p, spd, delta)
		"meatball": _meatball(p, spd, rate, delta)
		"pea": _pea(p, spd, rate, delta)
		"chili": _chili(p, spd, delta)
		"onion": _onion(p, spd, rate, delta)
		"carrot": _carrot(p, spd, rate, delta)
		"ice": _ice(spd, rate, delta)
	_separate(delta)
	move_and_slide()
	# Contact
	if p.can_be_hit():
		var r := radius + Player.HIT_RADIUS + 1.0
		if center().distance_squared_to(p.center()) < r * r:
			p.hurt(1, (p.global_position - global_position).normalized())
	_draw_frame()
	queue_redraw()


func _set_state(s: String) -> void:
	_state = s
	_t = 0.0
	_shots = 0


func _steer(target_dir: Vector2, spd: float, delta: float, accel := 500.0) -> void:
	velocity = velocity.move_toward(target_dir * spd, accel * delta)


func _path_dir(p: Player) -> Vector2:
	if flying or room == null:
		return (p.global_position - global_position).normalized()
	return room.flow_dir(global_position, p.global_position)


# ------------------------------------------------------------- comportements
func _fly(p: Player, spd: float, delta: float) -> void:
	var to := (p.center() - center()).normalized()
	var wobble := to.orthogonal() * sin(_anim * 5.0 + _phase) * 0.8
	_steer((to + wobble).normalized(), spd, delta, 260.0)


func _meatball(p: Player, spd: float, rate: float, delta: float) -> void:
	match _state:
		"move":
			_steer(_path_dir(p), spd, delta)
			if _cd <= 0.0 and global_position.distance_to(p.global_position) < 150.0 and _clear_shot(p.center()):
				_dir = (p.global_position - global_position).normalized()
				_set_state("aim")
		"aim":
			velocity = velocity.move_toward(Vector2.ZERO, 600.0 * delta)
			sprite.position.x = sin(_t * 70.0) * 0.8
			if _t > 0.5:
				sprite.position.x = 0.0
				_set_state("charge")
		"charge":
			velocity = _dir * 200.0
			if get_slide_collision_count() > 0 or _t > 0.7:
				if get_slide_collision_count() > 0:
					World.current.shake(3.0)
					World.current.fx(global_position, Fx.Kind.DUST, 6)
					if Game.floor_index >= 1:
						_ring(6, 80.0, 9, _rng.randf() * TAU)
				_cd = _rng.randf_range(2.4, 3.4) * rate
				_set_state("stun")
		"stun":
			velocity = velocity.move_toward(Vector2.ZERO, 900.0 * delta)
			if _t > 0.55:
				_set_state("move")


func _pea(p: Player, spd: float, rate: float, delta: float) -> void:
	match _state:
		"move":
			# Tourne lentement autour du chef
			var to := (p.global_position - global_position)
			var side := to.normalized().orthogonal() * (1.0 if sin(_phase + _anim * 0.4) > 0.0 else -1.0)
			var want := side
			if to.length() > 150.0:
				want = (side + _path_dir(p) * 1.5).normalized()
			_steer(want, spd, delta)
			if _cd <= 0.0 and _clear_shot(p.center()):
				_set_state("fire")
		"fire":
			velocity = velocity.move_toward(Vector2.ZERO, 500.0 * delta)
			if _shots < 3 and _t > 0.3 + _shots * 0.14:
				_shots += 1
				_shoot_at(p.center(), 115.0, 5, randf_range(-0.08, 0.08))
			if _t > 0.85:
				_cd = _rng.randf_range(1.8, 2.6) * rate
				_set_state("move")


func _chili(p: Player, spd: float, delta: float) -> void:
	match _state:
		"move":
			_steer(_path_dir(p), spd, delta, 700.0)
			if global_position.distance_to(p.global_position) < 30.0:
				_set_state("fuse")
		"fuse":
			velocity = velocity.move_toward(Vector2.ZERO, 900.0 * delta)
			sprite.position.x = sin(_t * 80.0) * 1.0
			if _t > 0.55:
				_explode()


func _onion(p: Player, spd: float, rate: float, delta: float) -> void:
	match _state:
		"move":
			var to := p.global_position - global_position
			var d := to.length()
			var want := Vector2.ZERO
			if d < 90.0:
				want = -to.normalized()
			elif d > 150.0:
				want = _path_dir(p)
			else:
				want = to.normalized().orthogonal() * (1.0 if sin(_phase) > 0.0 else -1.0)
			_steer(want, spd, delta)
			if _cd <= 0.0:
				_set_state("cry")
		"cry":
			velocity = velocity.move_toward(Vector2.ZERO, 500.0 * delta)
			if _t > 0.4:
				var n := 8 if Game.floor_index < 2 else 12
				_ring(n, 72.0, 8, _phase)
				_phase += PI / n
				_cd = _rng.randf_range(2.6, 3.4) * rate
				_set_state("move")


func _carrot(p: Player, spd: float, rate: float, delta: float) -> void:
	match _state:
		"move":
			if _dir == Vector2.ZERO or _t > 1.2:
				_dir = Vector2.from_angle(_rng.randf() * TAU)
				_t = 0.0
			_steer(_dir, spd, delta)
			if _cd <= 0.0 and _clear_shot(p.center()):
				_set_state("aim")
		"aim":
			velocity = velocity.move_toward(Vector2.ZERO, 600.0 * delta)
			_aim_line = p.center()
			if _t > 0.85:
				var v := (_aim_line - center()).normalized()
				Bullet.spawn(World.current.bullets, center() + v * 6.0, v * 270.0, 11,
					{"from_player": false, "radius": 3.0, "life": 2.5, "orient": true})
				World.current.sfx("enemy_shot")
				_aim_line = Vector2.ZERO
				_cd = _rng.randf_range(2.4, 3.0) * rate
				_dir = Vector2.ZERO
				_set_state("move")


func _ice(spd: float, rate: float, _delta: float) -> void:
	velocity = _dir * spd
	if get_slide_collision_count() > 0:
		var n := get_slide_collision(0).get_normal()
		_dir = _dir.bounce(n).normalized()
		if _cd <= 0.0:
			_ring(4, 95.0, 7, _dir.angle() + PI / 4.0)
			_cd = 0.6 * rate


# ------------------------------------------------------------------ tirs
func _shoot_at(target: Vector2, spd: float, frame: int, jitter := 0.0) -> void:
	var v := (target - center()).normalized().rotated(jitter)
	Bullet.spawn(World.current.bullets, center() + v * 5.0, v * spd, frame, {"from_player": false, "radius": 3.0, "life": 4.0})
	World.current.sfx("enemy_shot")


func _ring(n: int, spd: float, frame: int, offset := 0.0) -> void:
	for i in n:
		var v := Vector2.from_angle(offset + TAU * i / n)
		Bullet.spawn(World.current.bullets, center() + v * 4.0, v * spd, frame,
			{"from_player": false, "radius": 3.0, "life": 5.0, "orient": frame == 7 or frame == 10})
	World.current.sfx("enemy_shot")


func _clear_shot(target: Vector2) -> bool:
	var q := PhysicsRayQueryParameters2D.create(center(), target, 1 | 8)
	return get_world_2d().direct_space_state.intersect_ray(q).is_empty()


func _separate(delta: float) -> void:
	if room == null:
		return
	for e: Node in room.enemies:
		var other := e as Enemy
		if other == null or other == self or not other.alive:
			continue
		var d := global_position - other.global_position
		var min_d := radius + other.radius
		if d.length_squared() < min_d * min_d and d.length_squared() > 0.01:
			velocity += d.normalized() * 260.0 * delta * (min_d - d.length())


func _explode() -> void:
	_ring(8, 95.0, 6, _rng.randf() * TAU)
	World.current.fx(center(), Fx.Kind.EMBER, 12)
	World.current.shake(4.0)
	World.current.sfx("explode")
	var p := _player()
	if p and p.can_be_hit() and p.center().distance_to(center()) < 22.0:
		p.hurt(1, (p.global_position - global_position).normalized())
	_die(false)


# ------------------------------------------------------------------ dégâts
func hurt(dmg: float, dir: Vector2, burn := 0.0, slow := 0.0) -> void:
	if not alive or _state == "spawn":
		return
	hp -= dmg
	_flash = 0.07
	if not boss and _state != "charge":
		velocity += dir * 35.0
	if burn > 0.0 and _rng.randf() < burn:
		_burn_t = 3.0
	if slow > 0.0 and _rng.randf() < slow:
		_slow_t = 2.0
	if hp <= 0.0:
		if kind == "chili":
			_explode()
		else:
			_die(true)


func _update_status(delta: float) -> void:
	if _burn_t > 0.0:
		_burn_t -= delta
		_burn_tick -= delta
		if _burn_tick <= 0.0:
			_burn_tick = 0.5
			World.current.fx(center(), Fx.Kind.EMBER, 2)
			hp -= 2.0
			_flash = 0.05
			if hp <= 0.0:
				_die(true)
	_slow_t -= delta


func _die(drop: bool) -> void:
	if not alive:
		return
	alive = false
	collision_layer = 0
	Game.kills += 1
	World.current.fx(center(), Fx.Kind.STAR, 7)
	World.current.fx(center(), Fx.Kind.FLOUR, 5)
	World.current.sfx("enemy_die")
	if drop:
		World.current.enemy_drop(global_position, float(data.get("coin", 0.3)))
	killed.emit(self)
	var tw := create_tween()
	tw.tween_property(sprite, "scale", Vector2(Art.DOWN.x * 1.5, 0.0), 0.15)
	tw.tween_callback(queue_free)


func _draw_frame() -> void:
	var row := int(data["row"])
	var col := 0
	match kind:
		"fly":
			col = int(_anim * 18.0) % 2
		"meatball":
			col = {"aim": 2, "charge": 3}.get(_state, int(_anim * 4.0) % 2)
		"pea":
			col = 0 if _state != "fire" else (1 if _t < 0.25 else 2)
		"chili":
			col = 2 if _state == "fuse" else int(_anim * 6.0) % 2
		"onion":
			col = 2 if _state == "cry" else int(_anim * 2.5) % 2
		"carrot":
			col = 2 if _state == "aim" else int(_anim * 3.0) % 2
		"ice":
			col = 2 if _cd > 0.4 else int(_anim * 3.0) % 2
	sprite.frame = row * 4 + col
	if absf(velocity.x) > 4.0:
		sprite.flip_h = velocity.x < 0.0
	if _flash > 0.0:
		sprite.modulate = Color(3, 3, 3)
	elif _burn_t > 0.0:
		sprite.modulate = Color(1.3, 0.75, 0.5)
	elif _slow_t > 0.0:
		sprite.modulate = Color(0.7, 0.9, 1.4)
	else:
		sprite.modulate = Color.WHITE
	if flying:
		sprite.position.y = sin(_anim * 6.0) * 1.2


func _draw() -> void:
	if _aim_line != Vector2.ZERO and alive:
		var from := center() - global_position
		var to := _aim_line - global_position
		var k := clampf(_t / 0.85, 0.0, 1.0)
		draw_line(from, from + (to - from) * 3.0, Color(1, 0.2, 0.15, 0.25 + 0.5 * k), 1.0 + k)
