extends Node2D
## Panneau tutoriel : un écriteau planté dans le sol, dont la bulle
## apparaît quand le chef s'approche. Définir `text` avant l'ajout à l'arbre.

const SHOW_DISTANCE := Vector2(64, 56)

var text := ""

var _bubble: PanelContainer
var _player: Node2D


func _ready() -> void:
	z_index = 5
	var tex := Art.region(load("res://assets/sprites/decor.svg"), Rect2(7 * 16, 0, 16, 16))
	add_child(Art.setup(Sprite2D.new(), tex, 1, 1, Vector2(0, -8)))

	_bubble = PanelContainer.new()
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bubble.add_child(label)
	add_child(_bubble)
	_bubble.reset_size()
	_bubble.position = Vector2(-roundf(_bubble.size.x / 2.0), -26.0 - _bubble.size.y)
	_bubble.modulate.a = 0.0


func _process(delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group("player") as Node2D
		return
	var d := (_player.global_position - global_position).abs()
	var visible_target := d.x < SHOW_DISTANCE.x and d.y < SHOW_DISTANCE.y
	_bubble.modulate.a = move_toward(_bubble.modulate.a, 1.0 if visible_target else 0.0, delta * 6.0)
