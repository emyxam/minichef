extends Control
## Écran titre : entrer dans la brigade (hub), reprendre la partie au frigo,
## commandes, quitter.

var _help: PanelContainer
var _chef: TextureRect
var _t := 0.0
var _foes: Array[Sprite2D] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	RenderingServer.set_default_clear_color(Color(0.1, 0.06, 0.08))
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false
	Sound.music("hub")
	add_child(UiKit.Background.new())
	# Ennemis qui flottent dans le décor
	var kinds := [0, 1, 2, 3, 4, 5, 6]
	for i in kinds.size():
		var s := Spr.sprite("enemies", 4, 7)
		s.frame = int(kinds[i]) * 4
		s.position = Vector2(300 + (i % 4) * 44 + (i / 4) * 22, 150 + (i / 4) * 48 + (i % 2) * 10)
		s.scale *= 1.4
		add_child(s)
		_foes.append(s)
	_chef = TextureRect.new()
	_chef.texture = _chef_frame(0)
	_chef.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_chef.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_chef.position = Vector2(346, 30)
	_chef.size = Vector2(84, 98)
	add_child(_chef)
	var logo := UiKit.label("miniChef", 44)
	logo.position = Vector2(24, 18)
	add_child(logo)
	var sub := UiKit.label("Rogue-like en cuisine", 12, Color(1, 0.86, 0.45))
	sub.position = Vector2(28, 72)
	add_child(sub)
	var box := VBoxContainer.new()
	box.position = Vector2(30, 104)
	box.size = Vector2(150, 120)
	box.add_theme_constant_override("separation", 6)
	add_child(box)
	var play := UiKit.button("Jouer : la brigade", _play)
	box.add_child(play)
	if Game.has_run_save():
		var info := Game.run_save_info()
		box.add_child(UiKit.button("Reprendre (frigo, étage %d)" % (int(info.get("floor_index", 0)) + 1), func() -> void:
			if Game.load_run():
				get_tree().change_scene_to_file(World.WORLD_SCENE)))
	box.add_child(UiKit.button("Commandes", func() -> void: _help.visible = not _help.visible))
	box.add_child(UiKit.button("Quitter", func() -> void: get_tree().quit()))
	var s := Game.stats
	var line := UiKit.label("Parties : %d   ·   Victoires : %d   ·   Meilleur étage : %d   ·   Boss vaincus : %d" % [s["runs"], s["wins"], s["best_floor"], s["bosses"]], 7, Color(1, 1, 1, 0.75))
	line.position = Vector2(24, 250)
	add_child(line)
	_help = PanelContainer.new()
	_help.position = Vector2(190, 104)
	_help.size = Vector2(160, 100)
	_help.visible = false
	var help := UiKit.label("Clavier + souris\nZQSD / WASD : courir\nSouris : viser · Clic gauche : tirer\nEspace / clic droit : glissade\nE : interagir · Tab / molette : arme\nÉchap : pause\n\nManette\nStick gauche : courir · Stick droit : viser\nGâchette droite : tirer · A : glissade\nX : interagir · Y : arme", 7, Hud.INK, false)
	_help.add_child(help)
	add_child(_help)
	play.grab_focus.call_deferred()


func _chef_frame(i: int) -> AtlasTexture:
	var tex := AtlasTexture.new()
	tex.atlas = Spr.tex("chef_title")
	var w := tex.atlas.get_width() / 2.0
	tex.region = Rect2(w * i, 0, w, tex.atlas.get_height())
	return tex


func _process(delta: float) -> void:
	_t += delta
	_chef.texture = _chef_frame(1 if int(_t * 0.7) % 3 == 2 else 0)
	_chef.position.y = 30 + sin(_t * 2.0) * 2.0
	for i in _foes.size():
		var f := _foes[i]
		f.position.y += sin(_t * 2.0 + i) * 0.08
		f.frame = (f.frame / 4) * 4 + int(_t * 3.0 + i) % 2


func _play() -> void:
	get_tree().change_scene_to_file(World.HUB_SCENE)
