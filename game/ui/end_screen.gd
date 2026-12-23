extends Control
## Fin de partie (victoire, KO ou abandon) : bilan et ingrédients gardés.


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false
	add_child(UiKit.Background.new())
	var e := Game.last_end
	var won: bool = e.get("won", false)
	Sound.music("hub")
	if won:
		Sound.play("victory")
	var title := "Service terminé !" if won else ("Partie abandonnée" if e.get("reason", "") == "abandon" else "Le chef est KO")
	var head := UiKit.label(title, 30, Color(1, 0.86, 0.45) if won else Hud.CREAM)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.position = Vector2(0, 16)
	head.size = Vector2(480, 40)
	add_child(head)
	var icon := Sprite2D.new()
	icon.texture = Art.region(Spr.tex("chef"), Rect2((1 if won else 0) * 24, 4 * 28, 24, 28))
	icon.scale = Art.DOWN * 2.2
	icon.position = Vector2(240, 86)
	add_child(icon)
	var t: float = e.get("time", 0.0)
	var floor_reached: int = int(e.get("floor", 0)) + 1
	var lines := "Étage atteint : %d / %d   ·   Ennemis vaincus : %d   ·   Durée : %d min %02d s\nPlats servis à temps : %d   ·   Bonus pris : %d   ·   Graine : %d" % [
		mini(floor_reached, Defs.FLOORS.size()), Defs.FLOORS.size(), e.get("kills", 0), int(t) / 60, int(t) % 60,
		e.get("dishes", 0), (e.get("bonuses", []) as Array).size(), e.get("seed", 0)]
	var stats := UiKit.label(lines, 8)
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stats.position = Vector2(0, 124)
	stats.size = Vector2(480, 30)
	add_child(stats)
	var loot: Dictionary = e.get("loot", {})
	var kept := UiKit.label("Ingrédients rapportés au garde-manger :" if not loot.is_empty() else "Aucun ingrédient rapporté cette fois.", 8, Color(1, 0.92, 0.75))
	kept.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kept.position = Vector2(0, 160)
	kept.size = Vector2(480, 14)
	add_child(kept)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	row.position = Vector2(0, 176)
	row.size = Vector2(480, 20)
	add_child(row)
	for id: String in Defs.COMMON_INGREDIENTS + Defs.RARE_INGREDIENTS:
		if not loot.has(id):
			continue
		row.add_child(Art.icon(Catalog.ingredient_icon(id), Vector2(16, 16)))
		row.add_child(UiKit.label("×%d" % loot[id], 8))
	var tip := UiKit.label("En cuisine, les recettes débloquent des améliorations pour toutes les parties.", 7, Color(1, 1, 1, 0.7))
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.position = Vector2(0, 202)
	tip.size = Vector2(480, 12)
	add_child(tip)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 10)
	buttons.position = Vector2(0, 228)
	buttons.size = Vector2(480, 24)
	add_child(buttons)
	var again := UiKit.button("Rejouer", func() -> void:
		Game.new_run()
		get_tree().change_scene_to_file(World.WORLD_SCENE))
	buttons.add_child(again)
	buttons.add_child(UiKit.button("La brigade", func() -> void: get_tree().change_scene_to_file(World.HUB_SCENE)))
	buttons.add_child(UiKit.button("La cuisine", func() -> void: get_tree().change_scene_to_file("res://game/ui/kitchen.tscn")))
	buttons.add_child(UiKit.button("Menu", func() -> void: get_tree().change_scene_to_file("res://game/ui/title.tscn")))
	again.grab_focus.call_deferred()
