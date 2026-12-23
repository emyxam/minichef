class_name RackMenu
extends CanvasLayer
## Râtelier de la brigade : choix de l'arme de départ parmi les armes déjà
## découvertes (une arme est découverte la première fois qu'on la prend dans
## le donjon). Les autres restent cachées.

var _desc: Label
var _prev_mouse := Input.MOUSE_MODE_VISIBLE


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	_prev_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var dim := ColorRect.new()
	dim.color = Color(0.06, 0.03, 0.06, 0.78)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var head := UiKit.label("Le râtelier", 16)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.position = Vector2(0, 14)
	head.size = Vector2(480, 24)
	add_child(head)
	var sub := UiKit.label("Arme de départ · découvertes : %d / %d (prends une arme dans le donjon pour la débloquer ici)" % [
		Game.discovered.size(), Defs.WEAPONS.size()], 7, Color(1, 0.92, 0.75))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.position = Vector2(0, 40)
	sub.size = Vector2(480, 12)
	add_child(sub)
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	grid.position = Vector2(27, 60)
	add_child(grid)
	var first: Button = null
	for id in Defs.WEAPON_ORDER:
		var known := Game.discovered.has(id)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(66, 62)
		btn.disabled = not known
		btn.focus_mode = Control.FOCUS_ALL
		var box := VBoxContainer.new()
		box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		box.offset_top = 6
		box.offset_bottom = -4
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var icon := Art.icon(Spr.weapon_icon(id), Vector2(48, 24))
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.modulate = Color.WHITE if known else Color(0, 0, 0, 0.55)
		box.add_child(icon)
		var name := UiKit.label(Defs.WEAPONS[id]["name"] if known else "???", 7, Hud.INK, false)
		name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name.custom_minimum_size = Vector2(60, 0)
		name.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(name)
		if id == Game.starter:
			var tag := UiKit.label("✓ départ", 6, Color(0.18, 0.55, 0.5), false)
			tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
			box.add_child(tag)
		btn.add_child(box)
		btn.pressed.connect(_pick.bind(id))
		btn.focus_entered.connect(_show.bind(id))
		btn.mouse_entered.connect(_show.bind(id))
		grid.add_child(btn)
		if id == Game.starter or first == null and known:
			first = btn
	_desc = UiKit.label("", 8)
	_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc.position = Vector2(30, 204)
	_desc.size = Vector2(420, 24)
	add_child(_desc)
	var back := UiKit.button("Fermer", _close)
	back.position = Vector2(210, 238)
	add_child(back)
	if first:
		first.grab_focus.call_deferred()
		_show(Game.starter)


func _show(id: String) -> void:
	if not Game.discovered.has(id):
		_desc.text = "Arme encore inconnue."
		return
	var w: Dictionary = Defs.WEAPONS[id]
	_desc.text = "%s : %s" % [w["name"], w["desc"]]


func _pick(id: String) -> void:
	Game.starter = id
	Game.save_game()
	Game.weapons = [id]
	Game.weapon_slot = 0
	Game.changed.emit()
	Sound.play("pickup")
	if World.current:
		World.current.toast("Arme de départ : %s" % Defs.WEAPONS[id]["name"], Spr.weapon_icon(id))
	_close()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	get_tree().paused = false
	Input.mouse_mode = _prev_mouse
	queue_free()
