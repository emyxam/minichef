class_name Plate
extends Area2D
## Assiette sous cloche : fin du niveau. La cloche se lève quand le chef arrive.

signal reached

const TEXTURE := preload("res://assets/sprites/plate.svg")

var _done := false
var _sprite := Sprite2D.new()


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitorable = false
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(24, 20)
	shape.shape = rect
	shape.position = Vector2(0, -10)
	add_child(shape)
	add_child(Art.setup(_sprite, TEXTURE, 2, 1, Vector2(0, -20)))
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if _done or not body is Player or (body as Player).dead:
		return
	_done = true
	_sprite.frame = 1
	Fx.burst(get_parent(), global_position + Vector2(0, -20), Fx.Kind.STAR, 12)
	Fx.burst(get_parent(), global_position + Vector2(0, -8), Fx.Kind.STEAM, 6)
	reached.emit()
