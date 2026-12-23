class_name CaramelCell
extends StaticBody2D
## Caramel : liquide brûlant (mortel, traversable) puis il durcit à `set_at`
## et devient un sol. Origine = centre de la case.

const TEXTURE := preload("res://assets/sprites/caramel.svg")

var set_at := 0.5
var surface := true  ## case du dessus (avec vagues)
var _hard := false
var _time := 0.0
var _sprite := Sprite2D.new()
var _shape := CollisionShape2D.new()
var _kill: KillZone


func _ready() -> void:
	add_to_group("cooking")
	Art.setup(_sprite, TEXTURE, 5)
	_sprite.frame = 0 if surface else 2
	add_child(_sprite)
	var rect := RectangleShape2D.new()
	rect.size = Vector2(16, 16)
	_shape.shape = rect
	_shape.disabled = true
	add_child(_shape)
	_kill = KillZone.make(Vector2(16, 10), Vector2(0, 3))
	add_child(_kill)
	_time = position.x / 40.0


func _process(delta: float) -> void:
	if _hard or not surface:
		return
	_time += delta
	_sprite.frame = int(_time * 3.0) % 2


func set_heat(heat: float) -> void:
	if _hard:
		return
	# Le caramel fonce à l'approche du durcissement.
	var k := clampf((heat - (set_at - 0.1)) / 0.1, 0.0, 1.0)
	_sprite.modulate = Color.WHITE.lerp(Color(0.8, 0.65, 0.6), k)
	if heat >= set_at:
		_harden()


func _harden() -> void:
	_hard = true
	_kill.active = false
	_shape.set_deferred("disabled", false)
	_sprite.frame = 3 if surface else 4
	_sprite.modulate = Color(1.6, 1.6, 1.6)
	create_tween().tween_property(_sprite, "modulate", Color.WHITE, 0.4)
	if surface:
		Fx.burst(get_parent(), global_position + Vector2(0, -8), Fx.Kind.STEAM, 4)


func is_hard() -> bool:
	return _hard
