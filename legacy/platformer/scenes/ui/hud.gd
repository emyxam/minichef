class_name Hud
extends CanvasLayer
## HUD : jauge de cuisson en haut à gauche, panier d'ingrédients en haut à droite
## (avec l'ingrédient rare du niveau et les cuillères d'or), nom du niveau au départ.

var _gauge := HeatGauge.new()
var _stage := Label.new()
var _gauge_panel := PanelContainer.new()
var _level_label := Label.new()
var _level_panel := PanelContainer.new()
var _counts: Dictionary = {} ## ingredient_id -> Label
var _icons: Dictionary = {}  ## ingredient_id -> TextureRect
var _time := 0.0
var _basket_box: HBoxContainer
var _rare_icon: TextureRect
var _spoon_icon: TextureRect
var _spoon_label := Label.new()
var _spoon_total := 0


func _ready() -> void:
	# Jauge de cuisson
	var gauge_box := HBoxContainer.new()
	gauge_box.add_theme_constant_override("separation", 3)
	var cook := Label.new()
	cook.text = "Cuisson"
	gauge_box.add_child(cook)
	_gauge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	gauge_box.add_child(_gauge)
	_stage.custom_minimum_size.x = 30
	gauge_box.add_child(_stage)
	_gauge_panel.add_child(gauge_box)
	add_child(_gauge_panel)
	_gauge_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT, Control.PRESET_MODE_MINSIZE, 3)

	# Nom du niveau : grand panneau au centre, affiché quelques secondes.
	_level_label.theme_type_variation = &"HeaderLarge"
	_level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_level_panel.add_child(_level_label)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.offset_bottom = -60
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(_level_panel)
	add_child(center)

	# Panier
	var basket_panel := PanelContainer.new()
	basket_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var basket := HBoxContainer.new()
	_basket_box = basket
	basket.add_theme_constant_override("separation", 1)
	basket_panel.add_child(basket)
	add_child(basket_panel)
	for id in Catalog.INGREDIENT_ORDER:
		var icon := Art.icon(Catalog.ingredient_icon(id), Vector2(13, 13))
		basket.add_child(icon)
		_icons[id] = icon
		var count := Label.new()
		count.custom_minimum_size.x = 7
		count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		basket.add_child(count)
		_counts[id] = count
	basket_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 3)

	GameState.basket_changed.connect(_refresh_basket)
	_refresh_basket()
	set_heat(0.0, false)


func _process(delta: float) -> void:
	_time += delta


## Met à jour la jauge. `started` = faux tant que le chef n'a pas bougé.
func set_heat(heat: float, started: bool) -> void:
	_gauge.heat = heat
	if not started:
		_stage.text = "Bouge !"
		_stage.add_theme_color_override("font_color", Color("1d8585"))
		return
	_stage.text = HeatGauge.stage_name(heat)
	# Clignote en rouge à l'approche du « brûlé ».
	var danger := heat > 0.85 and int(_time * 6.0) % 2 == 0
	_stage.add_theme_color_override("font_color", Color("e8413c") if danger else Color("2b1b2e"))


## Le nom du niveau s'affiche au départ puis s'efface.
func set_level_name(level_name: String) -> void:
	_level_label.text = level_name
	_level_panel.modulate.a = 1.0
	var tween := create_tween()
	tween.tween_interval(1.8)
	tween.tween_property(_level_panel, "modulate:a", 0.0, 0.5)


## Trésors du niveau : l'ingrédient rare et les cuillères d'or.
func setup_treasures(rare_id: String, spoon_total: int) -> void:
	_spoon_total = spoon_total
	var sep := VSeparator.new()
	sep.add_theme_constant_override("separation", 4)
	_basket_box.add_child(sep)
	_rare_icon = Art.icon(Catalog.ingredient_icon(rare_id), Vector2(13, 13))
	_basket_box.add_child(_rare_icon)
	if spoon_total > 0:
		_spoon_icon = Art.icon(Catalog.spoon_icon(), Vector2(13, 13))
		_basket_box.add_child(_spoon_icon)
		_spoon_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_basket_box.add_child(_spoon_label)
	_refresh_basket()


func _refresh_basket() -> void:
	if _rare_icon:
		var had := _rare_icon.modulate == Color.WHITE
		if GameState.level_rare:
			_rare_icon.modulate = Color.WHITE
			if not had:
				_pop(_rare_icon)
		else:
			# Silhouette tant qu'il n'est pas ramassé.
			_rare_icon.modulate = Color(0.15, 0.1, 0.15, 0.55)
	if _spoon_icon:
		var new_text := "%d/%d" % [GameState.level_spoons.size(), _spoon_total]
		if _spoon_label.text != new_text and _spoon_label.text != "":
			_pop(_spoon_icon)
		_spoon_label.text = new_text
	for id: String in _counts:
		var label: Label = _counts[id]
		var new_text := str(GameState.basket.get(id, 0))
		if label.text != new_text and label.text != "":
			_pop(_icons[id])
		label.text = new_text


func _pop(icon: Control) -> void:
	icon.scale = Vector2(1.5, 1.5)
	var tween := icon.create_tween()
	tween.tween_property(icon, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
