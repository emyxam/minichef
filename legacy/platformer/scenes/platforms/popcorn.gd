class_name Popcorn
extends StaticBody2D
## Grain de maïs : rien qu'un grain au départ, il ÉCLATE quand la cuisson
## atteint `pop_at` et devient un nuage moelleux sur lequel on peut se poser
## (traversable par-dessous). Origine = centre de la case.

const TEXTURE := preload("res://assets/sprites/popcorn.svg")

var pop_at := 0.3
var _popped := false
var _sprite := Sprite2D.new()
var _shape := CollisionShape2D.new()


func _ready() -> void:
	add_to_group("cooking")
	collision_layer = 1 << 4  # calque « planks »
	collision_mask = 0
	add_child(Art.setup(_sprite, TEXTURE, 2))
	var rect := RectangleShape2D.new()
	rect.size = Vector2(16, 6)
	_shape.shape = rect
	_shape.position = Vector2(0, -4)
	_shape.one_way_collision = true
	_shape.one_way_collision_margin = 4.0
	_shape.disabled = true
	add_child(_shape)


func set_heat(heat: float) -> void:
	if _popped:
		return
	if heat >= pop_at - 0.03:
		_sprite.position = Vector2(randf_range(-0.7, 0.7), randf_range(-0.5, 0.5))
	if heat >= pop_at:
		_pop()


func _pop() -> void:
	_popped = true
	_sprite.position = Vector2.ZERO
	_sprite.frame = 1
	_shape.set_deferred("disabled", false)
	_sprite.scale = Art.DOWN * 0.4
	create_tween().tween_property(_sprite, "scale", Art.DOWN, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Fx.burst(get_parent(), global_position, Fx.Kind.FLOUR, 6)


func is_popped() -> bool:
	return _popped
