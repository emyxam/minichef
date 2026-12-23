class_name SaltCrystal
extends Area2D
## Gros sel : recharge le dash en plein vol, puis réapparaît après un délai.

const TEXTURE := preload("res://assets/sprites/salt.svg")
const RESPAWN_TIME := 2.5

var _cooldown := 0.0
var _time := 0.0
var _sprite := Sprite2D.new()


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitorable = false
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 7.0
	shape.shape = circle
	add_child(shape)
	add_child(Art.setup(_sprite, TEXTURE, 2))
	_time = position.x / 20.0


func _physics_process(delta: float) -> void:
	_time += delta
	_sprite.position.y = sin(_time * 3.0) * 2.0
	if _cooldown > 0.0:
		_cooldown -= delta
		if _cooldown <= 0.0:
			_sprite.frame = 0
			Fx.burst(get_parent(), global_position, Fx.Kind.SPARKLE, 4)
		return
	for body in get_overlapping_bodies():
		var player := body as Player
		if player and not player.dead and player.refill_dash():
			_cooldown = RESPAWN_TIME
			_sprite.frame = 1
			Fx.burst(get_parent(), global_position, Fx.Kind.DASH, 10)
			Fx.hitstop(get_tree(), 0.03)
