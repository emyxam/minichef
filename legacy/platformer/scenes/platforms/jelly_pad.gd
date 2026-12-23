class_name JellyPad
extends StaticBody2D
## Gelée rebondissante : en retombant dessus, le chef est propulsé très haut
## (environ 9 cases) et son dash est rechargé. Origine = centre de la case.

const TEXTURE := preload("res://assets/sprites/jelly.svg")
const LAUNCH_SPEED := 535.0

var _sprite := Sprite2D.new()
var _sensor := Area2D.new()
var _cooldown := 0.0


func _ready() -> void:
	add_child(Art.setup(_sprite, TEXTURE, 2))
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(16, 12)
	shape.shape = rect
	shape.position = Vector2(0, 2)
	add_child(shape)
	_sensor.collision_layer = 0
	_sensor.collision_mask = 2
	_sensor.monitorable = false
	var sense := CollisionShape2D.new()
	var srect := RectangleShape2D.new()
	srect.size = Vector2(16, 4)
	sense.shape = srect
	sense.position = Vector2(0, -5)
	_sensor.add_child(sense)
	add_child(_sensor)


func _physics_process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)
	if _cooldown > 0.0:
		return
	for body in _sensor.get_overlapping_bodies():
		var player := body as Player
		if player and not player.dead and player.velocity.y >= 0.0:
			player.launch(LAUNCH_SPEED)
			_cooldown = 0.2
			_sprite.frame = 1
			Fx.burst(get_parent(), global_position + Vector2(0, -6), Fx.Kind.SPARKLE, 6)
			var tween := create_tween()
			tween.tween_interval(0.12)
			tween.tween_callback(func() -> void: _sprite.frame = 0)
