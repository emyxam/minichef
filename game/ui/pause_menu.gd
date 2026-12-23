class_name PauseMenu
extends CanvasLayer
## Pause : reprendre, régler les volumes, quitter vers la brigade (la partie
## reprendra au dernier frigo utilisé) ou abandonner (les ingrédients sont
## gardés). Affiche aussi la graine, l'étage et les bonus pris.

var _abandon: Button
var _confirm := false
var _prev_mouse := Input.MOUSE_MODE_VISIBLE


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	_prev_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var in_hub := World.current != null and World.current.hub
	var dim := ColorRect.new()
	dim.color = Color(0.06, 0.03, 0.06, 0.75)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var panel := PanelContainer.new()
	panel.position = Vector2(120, 16)
	panel.size = Vector2(240, 238)
	add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	panel.add_child(box)
	var title := UiKit.label("Pause", 16, Hud.INK, false)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var info := UiKit.label("", 7, Color(0.35, 0.25, 0.3), false)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if in_hub:
		info.text = "La Brigade · cuisine de départ"
	else:
		var fridge := "Partie au frigo : oui" if Game.has_run_save() else "Aucun frigo utilisé"
		info.text = "Étage %d · %s · Graine %d\n%d ennemis vaincus · %s" % [Game.floor_index + 1, Game.floor_data()["name"],
			Game.seed_value, Game.kills, fridge]
	box.add_child(info)
	var resume := UiKit.button("Reprendre", _resume)
	box.add_child(resume)
	box.add_child(_slider("Musique", Sound.music_volume, func(v: float) -> void: Sound.set_volumes(v, Sound.sfx_volume)))
	box.add_child(_slider("Sons", Sound.sfx_volume, func(v: float) -> void:
		Sound.set_volumes(Sound.music_volume, v)
		Sound.play("coin")))
	if in_hub:
		box.add_child(UiKit.button("Menu principal", func() -> void:
			_leave()
			World.current.quit_to_hub()))
	else:
		var quit_text := "Quitter (reprise au frigo)" if Game.has_run_save() else "Quitter vers la brigade (abandon)"
		box.add_child(UiKit.button(quit_text, func() -> void:
			_leave()
			World.current.quit_to_hub()))
		_abandon = UiKit.button("Abandonner la partie", _on_abandon)
		box.add_child(_abandon)
		box.add_child(_bonus_list())
	var help := UiKit.label("ZQSD courir · Souris viser · Clic tirer · Espace glisser\nE interagir · Tab / molette / 1-2-3 arme", 6, Color(0.45, 0.35, 0.4), false)
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(help)
	resume.grab_focus.call_deferred()


func _slider(text: String, value: float, on_change: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var l := UiKit.label(text, 7, Hud.INK, false)
	l.custom_minimum_size = Vector2(44, 0)
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = value
	s.custom_minimum_size = Vector2(150, 12)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.value_changed.connect(on_change)
	row.add_child(s)
	return row


func _bonus_list() -> Label:
	var list := UiKit.label("", 7, Hud.INK, false)
	list.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	list.custom_minimum_size = Vector2(220, 0)
	if Game.bonuses.is_empty():
		list.text = "Aucun bonus pour l'instant."
	else:
		var counts := {}
		for id in Game.bonuses:
			counts[id] = counts.get(id, 0) + 1
		var names: Array[String] = []
		for id: String in counts:
			var n: int = counts[id]
			names.append("%s%s" % [Defs.BONUSES[id]["name"], " ×%d" % n if n > 1 else ""])
		list.text = "Bonus : " + ", ".join(names)
	return list


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_resume()


func _resume() -> void:
	get_tree().paused = false
	Input.mouse_mode = _prev_mouse
	queue_free()


func _leave() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	queue_free()


func _on_abandon() -> void:
	if not _confirm:
		_confirm = true
		_abandon.text = "Vraiment ? Confirmer l'abandon"
		return
	_leave()
	if World.current:
		World.current.abandon()
