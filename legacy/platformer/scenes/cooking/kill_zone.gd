class_name KillZone
extends Area2D
## Zone mortelle pour le chef (râpe, caramel liquide, flamme…).
## Vérifiée à chaque image : une flamme qui s'allume sous le chef le touche aussi.

var active := true


func _init() -> void:
	collision_layer = 0
	collision_mask = 2
	monitorable = false


static func make(size: Vector2, offset: Vector2 = Vector2.ZERO) -> KillZone:
	var zone := KillZone.new()
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	shape.position = offset
	zone.add_child(shape)
	return zone


func _physics_process(_delta: float) -> void:
	if not active:
		return
	for body in get_overlapping_bodies():
		var player := body as Player
		if player and not player.dead:
			player.die()
