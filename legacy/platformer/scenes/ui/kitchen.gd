extends Control
## La Cuisine du Chef : ouverte depuis la carte.
## Montre le garde-manger (ingrédients communs et rares) et permet de cuisiner
## les recettes disponibles. Chaque recette débloque une amélioration.

const MAP_SCENE := "res://scenes/ui/world_map.tscn"
const OK_COLOR := Color(0.25, 0.61, 0.28)
const MISSING_COLOR := Color(0.69, 0.16, 0.23)
const TITLE := "La Cuisine du Chef"

var _pantry_box := HBoxContainer.new()
var _recipes_box := GridContainer.new()
var _title := Label.new()
var _next_button := Button.new()


func _ready() -> void:
	for layer in ["bg_counter_back", "bg_counter_far", "bg_counter_mid"]:
		var bg := TextureRect.new()
		bg.texture = load("res://assets/sprites/%s.svg" % layer)
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_SCALE
		bg.size = Vector2(320, 240)
		add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8 if side in ["left", "right"] else 4)
	add_child(margin)
	var panel := PanelContainer.new()
	margin.add_child(panel)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 2)
	panel.add_child(root)

	var title := _title
	title.text = TITLE
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.theme_type_variation = &"HeaderLarge"
	title.add_theme_color_override("font_color", MISSING_COLOR)
	root.add_child(title)

	_pantry_box.add_theme_constant_override("separation", 1)
	_pantry_box.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(_pantry_box)
	root.add_child(HSeparator.new())
	_recipes_box.columns = 2
	_recipes_box.add_theme_constant_override("h_separation", 8)
	_recipes_box.add_theme_constant_override("v_separation", 3)
	root.add_child(_recipes_box)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(spacer)


	_next_button.text = "←  Retour à la carte"

	_next_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_next_button.pressed.connect(_on_next_pressed)
	root.add_child(_next_button)

	_refresh()


func _refresh() -> void:
	for child in _pantry_box.get_children():
		child.queue_free()
	_pantry_box.add_child(_label("Garde-manger :"))
	for id in Catalog.INGREDIENT_ORDER + Catalog.RARE_ORDER:
		var icon := _icon(id)
		var n: int = GameState.pantry.get(id, 0)
		if Catalog.is_rare(id) and n == 0:
			icon.modulate = Color(0.15, 0.1, 0.15, 0.4)
		_pantry_box.add_child(icon)
		_pantry_box.add_child(_label("%d  " % n))

	for child in _recipes_box.get_children():
		child.queue_free()
	var first_focus: Control = null
	for recipe_id in Catalog.RECIPE_ORDER:
		var row := _recipe_row(recipe_id)
		_recipes_box.add_child(row)
		var button: Button = row.get_child(0).get_child(-1)
		if first_focus == null and not button.disabled:
			first_focus = button
	(first_focus if first_focus else _next_button).grab_focus.call_deferred()


## Fiche recette : nom, effet, ingrédients, puis le bouton.
func _recipe_row(recipe_id: String) -> VBoxContainer:
	var recipe: Dictionary = Catalog.RECIPES[recipe_id]
	var details := VBoxContainer.new()
	details.add_theme_constant_override("separation", 0)
	details.custom_minimum_size.x = 140
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var button := Button.new()
	if GameState.is_cooked(recipe_id):
		button.text = "Cuisiné !"
		button.disabled = true
	else:
		button.text = "Cuisiner"
		button.disabled = not GameState.can_cook(recipe_id)
		button.pressed.connect(_on_cook_pressed.bind(recipe_id))

	var head := HBoxContainer.new()
	head.add_child(_label(recipe["name"]))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(gap)
	head.add_child(button)
	details.add_child(head)
	var desc := _label(recipe["desc"])
	desc.add_theme_color_override("font_color", Color("1d8585"))
	details.add_child(desc)

	var needs_box := HBoxContainer.new()
	needs_box.add_theme_constant_override("separation", 1)
	details.add_child(needs_box)
	var needs: Dictionary = recipe["needs"]
	for id: String in needs:
		needs_box.add_child(_icon(id))
		var have: int = GameState.pantry.get(id, 0)
		var qty := _label("%d/%d " % [mini(have, needs[id]), needs[id]])
		qty.add_theme_color_override("font_color", OK_COLOR if have >= needs[id] else MISSING_COLOR)
		needs_box.add_child(qty)
	return details


func _on_cook_pressed(recipe_id: String) -> void:
	if GameState.cook(recipe_id):
		# Le titre annonce le plat quelques secondes, puis revient.
		_title.text = "%s préparé !" % Catalog.RECIPES[recipe_id]["name"]
		_title.add_theme_color_override("font_color", OK_COLOR)
		_title.add_theme_font_size_override("font_size", 14)
		var tween := create_tween()
		tween.tween_interval(2.5)
		tween.tween_callback(func() -> void:
			_title.text = TITLE
			_title.remove_theme_font_size_override("font_size")
			_title.add_theme_color_override("font_color", MISSING_COLOR))
		_refresh()


func _on_next_pressed() -> void:
	get_tree().change_scene_to_file(MAP_SCENE)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") or event.is_action_pressed("kitchen"):
		get_viewport().set_input_as_handled()
		_on_next_pressed()


func _label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label


func _icon(id: String) -> TextureRect:
	return Art.icon(Catalog.ingredient_icon(id), Vector2(13, 13))
