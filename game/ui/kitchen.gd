extends Control
## La cuisine : le garde-manger (ingrédients gardés d'une partie à l'autre) et
## les recettes, qui débloquent des améliorations permanentes.

var _pantry_row: HBoxContainer
var _grid: GridContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Sound.music("hub")
	add_child(UiKit.Background.new())
	var head := UiKit.label("La cuisine", 22)
	head.position = Vector2(16, 6)
	add_child(head)
	var sub := UiKit.label("Les ingrédients rapportés du donjon deviennent des recettes, et chaque recette améliore toutes les parties suivantes.", 7, Color(1, 0.92, 0.75))
	sub.position = Vector2(18, 38)
	add_child(sub)
	_pantry_row = HBoxContainer.new()
	_pantry_row.position = Vector2(16, 52)
	_pantry_row.add_theme_constant_override("separation", 6)
	add_child(_pantry_row)
	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.position = Vector2(14, 76)
	_grid.add_theme_constant_override("h_separation", 6)
	_grid.add_theme_constant_override("v_separation", 6)
	add_child(_grid)
	var back := UiKit.button("Retour à la brigade", func() -> void: get_tree().change_scene_to_file(World.HUB_SCENE))
	back.position = Vector2(16, 244)
	add_child(back)
	_refresh()
	back.grab_focus.call_deferred()


func _refresh() -> void:
	for c in _pantry_row.get_children():
		c.queue_free()
	for c in _grid.get_children():
		c.queue_free()
	_pantry_row.add_child(UiKit.label("Garde-manger :", 8))
	for id: String in Defs.COMMON_INGREDIENTS + Defs.RARE_INGREDIENTS:
		_pantry_row.add_child(Art.icon(Catalog.ingredient_icon(id), Vector2(14, 14)))
		_pantry_row.add_child(UiKit.label(str(Game.pantry.get(id, 0)), 8, Hud.CREAM if Game.pantry.get(id, 0) > 0 else Color(1, 1, 1, 0.4)))
	for rid in Defs.RECIPE_ORDER:
		_grid.add_child(_card(rid))


func _card(rid: String) -> PanelContainer:
	var r: Dictionary = Defs.RECIPES[rid]
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(146, 78)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	panel.add_child(box)
	box.add_child(UiKit.label(r["name"], 8, Hud.INK, false))
	var desc := UiKit.label(r["desc"], 7, Color(0.35, 0.25, 0.3), false)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(132, 0)
	box.add_child(desc)
	var needs := HBoxContainer.new()
	needs.add_theme_constant_override("separation", 2)
	for id: String in r["needs"]:
		var have: int = Game.pantry.get(id, 0)
		var need: int = r["needs"][id]
		needs.add_child(Art.icon(Catalog.ingredient_icon(id), Vector2(11, 11)))
		needs.add_child(UiKit.label("%d/%d" % [mini(have, need), need], 7, Color(0.2, 0.55, 0.3) if have >= need else Color(0.75, 0.25, 0.25), false))
	box.add_child(needs)
	if Game.cooked.has(rid):
		box.add_child(UiKit.label("Débloqué ✓", 8, Color(0.18, 0.55, 0.5), false))
	else:
		var b := UiKit.button("Cuisiner", func() -> void:
			if Game.cook(rid):
				Sound.play("bonus")
				_refresh())
		b.disabled = not Game.can_cook(rid)
		box.add_child(b)
	return panel
