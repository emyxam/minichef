class_name Player
extends CharacterBody2D
## Le chef miniature. Origine du nœud = sous les pieds.
##
## Mouvement nerveux et précis : course rapide, saut à hauteur variable (coyote
## time + tampon de saut), DASH dans 8 directions, glissade et saut contre les
## murs. Un seul contact avec un danger = mort immédiate et réapparition au
## dernier drapeau (le niveau gère la réapparition ; la cuisson, elle, continue).
## Le foulard est turquoise quand un dash est disponible, gris sinon.

signal died

const RUN_SPEED := 110.0
const ACCEL_GROUND := 1400.0
const ACCEL_AIR := 1000.0
const FRICTION := 1700.0
const JUMP_HEIGHT := 50.0        ## px (un peu plus de 3 cases)
const TIME_TO_APEX := 0.32       ## s
const FALL_GRAVITY_MULT := 1.7
const MAX_FALL_SPEED := 280.0
const JUMP_CUT := 0.4            ## vitesse conservée si on relâche le saut
const COYOTE_TIME := 0.1
const JUMP_BUFFER_TIME := 0.12
const WALL_SLIDE_SPEED := 55.0
const WALL_JUMP_PUSH := 135.0
const WALL_JUMP_LOCK := 0.14     ## s pendant lesquelles la direction est imposée
const WALL_COYOTE := 0.08
const DASH_SPEED := 270.0
const DASH_TIME := 0.14
const DASH_FREEZE := 0.045       ## micro-arrêt au départ du dash
const DASH_END_KEEP := 0.55      ## part de la vitesse conservée à la fin du dash
const DASH_REFILL_DELAY := 0.06  ## évite de recharger dès la première image d'un dash au sol
const BOUNCE_SPEED := 230.0
const DROP_THROUGH_TIME := 0.25
const PLANKS_LAYER := 5
const SHIELD_TIME := 1.0         ## s d'invulnérabilité après une « seconde chance »

## Index des images dans chef.svg (ligne 0 = dash prêt, ligne 1 = dash utilisé)
const IDLE_FRAMES: Array[int] = [0, 0, 0, 1, 1, 1, 0, 0, 2, 0, 1, 1]
const RUN_FIRST := 3
const RUN_COUNT := 6
const FRAME_JUMP := 9
const FRAME_FALL := 10
const FRAME_DASH := 11
const FRAME_WALL := 12
const DASH_COLOR := Color(0.21, 0.77, 0.69, 0.7)

var gravity := 2.0 * JUMP_HEIGHT / (TIME_TO_APEX * TIME_TO_APEX)
var jump_velocity := -2.0 * JUMP_HEIGHT / TIME_TO_APEX

var facing := 1
var dead := false
var dashes := 1
var has_moved := false            ## vrai dès la première action du joueur
var _coyote := 0.0
var _jump_buffer := 0.0
var _wall_coyote := 0.0
var _wall_normal := 0.0
var _wall_lock := 0.0
var _dash_timer := 0.0
var _dash_dir := Vector2.ZERO
var _dash_since := 1.0
var _ghost_timer := 0.0
var _drop_timer := 0.0
var _anim_time := 0.0
var _dust_timer := 0.0
var _shake := 0.0
var _shake_strength := 0.0
var _was_on_floor := true
var _wall_sliding := false
var _launched := false            ## propulsé par une gelée : pas de saut « coupé »
var _shield_used := false         ## seconde chance déjà utilisée pour cette vie
var _invulnerable := 0.0

@onready var sprite: Sprite2D = $Sprite
@onready var camera: Camera2D = $Camera


func _ready() -> void:
	add_to_group("player")
	dashes = GameState.max_dashes()


func _physics_process(delta: float) -> void:
	if dead:
		return
	var input := Vector2(Input.get_axis("move_left", "move_right"), Input.get_axis("move_up", "move_down"))
	if not has_moved and (input != Vector2.ZERO or Input.is_action_pressed("jump") or Input.is_action_pressed("dash")):
		has_moved = true
	_tick_timers(delta)

	if Input.is_action_just_pressed("jump"):
		_jump_buffer = JUMP_BUFFER_TIME
	if Input.is_action_just_pressed("dash") and dashes > 0:
		_start_dash(input)

	if _dash_timer > 0.0:
		_update_dash(delta)
	else:
		_apply_gravity(delta)
		_handle_horizontal(input.x, delta)
		_handle_wall(input.x)
		_handle_drop_through()
		_handle_jump()
	move_and_slide()

	if is_on_floor() and _dash_timer <= 0.0 and _dash_since > DASH_REFILL_DELAY:
		dashes = GameState.max_dashes()
	_update_visuals(delta)


func _process(delta: float) -> void:
	if _shake > 0.0:
		_shake = maxf(_shake - delta, 0.0)
		camera.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake_strength * (_shake / 0.2)
	else:
		camera.offset = Vector2.ZERO


func _tick_timers(delta: float) -> void:
	if is_on_floor():
		_coyote = COYOTE_TIME
	else:
		_coyote = maxf(_coyote - delta, 0.0)
	_jump_buffer = maxf(_jump_buffer - delta, 0.0)
	_wall_coyote = maxf(_wall_coyote - delta, 0.0)
	_wall_lock = maxf(_wall_lock - delta, 0.0)
	_dash_since += delta
	if _invulnerable > 0.0:
		_invulnerable = maxf(_invulnerable - delta, 0.0)
		sprite.modulate.a = 0.4 if int(_invulnerable * 16.0) % 2 == 0 else 1.0
		if _invulnerable == 0.0:
			sprite.modulate.a = 1.0
	if _launched and velocity.y >= 0.0:
		_launched = false
	if _drop_timer > 0.0:
		_drop_timer -= delta
		if _drop_timer <= 0.0:
			set_collision_mask_value(PLANKS_LAYER, true)


func _apply_gravity(delta: float) -> void:
	if is_on_floor():
		return
	var mult := FALL_GRAVITY_MULT if velocity.y > 0.0 else 1.0
	var max_fall := WALL_SLIDE_SPEED if _wall_sliding else MAX_FALL_SPEED
	velocity.y = minf(velocity.y + gravity * mult * delta, max_fall)


func _handle_horizontal(dir: float, delta: float) -> void:
	if _wall_lock > 0.0:
		return
	var accel := ACCEL_GROUND if is_on_floor() else ACCEL_AIR
	if is_zero_approx(dir) and is_on_floor():
		accel = FRICTION
	# Après un dash, on garde l'élan au-delà de la vitesse de course tant qu'on pousse dans le même sens.
	if absf(velocity.x) > RUN_SPEED and signf(velocity.x) == signf(dir) and not is_on_floor():
		accel *= 0.25
	velocity.x = move_toward(velocity.x, dir * RUN_SPEED, accel * delta)
	if not is_zero_approx(dir):
		facing = 1 if dir > 0.0 else -1


## Détection de mur par test de déplacement (marche même sans pousser).
func _wall_side() -> int:
	if test_move(global_transform, Vector2(2, 0)):
		return 1
	if test_move(global_transform, Vector2(-2, 0)):
		return -1
	return 0


func _handle_wall(dir: float) -> void:
	_wall_sliding = false
	if is_on_floor():
		return
	var side := _wall_side()
	if side != 0:
		_wall_coyote = WALL_COYOTE
		_wall_normal = -side
		# Glissade : on pousse vers le mur en tombant.
		if signf(dir) == side and velocity.y > 0.0:
			_wall_sliding = true
			facing = side


func _handle_drop_through() -> void:
	if Input.is_action_just_pressed("move_down") and is_on_floor():
		set_collision_mask_value(PLANKS_LAYER, false)
		_drop_timer = DROP_THROUGH_TIME
		_coyote = 0.0
		velocity.y = 40.0


func _handle_jump() -> void:
	if _jump_buffer > 0.0:
		if _coyote > 0.0:
			velocity.y = jump_velocity
			_jump_buffer = 0.0
			_coyote = 0.0
			_squash(Vector2(0.75, 1.25))
			Fx.burst(get_parent(), global_position, Fx.Kind.DUST, 5)
		elif _wall_coyote > 0.0:
			velocity = Vector2(_wall_normal * WALL_JUMP_PUSH, jump_velocity * 0.95)
			facing = int(_wall_normal)
			_wall_lock = WALL_JUMP_LOCK
			_jump_buffer = 0.0
			_wall_coyote = 0.0
			_squash(Vector2(0.8, 1.2))
			Fx.burst(get_parent(), global_position + Vector2(-_wall_normal * 5, -8), Fx.Kind.DUST, 5)
	if Input.is_action_just_released("jump") and velocity.y < 0.0 and _wall_lock <= 0.0 and not _launched:
		velocity.y *= JUMP_CUT


# -------------------------------------------------------------------- Dash
func _start_dash(input: Vector2) -> void:
	var dir := Vector2(signf(input.x), signf(input.y))
	if dir == Vector2.ZERO:
		dir = Vector2(facing, 0)
	_dash_dir = dir.normalized()
	if not is_zero_approx(dir.x):
		facing = int(dir.x)
	dashes -= 1
	_dash_timer = DASH_TIME
	_dash_since = 0.0
	_ghost_timer = 0.0
	_wall_lock = 0.0
	velocity = _dash_dir * DASH_SPEED
	shake(1.2)
	Fx.burst(get_parent(), global_position + Vector2(0, -9), Fx.Kind.DASH, 10)
	Fx.hitstop(get_tree(), DASH_FREEZE)


func _update_dash(delta: float) -> void:
	_dash_timer -= delta
	velocity = _dash_dir * DASH_SPEED
	_ghost_timer -= delta
	if _ghost_timer <= 0.0:
		_ghost_timer = 0.025
		Fx.afterimage(get_parent(), sprite, DASH_COLOR)
	# Saut pendant un dash au sol : on garde l'élan horizontal (technique avancée).
	if _jump_buffer > 0.0 and is_on_floor():
		_dash_timer = 0.0
		_jump_buffer = 0.0
		velocity = Vector2(_dash_dir.x * DASH_SPEED * 0.9, jump_velocity * 0.85)
		_squash(Vector2(0.75, 1.25))
		return
	if _dash_timer <= 0.0:
		velocity *= DASH_END_KEEP
		if velocity.y < 0.0:
			velocity.y *= 0.6


func is_dashing() -> bool:
	return _dash_timer > 0.0


## Recharge le dash (gros sel). Renvoie vrai si quelque chose a été rechargé.
func refill_dash() -> bool:
	if dashes >= GameState.max_dashes():
		return false
	dashes = GameState.max_dashes()
	return true


## Rebond après avoir tranché une mouche : dash rechargé.
func bounce() -> void:
	_dash_timer = 0.0
	velocity.y = -BOUNCE_SPEED
	dashes = GameState.max_dashes()
	_squash(Vector2(1.25, 0.75))
	shake(1.5)
	Fx.hitstop(get_tree())


## Propulsion verticale (gelée) : dash rechargé, impossible de « couper » l'élan.
func launch(speed: float) -> void:
	_dash_timer = 0.0
	_coyote = 0.0
	_jump_buffer = 0.0
	velocity.y = -speed
	_launched = true
	dashes = GameState.max_dashes()
	_squash(Vector2(0.65, 1.4))
	Fx.burst(get_parent(), global_position, Fx.Kind.DUST, 6)


func shake(strength: float = 2.0) -> void:
	_shake = 0.2
	_shake_strength = strength


# --------------------------------------------------------- Mort / reprise
## `force` : mort inévitable (chute hors du niveau), sans seconde chance.
func die(force: bool = false) -> void:
	if dead:
		return
	if not force and _invulnerable > 0.0:
		return
	if not force and GameState.has_upgrade("second_chance") and not _shield_used:
		_shield_used = true
		_invulnerable = SHIELD_TIME
		_dash_timer = 0.0
		velocity = Vector2(-facing * 60.0, -BOUNCE_SPEED * 0.8)
		dashes = GameState.max_dashes()
		shake(2.0)
		Fx.burst(get_parent(), global_position + Vector2(0, -10), Fx.Kind.SPARKLE, 12)
		Fx.float_text(get_parent(), global_position + Vector2(-8, -16), "Sauvé !", Color(1.0, 0.86, 0.35))
		return
	dead = true
	_dash_timer = 0.0
	velocity = Vector2.ZERO
	sprite.visible = false
	shake(3.0)
	Fx.burst(get_parent(), global_position + Vector2(0, -10), Fx.Kind.FLOUR, 16)
	Fx.burst(get_parent(), global_position + Vector2(0, -10), Fx.Kind.STAR, 5)
	died.emit()


func respawn(pos: Vector2) -> void:
	global_position = pos
	velocity = Vector2.ZERO
	dead = false
	dashes = GameState.max_dashes()
	_wall_lock = 0.0
	_jump_buffer = 0.0
	_launched = false
	_shield_used = false
	_invulnerable = 0.0
	sprite.modulate.a = 1.0
	sprite.visible = true
	set_collision_mask_value(PLANKS_LAYER, true)
	camera.reset_smoothing()
	_squash(Vector2(1.4, 0.6))
	Fx.burst(get_parent(), global_position + Vector2(0, -10), Fx.Kind.DASH, 8)


# ---------------------------------------------------------------- Visuels
func _update_visuals(delta: float) -> void:
	_anim_time += delta
	sprite.flip_h = facing < 0

	var on_floor := is_on_floor()
	if on_floor and not _was_on_floor:
		_squash(Vector2(1.25, 0.75))
		Fx.burst(get_parent(), global_position, Fx.Kind.DUST, 6)
	_was_on_floor = on_floor

	var running := on_floor and absf(velocity.x) > 10.0
	if running:
		_dust_timer -= delta
		if _dust_timer <= 0.0:
			_dust_timer = 0.18
			Fx.burst(get_parent(), global_position - Vector2(4 * facing, 0), Fx.Kind.DUST, 2)

	var frame: int
	if _dash_timer > 0.0:
		frame = FRAME_DASH if not is_zero_approx(_dash_dir.x) else (FRAME_JUMP if _dash_dir.y < 0.0 else FRAME_FALL)
	elif _wall_sliding:
		frame = FRAME_WALL
	elif not on_floor:
		frame = FRAME_JUMP if velocity.y < 0.0 else FRAME_FALL
	elif running:
		frame = RUN_FIRST + int(_anim_time * 16.0) % RUN_COUNT
	else:
		frame = IDLE_FRAMES[int(_anim_time * 5.0) % IDLE_FRAMES.size()]
	sprite.frame_coords = Vector2i(frame, 0 if dashes > 0 else 1)


func _squash(target: Vector2) -> void:
	sprite.scale = target * Art.DOWN
	var tween := create_tween()
	tween.tween_property(sprite, "scale", Art.DOWN, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
