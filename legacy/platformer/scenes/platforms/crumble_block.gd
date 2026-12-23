class_name CrumbleBlock
extends StaticBody2D
## Biscuit friable : tient une fraction de seconde sous le chef, se fissure puis
## part en miettes. Il se reforme quelques secondes plus tard.
## Origine = centre de la case.

const TEXTURE := preload("res://assets/sprites/biscuit.svg")
const HOLD := 0.4     ## s avant de céder
const REFORM := 2.8   ## s avant de se reformer

var _state := 0  ## 0 intact, 1 fissuré, 2 en miettes
var _timer := 0.0
var _sprite := Sprite2D.new()
var _shape := CollisionShape2D.new()
var _sensor := Area2D.new()


func _ready() -> void:
	add_child(Art.setup(_sprite, TEXTURE, 3))
	var rect := RectangleShape2D.new()
	rect.size = Vector2(16, 10)
	_shape.shape = rect
	_shape.position = Vector2(0, -3)
	add_child(_shape)
	# Capteur juste au-dessus : détecte le chef posé dessus.
	_sensor.collision_layer = 0
	_sensor.collision_mask = 2
	_sensor.monitorable = false
	var sense := CollisionShape2D.new()
	var srect := RectangleShape2D.new()
	srect.size = Vector2(18, 4)
	sense.shape = srect
	sense.position = Vector2(0, -9)
	_sensor.add_child(sense)
	add_child(_sensor)


func _physics_process(delta: float) -> void:
	match _state:
		0:
			for body in _sensor.get_overlapping_bodies():
				var player := body as Player
				if player and player.is_on_floor():
					_state = 1
					_timer = HOLD
					_sprite.frame = 1
					Fx.burst(get_parent(), global_position + Vector2(0, -6), Fx.Kind.DUST, 4)
		1:
			_timer -= delta
			_sprite.position.x = randf_range(-0.8, 0.8)
			if _timer <= 0.0:
				_break()
		2:
			_timer -= delta
			if _timer <= 0.0 and _sensor.get_overlapping_bodies().is_empty() and not _player_inside():
				_reform()


func _break() -> void:
	_state = 2
	_timer = REFORM
	_sprite.position = Vector2.ZERO
	_sprite.frame = 2
	_shape.set_deferred("disabled", true)
	Fx.burst(get_parent(), global_position, Fx.Kind.FLOUR, 8)
	var tween := create_tween().set_parallel()
	tween.tween_property(_sprite, "position:y", 10.0, 0.35).set_ease(Tween.EASE_IN)
	tween.tween_property(_sprite, "modulate:a", 0.0, 0.35)


func _reform() -> void:
	_state = 0
	_sprite.frame = 0
	_sprite.position = Vector2.ZERO
	_shape.set_deferred("disabled", false)
	create_tween().tween_property(_sprite, "modulate:a", 1.0, 0.25)


func _player_inside() -> bool:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	return player != null and absf(player.global_position.x - global_position.x) < 13.0 \
		and player.global_position.y > global_position.y - 8.0 and player.global_position.y < global_position.y + 26.0
