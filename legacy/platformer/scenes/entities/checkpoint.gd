class_name Checkpoint
extends Area2D
## Cure-dent drapeau : point de reprise. Origine = sous le pied du cure-dent.

signal activated(pos: Vector2)

const TEXTURE := preload("res://assets/sprites/flag.svg")

var _done := false
var _sprite := Sprite2D.new()


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitorable = false
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(14, 28)
	shape.shape = rect
	shape.position = Vector2(0, -14)
	add_child(shape)
	add_child(Art.setup(_sprite, TEXTURE, 2, 1, Vector2(0, -12)))
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if _done or not body is Player:
		return
	_done = true
	_sprite.frame = 1
	Fx.burst(get_parent(), global_position + Vector2(4, -20), Fx.Kind.SPARKLE, 8)
	Fx.float_text(get_parent(), global_position + Vector2(0, -12), "Reprise !", Color(0.56, 0.95, 0.87))
	activated.emit(global_position)
