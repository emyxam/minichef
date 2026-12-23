class_name ButterBlock
extends StaticBody2D
## Plaquette de beurre : solide, se ramollit (tremble) puis fond quand la chaleur
## atteint `melt_at`. Origine = centre de la case.

const TEXTURE := preload("res://assets/sprites/butter.svg")
const WARNING := 0.06  ## chaleur avant la fonte où le beurre commence à trembler

var melt_at := 0.35
var _state := 0  ## 0 ferme, 1 ramolli, 2 fondu
var _sprite := Sprite2D.new()
var _shape := CollisionShape2D.new()


func _ready() -> void:
	add_to_group("cooking")
	add_child(Art.setup(_sprite, TEXTURE, 3))
	var rect := RectangleShape2D.new()
	rect.size = Vector2(16, 16)
	_shape.shape = rect
	add_child(_shape)


func set_heat(heat: float) -> void:
	if _state == 2:
		return
	if heat >= melt_at:
		_melt()
	elif heat >= melt_at - WARNING:
		_state = 1
		_sprite.frame = 1
		_sprite.position.x = randf_range(-1.0, 1.0)


func _melt() -> void:
	_state = 2
	_sprite.frame = 2
	_sprite.position.x = 0
	_shape.set_deferred("disabled", true)
	Fx.burst(get_parent(), global_position + Vector2(0, 4), Fx.Kind.DRIP, 6)
	var tween := create_tween()
	tween.tween_property(_sprite, "position:y", 8.0, 0.5)
	tween.parallel().tween_property(_sprite, "modulate:a", 0.0, 0.5)


func is_melted() -> bool:
	return _state == 2
