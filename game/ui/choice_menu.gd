class_name ChoiceMenu
extends CanvasLayer
## Choix d'un bonus parmi trois (jeu en pause). Souris, clavier ou manette.

var _ids: Array[String] = []
var _buttons: Array[Button] = []
var _prev_mouse := Input.MOUSE_MODE_VISIBLE


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS


func open(title: String, ids: Array[String]) -> void:
	_ids = ids
	get_tree().paused = true
	_prev_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var dim := ColorRect.new()
	dim.color = Color(0.06, 0.03, 0.06, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var head := Label.new()
	head.text = title
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_theme_font_override("font", preload("res://assets/fonts/fredoka.ttf"))
	head.add_theme_font_size_override("font_size", 16)
	head.add_theme_color_override("font_color", Hud.CREAM)
	head.add_theme_color_override("font_outline_color", Hud.INK)
	head.add_theme_constant_override("outline_size", 5)
	head.position = Vector2(0, 34)
	head.size = Vector2(480, 24)
	add_child(head)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.position = Vector2(0, 74)
	row.size = Vector2(480, 140)
	add_child(row)
	for id in ids:
		var b: Dictionary = Defs.BONUSES[id]
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(132, 132)
		btn.focus_mode = Control.FOCUS_ALL
		var box := VBoxContainer.new()
		box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		box.offset_left = 8
		box.offset_right = -8
		box.offset_top = 10
		box.offset_bottom = -8
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var icon := Art.icon(Spr.bonus_icon(id), Vector2(40, 40))
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(icon)
		var name := Label.new()
		name.text = b["name"]
		name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name.add_theme_font_size_override("font_size", 9)
		name.add_theme_color_override("font_color", Hud.INK)
		name.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(name)
		var desc := Label.new()
		desc.text = b["desc"]
		desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_font_size_override("font_size", 7)
		desc.add_theme_color_override("font_color", Color(0.35, 0.25, 0.3))
		desc.custom_minimum_size = Vector2(110, 0)
		desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(desc)
		btn.add_child(box)
		btn.pressed.connect(_pick.bind(id))
		row.add_child(btn)
		_buttons.append(btn)
	var hint := Label.new()
	hint.text = "Clic, ou flèches + Entrée"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 7)
	hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
	hint.position = Vector2(0, 226)
	hint.size = Vector2(480, 12)
	add_child(hint)
	if not _buttons.is_empty():
		_buttons[0].grab_focus.call_deferred()
	else:
		_close()


func _pick(id: String) -> void:
	Game.apply_bonus(id)
	Sound.play("bonus")
	if World.current:
		World.current.toast("Bonus : %s" % Defs.BONUSES[id]["name"], Spr.bonus_icon(id))
	_close()


func _close() -> void:
	get_tree().paused = false
	Input.mouse_mode = _prev_mouse
	queue_free()
