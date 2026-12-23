class_name DoughPlatform
extends AnimatableBody2D
## Pâte qui lève : plateforme de `width` cases qui monte de `rise_px` entre les
## chaleurs `start` et `end`, en transportant le chef. Le corps de la pâte
## s'étire vers le bas, jusqu'à sa position de départ seulement (rien ne dépasse
## sous le sol, même au-dessus d'un trou). Origine = coin haut gauche.

const TEXTURE := preload("res://assets/sprites/dough.svg")

var width := 3
var rise_px := 64.0
var start := 0.15
var end := 0.55
var _base_y := 0.0
var _rect := RectangleShape2D.new()
var _shape := CollisionShape2D.new()
var _rows: Array[Array] = []  ## sprites du corps, ligne par ligne


func _ready() -> void:
	add_to_group("cooking")
	z_index = -1
	_base_y = position.y
	var rows := int(ceil(rise_px / 16.0)) + 1
	for y in rows:
		var line: Array = []
		for x in width:
			var s := Art.setup(Sprite2D.new(), TEXTURE, 2)
			s.frame = 0 if y == 0 else 1
			s.centered = false
			s.position = Vector2(x * 16, y * 16)
			add_child(s)
			line.append(s)
		_rows.append(line)
	_shape.shape = _rect
	add_child(_shape)
	_apply(0.0)


func set_heat(heat: float) -> void:
	var t := smoothstep(start, end, heat)
	_apply(t * rise_px)


func _apply(rise: float) -> void:
	position.y = _base_y - rise
	# Le dessus visible de la croûte est 3 px sous le haut de la case.
	_rect.size = Vector2(width * 16, 13 + rise)
	_shape.position = Vector2(width * 8, 3.0 + (13 + rise) / 2.0)
	for y in _rows.size():
		for s: Sprite2D in _rows[y]:
			s.visible = y * 16 < rise + 16.0


func current_rise() -> float:
	return _base_y - position.y
