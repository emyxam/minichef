class_name Player
extends CharacterBody2D
## Le chef : déplacement 8 directions, visée à la souris (ou stick droit),
## tir automatique tant que le bouton est enfoncé, glissade d'esquive
## (invincible pendant la glissade).
## La position du nœud est celle des pieds.

const SPEED := 92.0
const ACCEL := 1300.0
const DODGE_BUFFER := 0.15    ## appui de glissade mémorisé pendant ce délai (s)
const ROLL_TIME := 0.34
const ROLL_SPEED := 235.0
const ROLL_SAFE := 0.06       ## fin de glissade non protégée (s)
const ROLL_COOLDOWN := 0.42
const HURT_INVULN := 1.25
const HIT_RADIUS := 3.5       ## petite zone de touche, au centre du corps
const MUZZLE := 18.0

signal died

var alive := true
var aim := Vector2.RIGHT
var rolling := false
var weapon_id := ""
var bot_aim := Vector2.ZERO   ## visée imposée (robot de test) ; ZERO = joueur humain

var _roll_t := 0.0
var _roll_dir := Vector2.RIGHT
var _dodge_cd := 0.0
var _invuln := 0.0
var _cooldown := 0.0
var _anim_t := 0.0
var _use_mouse := true
var _last_mouse := Vector2.ZERO
var _knock := Vector2.ZERO
var _kick := 0.0
var _dodge_buffer := 0.0
var _spin := 0.0              ## montée en cadence (batteur), de 0 à 1

var body: Sprite2D
var hand: Node2D
var gun: Sprite2D
var _shadow: Sprite2D


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1 | 8
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 4.5
	shape.shape = circle
	shape.position = Vector2(0, -3)
	add_child(shape)
	_shadow = Spr.shadow(15)
	_shadow.position = Vector2(0, -0.5)
	_shadow.z_index = -2
	add_child(_shadow)
	hand = Node2D.new()
	hand.position = Vector2(0, -8)
	add_child(hand)
	gun = Spr.sprite("weapons", Spr.WEAPON_FRAMES, 1, Vector2(9, 0))
	hand.add_child(gun)
	body = Spr.sprite("chef", 4, 5, Vector2(0, -12))
	add_child(body)
	_refresh_weapon()
	Game.changed.connect(_refresh_weapon)


func center() -> Vector2:
	return global_position + Vector2(0, -8)


func muzzle() -> Vector2:
	return hand.global_position + aim * MUZZLE


func can_be_hit() -> bool:
	return alive and _invuln <= 0.0 and not (rolling and _roll_t > ROLL_SAFE)


func _refresh_weapon() -> void:
	weapon_id = Game.weapon()
	gun.frame = Defs.WEAPONS[weapon_id]["frame"]


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_use_mouse = true


func _physics_process(delta: float) -> void:
	if not alive:
		velocity = velocity.move_toward(Vector2.ZERO, ACCEL * delta)
		move_and_slide()
		return
	_dodge_cd -= delta
	_invuln -= delta
	_cooldown -= delta
	_dodge_buffer -= delta
	if Input.is_action_just_pressed("dodge"):
		_dodge_buffer = DODGE_BUFFER
	_update_aim()
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if rolling:
		_roll_t -= delta
		var k := clampf(_roll_t / ROLL_TIME, 0.0, 1.0)
		velocity = _roll_dir * ROLL_SPEED * (0.45 + 0.55 * k)
		if _roll_t <= 0.0:
			_end_roll()
	else:
		var target := input * SPEED * Game.stat("move")
		velocity = velocity.move_toward(target, ACCEL * delta)
		var firing := Input.is_action_pressed("fire")
		var spinup := float(Defs.WEAPONS[weapon_id].get("spinup", 0.0))
		_spin = clampf(_spin + delta / spinup, 0.0, 1.0) if firing and spinup > 0.0 else move_toward(_spin, 0.0, delta * 2.0)
		if _dodge_buffer > 0.0 and _dodge_cd <= 0.0:
			_dodge_buffer = 0.0
			_start_roll(input)
		elif firing and _cooldown <= 0.0:
			_shoot()
		_weapon_keys()
	velocity += _knock
	_knock = _knock.move_toward(Vector2.ZERO, 900.0 * delta)
	move_and_slide()
	_animate(delta, input)


func _weapon_keys() -> void:
	var changed := false
	if Input.is_action_just_pressed("swap"):
		changed = Game.weapons.size() > 1
		Game.swap_weapon(1)
	elif Input.is_action_just_pressed("swap_back"):
		changed = Game.weapons.size() > 1
		Game.swap_weapon(-1)
	else:
		for i in Defs.WEAPON_SLOTS:
			if Input.is_action_just_pressed("weapon_%d" % (i + 1)):
				changed = Game.select_weapon(i)
	if changed:
		_spin = 0.0
		_cooldown = maxf(_cooldown, 0.08)
		World.current.sfx("swap")


func _update_aim() -> void:
	if bot_aim != Vector2.ZERO:
		aim = bot_aim.normalized()
		return
	var stick := Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down")
	if stick.length() > 0.35:
		_use_mouse = false
		aim = stick.normalized()
		return
	if _use_mouse:
		var m := get_global_mouse_position()
		var d := m - hand.global_position
		if d.length() > 2.0:
			aim = d.normalized()
	else:
		var move := Input.get_vector("move_left", "move_right", "move_up", "move_down")
		if move.length() > 0.3 and not Input.is_action_pressed("fire"):
			aim = move.normalized()


func _shoot() -> void:
	var w: Dictionary = Defs.WEAPONS[weapon_id]
	var count: int = int(w["count"]) + int(Game.stat("shots"))
	var spread: float = deg_to_rad(float(w["spread"]) + 7.0 * (count - int(w["count"])))
	var base := aim.angle()
	var world := World.current
	var frame: int = w["bullet"]
	for i in count:
		var a := base
		if count > 1:
			a += lerpf(-spread / 2.0, spread / 2.0, float(i) / float(count - 1)) + randf_range(-0.04, 0.04)
		else:
			a += randf_range(-spread / 2.0, spread / 2.0)
		var speed: float = float(w["speed"]) * Game.stat("shot_speed") * randf_range(0.94, 1.06)
		var boomerang: bool = w.get("boomerang", false)
		Bullet.spawn(world.bullets, muzzle(), Vector2.from_angle(a) * speed, frame, {
			"from_player": true,
			"damage": float(w["dmg"]) * Game.damage_mult(),
			"life": float(w["life"]) * Game.stat("range"),
			"radius": float(w["radius"]) * Game.stat("size"),
			"pierce": int(w["pierce"]) + int(Game.stat("pierce")),
			"bounce": 0 if boomerang else int(w["bounce"]) + int(Game.stat("bounce")),
			"burn": float(w["burn"]) + Game.stat("burn"),
			"slow": float(w.get("slow", 0.0)) + Game.stat("slow"),
			"homing": float(w.get("homing", 0.0)) + Game.stat("homing"),
			"orient": w.get("orient", false),
			"explode": float(w.get("explode", 0.0)) * Game.stat("size"),
			"explode_dmg": float(w.get("explode_dmg", 0.0)) * Game.damage_mult(),
			"boomerang": boomerang,
			"spin": 18.0 if boomerang else 0.0,
		})
	var rate := float(w["rate"]) * Game.stat("rate")
	if w.has("spinup"):
		rate *= lerpf(0.3, 1.0, _spin)
	_cooldown = 1.0 / rate
	_kick = 2.5
	world.shake(float(w["shake"]))
	world.sfx(w.get("sfx", "shoot_pepper"))


func _start_roll(input: Vector2) -> void:
	rolling = true
	_roll_t = ROLL_TIME
	_roll_dir = input.normalized() if input.length() > 0.2 else aim
	hand.visible = false
	World.current.fx(global_position, Fx.Kind.DUST, 4)
	World.current.sfx("dodge")


func _end_roll() -> void:
	rolling = false
	hand.visible = true
	_dodge_cd = ROLL_COOLDOWN * Game.stat("dodge_cd")
	var n := int(Game.stat("popcorn"))
	if n > 0:
		for i in n:
			var a := TAU * i / n
			Bullet.spawn(World.current.bullets, center(), Vector2.from_angle(a) * 200.0, 1, {
				"from_player": true, "damage": 4.0 * Game.damage_mult(), "life": 0.35, "radius": 3.0})
		World.current.fx(center(), Fx.Kind.FLOUR, 8)


func hurt(amount: int, dir := Vector2.ZERO) -> void:
	if not can_be_hit():
		return
	_invuln = HURT_INVULN
	_knock = dir * 140.0
	var world := World.current
	world.shake(7.0)
	world.clear_enemy_bullets(center(), 46.0)
	world.sfx("hurt")
	World.current.fx(center(), Fx.Kind.STAR, 8)
	Fx.hitstop(get_tree(), 0.07)
	if Game.damage(amount):
		_die()


func _die() -> void:
	alive = false
	hand.visible = false
	body.frame = Spr.ChefRow.MISC * 4
	body.flip_h = false
	body.modulate = Color.WHITE
	died.emit()


func _animate(delta: float, input: Vector2) -> void:
	_kick = move_toward(_kick, 0.0, 30.0 * delta)
	var deg := rad_to_deg(aim.angle())
	var row := Spr.ChefRow.SIDE
	if deg < -45.0 and deg > -135.0:
		row = Spr.ChefRow.UP
	elif deg > 45.0 and deg < 135.0:
		row = Spr.ChefRow.DOWN
	if rolling:
		var p := 1.0 - _roll_t / ROLL_TIME
		body.frame = Spr.ChefRow.ROLL * 4 + clampi(int(p * 4.0), 0, 3)
		body.flip_h = _roll_dir.x < 0.0
	else:
		var moving := input.length() > 0.1
		_anim_t = _anim_t + delta * 9.0 if moving else 0.0
		body.frame = row * 4 + (int(_anim_t) % 4 if moving else 0)
		body.flip_h = row == Spr.ChefRow.SIDE and aim.x < 0.0
	# Arme : tourne vers la visée, passe derrière le chef quand il vise vers le haut.
	hand.rotation = aim.angle()
	gun.flip_v = aim.x < 0.0
	gun.position = Vector2(-_kick, 0)
	hand.position = Vector2(aim.x * 3.0, -8.0 + (1.0 if row == Spr.ChefRow.DOWN else 0.0))
	hand.z_index = -1 if row == Spr.ChefRow.UP else 0
	# Clignote pendant l'invincibilité après un coup.
	if _invuln > 0.0:
		body.modulate = Color(1, 0.55, 0.55, 0.35) if int(_invuln * 14.0) % 2 == 0 else Color.WHITE
	else:
		body.modulate = Color.WHITE
