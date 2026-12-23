extends Node2D
## Construit le niveau de l'étape en cours (généré par LevelGen) depuis sa carte ASCII
## et fait avancer la CUISSON : `heat` va de 0 (cru) à 1 (brûlé) pendant
## GameState.cook_time() secondes, à partir du premier mouvement du chef.
## Chaque élément du groupe "cooking" reçoit set_heat(heat) à chaque image.
## Les niveaux sont grands dans les deux sens : la caméra suit le chef partout.

const TILE := 16
const TEX_TILE := 64  ## taille d'une tuile dans tiles.svg (TILE × Art.SCALE)
const TEX_PAD := 4    ## marge autour de chaque tuile dans l'atlas (anti-bavure)
const KILL_MARGIN := 32.0
const RESPAWN_DELAY := 0.45

## Atlas tiles.svg : lignes 0-1 = bois (bord / intérieur), 2-3 = métal,
## ligne 4 = baguettes (gauche, milieu, droite, seule) puis sucre.
const ATLAS_STICK_LEFT := Vector2i(0, 4)
const ATLAS_STICK_MID := Vector2i(1, 4)
const ATLAS_STICK_RIGHT := Vector2i(2, 4)
const ATLAS_STICK_SINGLE := Vector2i(3, 4)
const ATLAS_SUGAR := Vector2i(4, 4)

const SOLID_LAYER := 0   ## couche physique du TileSet -> calque 1 « world »
const PLANKS_LAYER := 1  ## couche physique du TileSet -> calque 5 « planks »

const THEMES := {
	"counter": {"row": 0, "bg": "counter", "tint": Color(1.0, 0.82, 0.68), "glow": Color(1.0, 0.45, 0.15)},
	"stove": {"row": 2, "bg": "stove", "tint": Color(1.0, 0.78, 0.66), "glow": Color(1.0, 0.35, 0.1)},
}

const TILES_TEXTURE := preload("res://assets/sprites/tiles.svg")
const DECOR_TEXTURE := preload("res://assets/sprites/decor.svg")
const GRATER_TEXTURE := preload("res://assets/sprites/grater.svg")
const DECOR_WEIGHTS := [5, 3, 2, 3, 2, 2, 2]  ## miettes, riz, pois, poivre, persil, sésame, goutte
const PLAYER_SCENE := preload("res://scenes/player/player.tscn")
const INGREDIENT_SCENE := preload("res://scenes/pickups/ingredient.tscn")
const HINT_SCRIPT := preload("res://scenes/level/hint.gd")
const MAP_SCENE := "res://scenes/ui/world_map.tscn"

const INGREDIENT_CHARS := Levels.INGREDIENT_CHARS
const GROUND_CHARS := "#F"
const SOLID_CHARS := "#FB"
## Objets qu'un passage secret peut cacher (entourés de « % »).
const HIDEABLE_CHARS := "tcfe$R*j"
## Hauteur visible du décor lointain au-delà de l'écran (240 - 180 px).
const BG_SLACK := 60.0

var player: Player
var heat := 0.0
var deaths := 0
var spawn_point := Vector2.ZERO
var map_size := Vector2i.ZERO
var _level: Dictionary
var _theme: Dictionary
var _rows: Array = []
var _elapsed := 0.0
var _total := 60.0
var _finished := false
var _cover := {}  ## Vector2i -> true : cases couvertes par un passage secret
var _spoon_index := 0

@onready var tiles: TileMapLayer = $Tiles
@onready var decor: Node2D = $Decor
@onready var entities: Node2D = $Entities
@onready var heat_tint: CanvasModulate = $HeatTint
@onready var heat_glow: TextureRect = $HeatGlow/Glow
@onready var embers: CPUParticles2D = $HeatGlow/Embers
@onready var hud: Hud = $HUD
@onready var banner: Control = $HUD/Banner
@onready var banner_text: Label = $HUD/Banner/Panel/Text
@onready var pause_menu: CanvasLayer = $PauseMenu


func _ready() -> void:
	_level = GameState.current_level_data()
	_theme = THEMES[_level.get("theme", "counter")]
	_total = GameState.cook_time()
	GameState.start_level()
	_apply_theme()
	# Les tuiles sont dessinées en 64 px : le calque est réduit à l'échelle du monde.
	tiles.scale = Art.DOWN
	tiles.tile_set = _make_tileset()
	_build(_level["map"])
	for hint: Array in _level.get("hints", []):
		_add_hint(hint[0], hint[1], hint[2])
	hud.set_level_name(_level["name"])
	hud.setup_treasures(_level["rare"], Levels.spoon_count(_level))
	_add_side_walls()
	_fit_parallax()
	pause_menu.connect("abandon_requested", _on_abandon)
	_setup_camera()
	_update_heat(0.0)


func _physics_process(delta: float) -> void:
	if not _finished and player.has_moved:
		_elapsed += delta
	_update_heat(minf(_elapsed / _total, 1.0))
	if _finished:
		return
	if not player.dead and player.global_position.y > map_size.y * TILE + KILL_MARGIN:
		player.die(true)
	if heat >= 1.0:
		_on_burnt()


func _update_heat(value: float) -> void:
	heat = value
	get_tree().call_group("cooking", "set_heat", heat)
	hud.set_heat(heat, player.has_moved)
	# Plus ça chauffe, plus l'image rougit et plus les braises montent.
	heat_tint.color = Color.WHITE.lerp(_theme["tint"], heat * heat)
	heat_glow.modulate.a = smoothstep(0.2, 1.0, heat) * 0.55
	embers.emitting = heat > 0.55


# ------------------------------------------------------------- Construction
func _apply_theme() -> void:
	var bg: String = _theme["bg"]
	for layer in ["Back", "Far", "Mid"]:
		var sprite: Sprite2D = get_node("%s/Sprite" % layer)
		sprite.texture = load("res://assets/sprites/bg_%s_%s.svg" % [bg, layer.to_lower()])
	var grad := Gradient.new()
	grad.set_color(0, Color(_theme["glow"], 0.0))
	grad.set_color(1, _theme["glow"])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill_from = Vector2(0, 0)
	tex.fill_to = Vector2(0, 1)
	tex.width = 4
	tex.height = 64
	heat_glow.texture = tex
	embers.texture = Fx.texture(Fx.Kind.EMBER)
	embers.scale_amount_min = 0.5 * Art.DOWN.x
	embers.scale_amount_max = 1.2 * Art.DOWN.x
	# Vignettage doux : assombrit les bords de l'écran pour donner de la profondeur.
	var vgrad := Gradient.new()
	vgrad.set_color(0, Color(0.23, 0.14, 0.19, 0.0))
	vgrad.set_offset(0, 0.55)
	vgrad.set_color(1, Color(0.23, 0.14, 0.19, 0.28))
	var vtex := GradientTexture2D.new()
	vtex.gradient = vgrad
	vtex.fill = GradientTexture2D.FILL_RADIAL
	vtex.fill_from = Vector2(0.5, 0.5)
	vtex.fill_to = Vector2(1.05, 1.05)
	vtex.width = 128
	vtex.height = 72
	var vignette := TextureRect.new()
	vignette.texture = vtex
	vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vignette.stretch_mode = TextureRect.STRETCH_SCALE
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	heat_glow.get_parent().add_child(vignette)


func _make_tileset() -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(TEX_TILE, TEX_TILE)
	ts.add_physics_layer()
	ts.set_physics_layer_collision_layer(SOLID_LAYER, 1)
	ts.set_physics_layer_collision_mask(SOLID_LAYER, 0)
	ts.add_physics_layer()
	ts.set_physics_layer_collision_layer(PLANKS_LAYER, 1 << 4)
	ts.set_physics_layer_collision_mask(PLANKS_LAYER, 0)

	var src := TileSetAtlasSource.new()
	src.texture = TILES_TEXTURE
	src.texture_region_size = Vector2i(TEX_TILE, TEX_TILE)
	src.margins = Vector2i(TEX_PAD, TEX_PAD)
	src.separation = Vector2i(TEX_PAD * 2, TEX_PAD * 2)
	ts.add_source(src, 0)

	# Coordonnées locales au calque (64 px par tuile, réduit à 16 px dans le monde).
	var h := TEX_TILE / 2.0
	var k := Art.SCALE
	var full := PackedVector2Array([Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)])
	var thin := PackedVector2Array([Vector2(-h, -h), Vector2(h, -h), Vector2(h, -h + 5 * k), Vector2(-h, -h + 5 * k)])

	var solid: Array[Vector2i] = [ATLAS_SUGAR]
	for mask in 16:
		for row in 4:
			solid.append(Vector2i(mask, row))
	for coords in solid:
		src.create_tile(coords)
		var td := src.get_tile_data(coords, 0)
		td.add_collision_polygon(SOLID_LAYER)
		td.set_collision_polygon_points(SOLID_LAYER, 0, full)
	for coords: Vector2i in [ATLAS_STICK_LEFT, ATLAS_STICK_MID, ATLAS_STICK_RIGHT, ATLAS_STICK_SINGLE]:
		src.create_tile(coords)
		var td := src.get_tile_data(coords, 0)
		td.add_collision_polygon(PLANKS_LAYER)
		td.set_collision_polygon_points(PLANKS_LAYER, 0, thin)
		td.set_collision_polygon_one_way(PLANKS_LAYER, 0, true)
		td.set_collision_polygon_one_way_margin(PLANKS_LAYER, 0, k)
	return ts


func _char_at(x: int, y: int) -> String:
	if y < 0 or y >= _rows.size():
		return " "
	var row: String = _rows[y]
	return row[x] if x >= 0 and x < row.length() else " "


## Le sol continue au-delà des bords gauche, droit et bas de la carte.
func _is_ground(x: int, y: int) -> bool:
	if y >= map_size.y or x < 0 or x >= map_size.x:
		return y >= 0
	return GROUND_CHARS.contains(_char_at(x, y)) or _cover.has(Vector2i(x, y))


func _ground_atlas(x: int, y: int) -> Vector2i:
	var mask := 0
	if _is_ground(x, y - 1):
		mask |= 1
	if _is_ground(x + 1, y):
		mask |= 2
	if _is_ground(x, y + 1):
		mask |= 4
	if _is_ground(x - 1, y):
		mask |= 8
	var deep := _is_ground(x, y - 1) and _is_ground(x, y - 2)
	var row: int = _theme["row"]
	return Vector2i(mask, row + 1 if deep else row)


func _stick_atlas(x: int, y: int) -> Vector2i:
	var left := _char_at(x - 1, y) == "="
	var right := _char_at(x + 1, y) == "="
	if left and right:
		return ATLAS_STICK_MID
	if right:
		return ATLAS_STICK_LEFT
	if left:
		return ATLAS_STICK_RIGHT
	return ATLAS_STICK_SINGLE


func _build(rows: Array) -> void:
	_rows = rows
	var width := 0
	for row: String in rows:
		width = maxi(width, row.length())
	map_size = Vector2i(width, rows.size())

	_find_cover()
	_build_secrets()

	for y in rows.size():
		var row: String = rows[y]
		var x := 0
		while x < row.length():
			var ch := row[x]
			var cell := Vector2i(x, y)
			# Les entités sont posées sur le bas de leur case (origine aux pieds).
			var feet := Vector2(x * TILE + TILE / 2.0, (y + 1) * TILE)
			var center := Vector2(x * TILE + TILE / 2.0, y * TILE + TILE / 2.0)
			match ch:
				"#":
					tiles.set_cell(cell, 0, _ground_atlas(x, y))
					if not _is_ground(x, y - 1) and _char_at(x, y - 1) == " ":
						_maybe_decor(x, y)
				"F":
					tiles.set_cell(cell, 0, _ground_atlas(x, y))
					var burner := Burner.new()
					burner.phase = x * 0.37
					_add(burner, Vector2(center.x, y * TILE))
				"B":
					tiles.set_cell(cell, 0, ATLAS_SUGAR)
				"=":
					tiles.set_cell(cell, 0, _stick_atlas(x, y))
				"b":
					var butter := ButterBlock.new()
					# La fonte se propage de gauche à droite.
					butter.melt_at = float(Levels.get_param(_level, "butter_melt")) + (x % 8) * 0.004
					_add(butter, center)
				"~":
					var caramel := CaramelCell.new()
					caramel.set_at = Levels.get_param(_level, "caramel_set")
					caramel.surface = _char_at(x, y - 1) != "~"
					_add(caramel, center)
				"d":
					var run := 1
					while _char_at(x + run, y) == "d":
						run += 1
					var dough := DoughPlatform.new()
					dough.width = run
					dough.rise_px = int(Levels.get_param(_level, "dough_rise")) * TILE
					dough.start = Levels.get_param(_level, "dough_start")
					dough.end = Levels.get_param(_level, "dough_end")
					_add(dough, Vector2(x * TILE, y * TILE))
					x += run
					continue
				"^":
					var grater := KillZone.make(Vector2(14, 6), Vector2(0, 5))
					grater.add_child(Art.setup(Sprite2D.new(), GRATER_TEXTURE))
					_add(grater, center)
				"M":
					_add(Fly.new(), center)
				"*":
					_add(SaltCrystal.new(), center)
				"!":
					var flag := Checkpoint.new()
					flag.activated.connect(func(pos: Vector2) -> void: spawn_point = pos)
					_add(flag, feet)
				"G":
					var plate := Plate.new()
					plate.reached.connect(_on_goal_reached)
					_add(plate, feet)
				"P":
					spawn_point = feet
				"%":
					pass  # dessiné par le passage secret (SecretArea)
				"R":
					var rare := Treasure.new()
					rare.kind = Treasure.Kind.RARE
					rare.rare_id = _level["rare"]
					_add(rare, center)
				"$":
					var spoon := Treasure.new()
					spoon.kind = Treasure.Kind.SPOON
					spoon.spoon_index = _spoon_index
					_spoon_index += 1
					_add(spoon, center)
				"k":
					_add(CrumbleBlock.new(), center)
				"j":
					_add(JellyPad.new(), center)
				"o":
					var corn := Popcorn.new()
					corn.pop_at = float(Levels.get_param(_level, "popcorn_at")) + (x % 5) * 0.006
					_add(corn, center)
				"H":
					var run := 1
					while _char_at(x + run, y) == "-":
						run += 1
					var mover := MovingPlatform.new()
					mover.from = Vector2(x * TILE, y * TILE)
					mover.to = Vector2((x + maxi(run - 2, 0)) * TILE, y * TILE)
					entities.add_child(mover)
				"V":
					var run := 1
					while _char_at(x, y + run) == "|":
						run += 1
					var lift := MovingPlatform.new()
					lift.from = Vector2(x * TILE, (y + run - 1) * TILE)
					lift.to = Vector2(x * TILE, y * TILE)
					entities.add_child(lift)
				_:
					if INGREDIENT_CHARS.has(ch):
						var ingredient: Node2D = INGREDIENT_SCENE.instantiate()
						ingredient.set("ingredient_id", INGREDIENT_CHARS[ch])
						_add(ingredient, center)
			x += 1

	player = PLAYER_SCENE.instantiate() as Player
	player.position = spawn_point
	player.died.connect(_on_player_died)
	entities.add_child(player)


## Cases couvertes par un passage secret : les « % » et les objets qu'ils entourent.
func _find_cover() -> void:
	_cover.clear()
	for y in _rows.size():
		var row: String = _rows[y]
		for x in row.length():
			if row[x] == "%":
				_cover[Vector2i(x, y)] = true
	var changed := true
	while changed:
		changed = false
		for y in _rows.size():
			var row: String = _rows[y]
			for x in row.length():
				var cell := Vector2i(x, y)
				if _cover.has(cell) or not HIDEABLE_CHARS.contains(row[x]):
					continue
				var hidden := true
				for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					var n := cell + d
					var below_map := n.y >= _rows.size()
					if not below_map and not _cover.has(n) and not SOLID_CHARS.contains(_char_at(n.x, n.y)):
						hidden = false
						break
				if hidden:
					_cover[cell] = true
					changed = true


## Un passage secret par groupe de cases couvertes voisines.
func _build_secrets() -> void:
	var left := _cover.duplicate()
	var index := 0
	var cells: Array[Vector2i] = []
	for start: Vector2i in _cover:
		if not left.has(start):
			continue
		cells.clear()
		var stack: Array[Vector2i] = [start]
		left.erase(start)
		while not stack.is_empty():
			var c: Vector2i = stack.pop_back()
			cells.append(c)
			for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				if left.has(c + d):
					left.erase(c + d)
					stack.append(c + d)
		var area := SecretArea.new()
		area.index = index
		area.cells = cells.duplicate()
		area.cover.tile_set = tiles.tile_set
		for c in cells:
			area.cover.set_cell(c, 0, _ground_atlas(c.x, c.y))
		decor.add_sibling(area)
		index += 1


## Murs invisibles aux bords gauche et droit : on ne sort pas du niveau par les côtés.
func _add_side_walls() -> void:
	for x: float in [-8.0, map_size.x * TILE + 8.0]:
		var wall := StaticBody2D.new()
		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(16, map_size.y * TILE + 800)
		shape.shape = rect
		wall.add_child(shape)
		wall.position = Vector2(x, map_size.y * TILE / 2.0 - 300)
		add_child(wall)


## Niveaux hauts : le décor lointain défile moins vite verticalement, pour
## ne jamais laisser voir son bord (il dépasse de 60 px de l'écran).
func _fit_parallax() -> void:
	var travel := maxf(map_size.y * TILE - 180.0, 1.0)
	for layer: String in ["Far", "Mid"]:
		var p := get_node(layer) as Parallax2D
		p.scroll_scale.y = minf(p.scroll_scale.y, BG_SLACK / travel)


## Pose une miette, un grain de riz… sur le plan de travail, de façon déterministe.
func _maybe_decor(x: int, y: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(x, y)) + int(_level.get("seed", 0)) * 7919 + int(_level.get("stage", 0))
	if rng.randf() > 0.3:
		return
	var total := 0
	for w: int in DECOR_WEIGHTS:
		total += w
	var pick := rng.randi_range(0, total - 1)
	var index := 0
	while pick >= DECOR_WEIGHTS[index]:
		pick -= DECOR_WEIGHTS[index]
		index += 1
	var sprite := Art.setup(Sprite2D.new(), Art.region(DECOR_TEXTURE, Rect2(index * TILE, 0, TILE, TILE)))
	sprite.flip_h = rng.randf() < 0.5
	sprite.position = Vector2(x * TILE + TILE / 2.0 + rng.randi_range(-3, 3), y * TILE - TILE / 2.0)
	decor.add_child(sprite)


func _add_hint(x: int, y: int, text: String) -> void:
	var hint := Node2D.new()
	hint.set_script(HINT_SCRIPT)
	hint.set("text", text)
	hint.position = Vector2(x * TILE + TILE / 2.0, (y + 1) * TILE)
	decor.add_child(hint)


func _add(node: Node2D, pos: Vector2) -> void:
	node.position = pos
	entities.add_child(node)


func _setup_camera() -> void:
	var cam := player.camera
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = map_size.x * TILE
	cam.limit_bottom = map_size.y * TILE
	cam.reset_smoothing()


# ------------------------------------------------------------- Mort / fin
func _on_player_died() -> void:
	deaths += 1
	await get_tree().create_timer(RESPAWN_DELAY).timeout
	if not _finished:
		player.respawn(spawn_point)


func _on_goal_reached() -> void:
	if _finished:
		return
	_finished = true
	var stars := GameState.stars_for_heat(heat)
	var found_rare := GameState.level_rare
	var new_spoons := GameState.level_spoons.size()
	GameState.finish_level(stars)
	player.set_physics_process(false)
	var text := "Servi ! Cuisson : %s\nNote : %d toque%s sur 3" % [
		HeatGauge.stage_name(heat), stars, "s" if stars > 1 else ""]
	if found_rare:
		text += "\n+ %s (rare) !" % Catalog.INGREDIENTS[_level["rare"]]["name"]
	if new_spoons > 0:
		text += "\n+ %d cuillère%s d'or" % [new_spoons, "s" if new_spoons > 1 else ""]
	if GameState.last_result.get("kind") == "won":
		text += "\nPartie gagnée ! Le butin rejoint le garde-manger."
	_show_banner(text)
	await get_tree().create_timer(2.6).timeout
	get_tree().change_scene_to_file(MAP_SCENE)


func _on_burnt() -> void:
	_finished = true
	GameState.lose_run("burnt")
	player.set_physics_process(false)
	player.shake(4.0)
	for i in 6:
		Fx.burst(entities, player.global_position + Vector2(randf_range(-60, 60), randf_range(-40, 10)), Fx.Kind.STEAM, 6)
	_show_banner("C'est brûlé !\nLa partie est perdue, et tout son butin avec…")
	await get_tree().create_timer(2.6).timeout
	get_tree().change_scene_to_file(MAP_SCENE)


## Partie abandonnée depuis le menu pause.
func _on_abandon() -> void:
	_finished = true
	GameState.lose_run("abandon")
	get_tree().change_scene_to_file(MAP_SCENE)


func _show_banner(text: String) -> void:
	banner_text.text = text
	banner.visible = true
