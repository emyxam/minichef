class_name HeatGauge
extends Control
## Jauge de cuisson : barre arrondie en trois étapes (Cru, Saisi, Doré) ; au bout, c'est brûlé.
## Les deux petits repères blancs au-dessus marquent les seuils des notes (3 et 2 toques).

const STAGES := [
	{"name": "Cru", "until": 1.0 / 3.0, "color": Color("f6b88a")},
	{"name": "Saisi", "until": 2.0 / 3.0, "color": Color("f28c2c")},
	{"name": "Doré", "until": 1.0, "color": Color("e9b128")},
]
const BURNT_COLOR := Color("3b2430")
const INK := Color("3b2430")
const TRACK := Color("6b4a52")

var heat := 0.0:
	set(value):
		heat = value
		queue_redraw()


func _init() -> void:
	custom_minimum_size = Vector2(72, 8)


static func stage_name(h: float) -> String:
	if h >= 1.0:
		return "Brûlé !"
	for stage: Dictionary in STAGES:
		if h < stage["until"]:
			return stage["name"]
	return "Brûlé !"


static func stage_color(h: float) -> Color:
	for stage: Dictionary in STAGES:
		if h < stage["until"]:
			return stage["color"]
	return BURNT_COLOR


func _pill(rect: Rect2, color: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(int(ceil(rect.size.y / 2.0)))
	sb.anti_aliasing_size = 0.3
	draw_style_box(sb, rect)


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	_pill(r, INK)
	var inner := r.grow(-1)
	_pill(inner, TRACK)
	var fill := inner.size.x * clampf(heat, 0.0, 1.0)
	if fill > 0.0:
		var bar := Rect2(inner.position, Vector2(maxf(fill, inner.size.y), inner.size.y))
		var color := stage_color(heat)
		_pill(bar, color)
		# Reflet en haut de la barre.
		_pill(Rect2(bar.position + Vector2(1.5, 0.6), Vector2(maxf(bar.size.x - 3.0, 1.0), bar.size.y * 0.32)),
				Color(1, 1, 1, 0.35))
	for t in [1.0 / 3.0, 2.0 / 3.0]:
		var x: float = inner.position.x + inner.size.x * t
		draw_line(Vector2(x, inner.position.y + 0.5), Vector2(x, inner.end.y - 0.5), Color(INK, 0.55), 0.5, true)
	for t: float in GameState.STAR_THRESHOLDS:
		var x := inner.position.x + inner.size.x * t
		draw_colored_polygon(PackedVector2Array([Vector2(x - 1.6, -2.6), Vector2(x + 1.6, -2.6), Vector2(x, -0.4)]),
				Color.WHITE)
