extends CanvasLayer
## Menu pause (Échap / P / Start) : reprendre, commandes, abandonner la partie.
## Pas de « recommencer le niveau » : dans une partie rogue-like, un niveau ne se
## rejoue pas. Abandonner fait perdre toute la partie (deux appuis pour confirmer).

signal abandon_requested

const ABANDON := "Abandonner la partie"
const CONFIRM := "Tout perdre ? Confirmer"

var _root: Control
var _menu: VBoxContainer
var _help: Control
var _resume: Button
var _abandon: Button
var _seed_label := Label.new()


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0.17, 0.11, 0.18, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	center.add_child(box)

	var title := Label.new()
	title.text = "Pause"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.theme_type_variation = &"HeaderLarge"
	title.add_theme_color_override("font_color", Color.WHITE)
	box.add_child(title)

	_menu = VBoxContainer.new()
	_menu.add_theme_constant_override("separation", 3)
	box.add_child(_menu)
	_resume = _button("Reprendre", toggle)
	_button("Commandes", _show_help.bind(true))
	_abandon = _button(ABANDON, _on_abandon)

	# Graine du niveau : pour rejouer ou partager la même partie.
	_seed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_seed_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.75))
	box.add_child(_seed_label)

	_help = VBoxContainer.new()
	_help.visible = false
	_help.add_child(ControlsHelp.build())
	var back := Button.new()
	back.text = "Retour"
	back.pressed.connect(_show_help.bind(false))
	_help.add_child(back)
	box.add_child(_help)


func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(action)
	_menu.add_child(b)
	return b


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if _help.visible:
			_show_help(false)
		else:
			toggle()
		get_viewport().set_input_as_handled()


func toggle() -> void:
	visible = not visible
	get_tree().paused = visible
	if visible:
		_abandon.text = ABANDON
		var level := GameState.current_level_data()
		_seed_label.text = "%s · graine %d" % [level.get("short", ""), int(level.get("seed", 0))]
		_show_help(false)


func _on_abandon() -> void:
	if _abandon.text != CONFIRM:
		_abandon.text = CONFIRM
		return
	get_tree().paused = false
	abandon_requested.emit()


func _show_help(show: bool) -> void:
	_help.visible = show
	_menu.visible = not show
	if show:
		(_help.get_child(1) as Button).grab_focus()
	else:
		_resume.grab_focus()
