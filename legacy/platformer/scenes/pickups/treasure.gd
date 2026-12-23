class_name Treasure
extends Area2D
## Trésor d'un niveau : l'ingrédient RARE (un par niveau) ou une CUILLÈRE D'OR
## (secret). Origine = centre de la case.

enum Kind { RARE, SPOON }

const RARE_TEXTURE := preload("res://assets/sprites/rare.svg")
const SPOON_TEXTURE := preload("res://assets/sprites/spoon.svg")

var kind := Kind.SPOON
var rare_id := ""
var spoon_index := 0

var _collected := false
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
	if kind == Kind.RARE:
		Art.setup(_sprite, RARE_TEXTURE, 4)
		_sprite.frame = Catalog.INGREDIENTS[rare_id]["frame"]
	else:
		Art.setup(_sprite, SPOON_TEXTURE, 2)
	add_child(_sprite)
	_time = position.x / 25.0
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_time += delta
	if _collected:
		return
	_sprite.position.y = sin(_time * 2.4) * 1.6
	if kind == Kind.SPOON:
		_sprite.frame = int(_time * 2.5) % 2
	elif int(_time * 10.0) % 25 == 0:
		Fx.burst(get_parent(), global_position + Vector2(randf_range(-6, 6), randf_range(-6, 4)), Fx.Kind.SPARKLE, 1)


func _on_body_entered(body: Node2D) -> void:
	if _collected or not body is Player or (body as Player).dead:
		return
	_collected = true
	set_deferred("monitoring", false)
	var text := ""
	var color := Color(1.0, 0.86, 0.35)
	if kind == Kind.RARE:
		GameState.pick_rare()
		text = "%s !" % Catalog.INGREDIENTS[rare_id]["name"]
		Fx.hitstop(get_tree(), 0.08)
		(body as Player).shake(1.5)
	else:
		GameState.pick_spoon(spoon_index)
		text = "Cuillère d'or !"
	Fx.burst(get_parent(), global_position, Fx.Kind.STAR, 10)
	Fx.burst(get_parent(), global_position, Fx.Kind.SPARKLE, 12)
	Fx.float_text(get_parent(), global_position + Vector2(-14, -4), text, color)
	var tween := create_tween().set_parallel()
	tween.tween_property(_sprite, "position:y", _sprite.position.y - 18.0, 0.4).set_ease(Tween.EASE_OUT)
	tween.tween_property(_sprite, "scale", Art.DOWN * 1.8, 0.4)
	tween.tween_property(_sprite, "modulate:a", 0.0, 0.4).set_delay(0.15)
	tween.chain().tween_callback(queue_free)
