extends Control
## Carte de la cuisine : la PARTIE en cours, en RUN_STAGES étapes.
## Chaque étape est un niveau généré (différent à chaque partie). Le chef attend
## sur l'étape à jouer ; le panneau du bas décrit ce niveau (ingrédient rare
## caché, cuillères d'or, ingrédients communs) et le butin déjà gagné.
## Espace / Entrée : jouer · Tab : cuisine · Échap : menu.

const LEVEL_SCENE := "res://scenes/level/level.tscn"
const KITCHEN_SCENE := "res://scenes/ui/kitchen.tscn"
const TITLE_SCENE := "res://scenes/ui/title.tscn"
const NODE_TEXTURE := preload("res://assets/sprites/map_node.svg")
const CHEF_TEXTURE := preload("res://assets/sprites/chef.svg")
## Positions des étapes : identiques à MAP_NODES dans tools/gen_art.py.
const NODE_POS: Array[Vector2] = [Vector2(52, 104), Vector2(124, 66), Vector2(200, 98), Vector2(272, 70)]
const FRAME_OPEN := 0
const FRAME_DONE := 1
const FRAME_LOCKED := 2
const PATH_OPEN := Color("1d8585")
const PATH_LOCKED := Color(0.55, 0.45, 0.42, 0.6)
const INK := Color("2b1b2e")
const RED := Color(0.69, 0.16, 0.23)
const GOLD := Color(1.0, 0.86, 0.35)

var _busy := false
var _time := 0.0
var _stage := 0
var _nodes: Array[TextureRect] = []
var _chef := Sprite2D.new()
var _path := Control.new()
var _popup: PanelContainer


func _ready() -> void:
	if not GameState.has_run():
		GameState.new_run()
	_stage = GameState.run_stage()
	var level := GameState.current_level_data()

	var bg := TextureRect.new()
	bg.texture = load("res://assets/sprites/map_bg.svg")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.size = Vector2(320, 180)
	add_child(bg)

	var title := Label.new()
	title.text = "La tournée du chef"
	title.theme_type_variation = &"HeaderLarge"
	title.add_theme_color_override("font_color", RED)
	title.position = Vector2(16, 7)
	add_child(title)
	var info := Label.new()
	# Le compteur de parties avance quand la première étape commence.
	var run_number: int = GameState.stats["runs"] + (1 if _stage == 0 else 0)
	info.text = "Partie n°%d · graine %d" % [run_number, GameState.run_seed()]
	info.add_theme_color_override("font_color", Color(INK, 0.65))
	info.position = Vector2(18, 30)
	add_child(info)
	var spoon_row := HBoxContainer.new()
	spoon_row.add_theme_constant_override("separation", 2)
	spoon_row.position = Vector2(18, 42)
	spoon_row.add_child(Art.icon(Catalog.spoon_icon(), Vector2(11, 11)))
	var spoons := Label.new()
	spoons.text = "%d cuillère%s d'or au total" % [GameState.spoons, "s" if GameState.spoons > 1 else ""]
	spoon_row.add_child(spoons)
	add_child(spoon_row)

	_path.size = Vector2(320, 180)
	_path.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_path.draw.connect(_draw_path)
	add_child(_path)

	for i in GameState.RUN_STAGES:
		var node := TextureRect.new()
		node.texture = Art.region(NODE_TEXTURE, Rect2(_node_frame(i) * 32, 0, 32, 32))
		node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		node.size = Vector2(32, 32)
		node.pivot_offset = Vector2(16, 16)
		node.position = NODE_POS[i] - Vector2(16, 16)
		node.gui_input.connect(_on_node_input.bind(i))
		add_child(node)
		_nodes.append(node)
		# « Étape n » sous l'assiette, suivi de la note si l'étape est servie.
		var tag := HBoxContainer.new()
		tag.add_theme_constant_override("separation", 1)
		var number := Label.new()
		number.text = "Étape %d" % (i + 1)
		number.add_theme_color_override("font_color", INK)
		tag.add_child(number)
		if i < _stage:
			var got: int = GameState.run["stars"][i]
			for k in 3:
				var star := Art.icon(Fx.texture(Fx.Kind.STAR), Vector2(7, 7))
				star.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				star.modulate = Color.WHITE if k < got else Color(0.3, 0.2, 0.25, 0.35)
				tag.add_child(star)
		add_child(tag)
		tag.reset_size()
		tag.position = NODE_POS[i] + Vector2(-tag.size.x / 2.0, 9)

	Art.setup(_chef, CHEF_TEXTURE, 13, 2, Vector2(0, -16))
	_chef.position = _chef_spot(_stage)
	add_child(_chef)

	_build_panel(level)
	_show_result()


## Butin gagné pendant la partie (perdu si un plat brûle).
func _loot_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 1)
	var label := Label.new()
	label.text = "En jeu :"
	label.add_theme_color_override("font_color", RED)
	row.add_child(label)
	var loot := GameState.run_loot()
	for id: String in Catalog.INGREDIENT_ORDER + Catalog.RARE_ORDER:
		if loot.has(id):
			row.add_child(Art.icon(Catalog.ingredient_icon(id), Vector2(11, 11)))
			var n := Label.new()
			n.text = "%d" % loot[id]
			row.add_child(n)
	var run_spoons: int = GameState.run.get("spoons", 0)
	if run_spoons > 0:
		row.add_child(Art.icon(Catalog.spoon_icon(), Vector2(11, 11)))
		var n := Label.new()
		n.text = str(run_spoons)
		row.add_child(n)
	return row


func _build_panel(level: Dictionary) -> void:
	var keys := Label.new()
	keys.text = "Espace : jouer    Tab : cuisine    Échap : menu"
	keys.add_theme_color_override("font_color", Color(INK, 0.7))
	keys.position = Vector2(84, 117)
	add_child(keys)

	var panel := PanelContainer.new()
	panel.position = Vector2(6, 130)
	panel.size = Vector2(308, 46)
	add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	panel.add_child(row)

	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 0)
	left.custom_minimum_size.x = 112
	row.add_child(left)
	var name_label := Label.new()
	var name_settings := LabelSettings.new()
	name_settings.font = _title_font()
	name_settings.font_size = 12
	name_settings.font_color = INK
	name_label.label_settings = name_settings
	name_label.text = level["short"]
	left.add_child(name_label)
	var status := Label.new()
	status.text = "Étape %d/%d · %d s de cuisson" % [_stage + 1, GameState.RUN_STAGES, roundi(GameState.cook_time())]
	status.add_theme_color_override("font_color", PATH_OPEN)
	left.add_child(status)
	if GameState.run_loot().is_empty() and int(GameState.run.get("spoons", 0)) == 0:
		var warn := Label.new()
		warn.text = "S'il brûle, la partie est perdue !"
		warn.add_theme_color_override("font_color", RED)
		left.add_child(warn)
	else:
		left.add_child(_loot_row())

	var mid := VBoxContainer.new()
	mid.add_theme_constant_override("separation", 0)
	mid.custom_minimum_size.x = 104
	row.add_child(mid)
	var rare_row := HBoxContainer.new()
	rare_row.add_theme_constant_override("separation", 2)
	var rare: String = level["rare"]
	var rare_icon := Art.icon(Catalog.ingredient_icon(rare), Vector2(12, 12))
	rare_icon.modulate = Color(0.15, 0.1, 0.15, 0.55)
	rare_row.add_child(rare_icon)
	var rare_label := Label.new()
	rare_label.text = "Caché : %s" % Catalog.INGREDIENTS[rare]["name"]
	rare_row.add_child(rare_label)
	mid.add_child(rare_row)
	var spoon_row := HBoxContainer.new()
	spoon_row.add_theme_constant_override("separation", 2)
	spoon_row.add_child(Art.icon(Catalog.spoon_icon(), Vector2(12, 12)))
	var spoon_label := Label.new()
	var n_spoons := Levels.spoon_count(level)
	spoon_label.text = "%d cuillère%s d'or" % [n_spoons, "s" if n_spoons > 1 else ""]
	spoon_row.add_child(spoon_label)
	mid.add_child(spoon_row)
	var commons_row := HBoxContainer.new()
	commons_row.add_theme_constant_override("separation", 1)
	var commons := Levels.common_counts(level)
	for id: String in Catalog.INGREDIENT_ORDER:
		if commons.has(id):
			commons_row.add_child(Art.icon(Catalog.ingredient_icon(id), Vector2(11, 11)))
			var n := Label.new()
			n.text = "%d " % commons[id]
			commons_row.add_child(n)
	mid.add_child(commons_row)

	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 2)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(right)
	var play := Button.new()
	play.text = "Jouer"
	play.focus_mode = Control.FOCUS_NONE
	play.pressed.connect(_enter_level)
	right.add_child(play)
	var kitchen := Button.new()
	kitchen.text = "Cuisine"
	kitchen.focus_mode = Control.FOCUS_NONE
	kitchen.pressed.connect(_open_kitchen)
	right.add_child(kitchen)


func _title_font() -> FontVariation:
	var font := FontVariation.new()
	font.base_font = load("res://assets/fonts/fredoka.ttf")
	font.variation_opentype = {2003265652: 600}
	return font


func _process(delta: float) -> void:
	_time += delta
	if not _busy:
		_chef.frame_coords = Vector2i(Player.IDLE_FRAMES[int(_time * 5.0) % Player.IDLE_FRAMES.size()], 0)
	for i in _nodes.size():
		var s := 1.0 + (0.06 * sin(_time * 5.0) if i == _stage else 0.0)
		_nodes[i].scale = Vector2(s, s)


func _unhandled_input(event: InputEvent) -> void:
	if _popup:
		if event.is_pressed() and not event.is_echo():
			_close_popup()
			get_viewport().set_input_as_handled()
		return
	if _busy:
		return
	if event.is_action_pressed("jump") or event.is_action_pressed("ui_accept"):
		_enter_level()
	elif event.is_action_pressed("kitchen"):
		_open_kitchen()
	elif event.is_action_pressed("pause"):
		get_tree().change_scene_to_file(TITLE_SCENE)
	else:
		return
	get_viewport().set_input_as_handled()


func _on_node_input(event: InputEvent, index: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if index == _stage:
			_enter_level()
		else:
			_shake(_nodes[index])


func _chef_spot(i: int) -> Vector2:
	return NODE_POS[clampi(i, 0, NODE_POS.size() - 1)] + Vector2(0, 5)


func _node_frame(i: int) -> int:
	if i < _stage:
		return FRAME_DONE
	return FRAME_OPEN if i == _stage else FRAME_LOCKED


func _draw_path() -> void:
	for i in NODE_POS.size() - 1:
		var a := NODE_POS[i]
		var b := NODE_POS[i + 1]
		var ctrl := (a + b) / 2.0 + Vector2(0, 26 if i % 2 == 0 else -26)
		var color := PATH_OPEN if i < _stage else PATH_LOCKED
		var length := a.distance_to(b)
		var dots := int(length / 7.0)
		for k in range(2, dots - 1):
			var t := float(k) / dots
			var p := a.lerp(ctrl, t).lerp(ctrl.lerp(b, t), t)
			_path.draw_circle(p, 1.7, Color(1, 1, 1, 0.8))
			_path.draw_circle(p, 1.2, color)


# ------------------------------------------------------------- Résultats
## Annonce le résultat du dernier niveau ou de la dernière partie.
func _show_result() -> void:
	var r := GameState.last_result
	GameState.last_result = {}
	if r.is_empty():
		return
	match r.get("kind"):
		"stage":
			_hop_from(_stage - 1)
		"won":
			_popup_text("Partie gagnée !", _won_text(r), GOLD)
		"lost":
			var why: String = {"burnt": "Le plat a brûlé", "abandon": "Partie abandonnée",
				"quit": "Le jeu a été quitté en plein niveau"}.get(r.get("reason", ""), "Partie perdue")
			_popup_text("Partie perdue…", "%s à l'étape %d.\nTout le butin de la partie est perdu.\nUne nouvelle tournée commence !" % [
				why, int(r.get("stage", 0)) + 1], RED)


func _won_text(r: Dictionary) -> String:
	var parts: Array[String] = []
	var loot: Dictionary = (r.get("loot", {}) as Dictionary).duplicate()
	for id: String in r.get("rares", []):
		loot[id] = loot.get(id, 0) + 1
	for id: String in Catalog.INGREDIENT_ORDER + Catalog.RARE_ORDER:
		if loot.has(id):
			var n: int = loot[id]
			parts.append(Catalog.INGREDIENTS[id]["name"] + (" ×%d" % n if n > 1 else ""))
	var text := "%d toques sur %d.\nAu garde-manger : %s." % [int(r.get("stars", 0)), GameState.RUN_STAGES * 3,
		", ".join(parts) if not parts.is_empty() else "rien"]
	var s: int = r.get("spoons", 0)
	if s > 0:
		text += "\n+ %d cuillère%s d'or." % [s, "s" if s > 1 else ""]
	return text


## Le chef saute de l'étape servie à la suivante.
func _hop_from(prev: int) -> void:
	if prev < 0:
		return
	_busy = true
	_chef.position = _chef_spot(prev)
	_chef.frame_coords = Vector2i(Player.FRAME_JUMP, 0)
	var a := _chef_spot(prev)
	var b := _chef_spot(_stage)
	var tween := create_tween()
	tween.tween_interval(0.35)
	tween.tween_method(func(t: float) -> void:
		_chef.position = a.lerp(b, t) + Vector2(0, -sin(t * PI) * 16.0), 0.0, 1.0, 0.5)
	tween.tween_callback(func() -> void:
		_busy = false
		Fx.burst(self, NODE_POS[_stage], Fx.Kind.STAR, 10)
		Fx.float_text(self, NODE_POS[_stage] + Vector2(-20, -30), "Étape suivante !", GOLD))


func _popup_text(title: String, body: String, color: Color) -> void:
	_popup = PanelContainer.new()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	_popup.add_child(box)
	var head := Label.new()
	head.text = title
	head.theme_type_variation = &"HeaderLarge"
	head.add_theme_color_override("font_color", color)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(head)
	var text := Label.new()
	text.text = body
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size.x = 220
	box.add_child(text)
	var hint := Label.new()
	hint.text = "(appuie sur une touche)"
	hint.add_theme_color_override("font_color", Color(INK, 0.55))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(hint)
	add_child(_popup)
	_popup.reset_size()
	_popup.position = (Vector2(320, 150) - _popup.size) / 2.0
	_popup.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			_close_popup())


func _close_popup() -> void:
	if _popup:
		_popup.queue_free()
		_popup = null


func _shake(node: Control) -> void:
	var tween := create_tween()
	for k in 3:
		tween.tween_property(node, "rotation", 0.15, 0.04)
		tween.tween_property(node, "rotation", -0.15, 0.04)
	tween.tween_property(node, "rotation", 0.0, 0.04)


func _enter_level() -> void:
	if _busy or _popup:
		return
	get_tree().change_scene_to_file(LEVEL_SCENE)


func _open_kitchen() -> void:
	get_tree().change_scene_to_file(KITCHEN_SCENE)
