class_name UiKit
extends RefCounted
## Petits outils d'interface partagés par les écrans (titre, cuisine, fin).

const TITLE_FONT := preload("res://assets/fonts/fredoka.ttf")


static func label(text: String, size := 8, color := Hud.CREAM, outline := true) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if outline:
		l.add_theme_color_override("font_outline_color", Hud.INK)
		l.add_theme_constant_override("outline_size", 5 if size >= 14 else 3)
	if size >= 14:
		l.add_theme_font_override("font", TITLE_FONT)
	return l


static func button(text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(func() -> void: Sound.play("ui_click"))
	b.pressed.connect(on_press)
	b.focus_entered.connect(func() -> void: Sound.play("ui_move"))
	return b


class Background extends Control:
	## Carrelage de cuisine en fond, assombri, avec un halo au centre.
	var theme_name := "kitchen"

	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_set_transform(Vector2.ZERO, 0.0, Art.DOWN)
		draw_texture_rect(Spr.tex("floor_" + theme_name), Rect2(Vector2.ZERO, size * Art.SCALE), true, Color(0.5, 0.46, 0.48))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		# Bords assombris (haut, bas, côtés) : le centre reste lisible et chaleureux.
		var dark := Color(0.08, 0.04, 0.07, 0.85)
		var clear := Color(0.08, 0.04, 0.07, 0.0)
		var band := size.y * 0.35
		_grad(Rect2(0, 0, size.x, band), dark, clear, true)
		_grad(Rect2(0, size.y - band, size.x, band), clear, dark, true)
		_grad(Rect2(0, 0, size.x * 0.2, size.y), dark, clear, false)
		_grad(Rect2(size.x * 0.8, 0, size.x * 0.2, size.y), clear, dark, false)

	func _grad(r: Rect2, a: Color, b: Color, vertical: bool) -> void:
		var pts := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
		draw_polygon(pts, PackedColorArray([a, a, b, b]) if vertical else PackedColorArray([a, b, b, a]))
