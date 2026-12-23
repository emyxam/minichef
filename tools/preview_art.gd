extends SceneTree
## Rastérise chaque SVG d'un dossier d'art sur un fond neutre, pour relire l'art
## sans lancer le jeu. Usage :
## godot --headless --path . --script res://tools/preview_art.gd -- <dossier_de_sortie> [res://assets/td]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "user://art_preview"
	var src: String = args[1] if args.size() > 1 else "res://assets/td"
	DirAccess.make_dir_recursive_absolute(out)
	for file in DirAccess.get_files_at(src):
		if not file.ends_with(".svg"):
			continue
		var img := Image.new()
		var err := img.load_svg_from_buffer(FileAccess.get_file_as_bytes(src.path_join(file)))
		if err != OK:
			push_error("SVG illisible : " + file)
			continue
		var bg := Image.create(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8)
		bg.fill(Color(0.78, 0.84, 0.8))
		bg.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i.ZERO)
		bg.save_png(out.path_join(file.get_basename() + ".png"))
		print("aperçu : ", file)
	quit()
