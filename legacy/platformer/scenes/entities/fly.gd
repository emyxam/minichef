class_name Fly
extends Area2D
## Mouche : vole en huit autour de son point de départ. Mortelle au contact,
## sauf si le chef la traverse en dash : elle est tranchée et le dash rechargé.

const TEXTURE := preload("res://assets/sprites/fly.svg")
const RANGE := Vector2(26, 8)

var _origin := Vector2.ZERO
var _time := 0.0
var _dead := false
var _sprite := Sprite2D.new()


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitorable = false
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 6.0
	shape.shape = circle
	add_child(shape)
	add_child(Art.setup(_sprite, TEXTURE, 2))
	_origin = position
	_time = position.x / 30.0


func _physics_process(delta: float) -> void:
	if _dead:
		return
	_time += delta
	var prev := position
	position = _origin + Vector2(sin(_time * 1.4) * RANGE.x, sin(_time * 2.8) * RANGE.y)
	_sprite.flip_h = position.x < prev.x
	_sprite.frame = int(_time * 20.0) % 2
	for body in get_overlapping_bodies():
		var player := body as Player
		if player == null or player.dead:
			continue
		if player.is_dashing():
			_slice(player)
		else:
			player.die()


func _slice(player: Player) -> void:
	_dead = true
	set_deferred("monitoring", false)
	player.bounce()
	Fx.burst(get_parent(), global_position, Fx.Kind.STAR, 8)
	Fx.float_text(get_parent(), global_position, "Tchac !", Color(0.56, 0.95, 0.87))
	var tween := create_tween().set_parallel()
	tween.tween_property(_sprite, "rotation", 3.0, 0.4)
	tween.tween_property(self, "position:y", position.y + 30.0, 0.4).set_ease(Tween.EASE_IN)
	tween.tween_property(_sprite, "modulate:a", 0.0, 0.4)
	tween.chain().tween_callback(queue_free)
