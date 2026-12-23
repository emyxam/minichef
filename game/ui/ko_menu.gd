class_name KoMenu
extends CanvasLayer
## Après un KO, quand un frigo a été utilisé : reprendre au frigo (la
## sauvegarde est consommée) ou abandonner la partie.


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var dim := ColorRect.new()
	dim.color = Color(0.06, 0.03, 0.06, 0.7)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var head := UiKit.label("Le chef est KO", 20)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.position = Vector2(0, 62)
	head.size = Vector2(480, 30)
	add_child(head)
	var info := Game.run_save_info()
	if World.current:
		World.current.hud.clear_banner()
	var sub := UiKit.label("Un frigo a gardé ta partie (étage %d, %d cœur(s)). Y reprendre consomme cette sauvegarde : pense au frigo suivant !" % [
		int(info.get("floor_index", 0)) + 1, ceili(float(info.get("hp", 0)) / 2.0)], 8, Color(1, 0.92, 0.75))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.position = Vector2(60, 100)
	sub.size = Vector2(360, 30)
	add_child(sub)
	var box := VBoxContainer.new()
	box.position = Vector2(160, 146)
	box.size = Vector2(160, 60)
	box.add_theme_constant_override("separation", 6)
	add_child(box)
	var resume := UiKit.button("Reprendre au frigo", func() -> void:
		queue_free()
		World.current.resume_from_fridge())
	box.add_child(resume)
	box.add_child(UiKit.button("Abandonner la partie", func() -> void:
		queue_free()
		World.current.give_up_after_ko()))
	resume.grab_focus.call_deferred()
