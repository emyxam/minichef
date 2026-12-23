class_name Room
extends Node2D
## Une salle du donjon : sol, murs, portes, obstacles, et son contenu.
## Salle de combat : les portes se ferment quand le chef entre, les ennemis
## arrivent par vagues ; une fois la salle nettoyée, les portes se rouvrent.
## Les ennemis contournent les obstacles grâce à un « champ de distances »
## recalculé régulièrement depuis la case du chef.

signal cleared(room: Room)

const T := Defs.TILE
const W := DungeonGen.CELL_W
const H := DungeonGen.CELL_H
## Décor de la brigade (hub) : obstacles indestructibles le long des murs.
const HUB_LAYOUT := [{"prop": 7, "cell": Vector2i(0, 0)}, {"prop": 6, "cell": Vector2i(24, 0)},
	{"prop": 9, "cell": Vector2i(25, 13)}]

var cell := Vector2i.ZERO
var kind := DungeonGen.Kind.COMBAT
var doors: Array[String] = []
var neighbours := {}          ## nom de porte -> Room
var layout: Array = []
var dist_from_start := 0
var floor_index := 0
var theme := "pantry"

var visited := false
var is_cleared := false
var in_combat := false
var enemies: Array[Node] = []

var _waves_left := 0
var _pending := 0             ## ennemis annoncés mais pas encore apparus
var _blocked := PackedByteArray()
var _flow := PackedInt32Array()
var _flow_t := 0.0
var _door_bodies := {}        ## nom -> CollisionShape2D
var _door_sprites := {}       ## nom -> Sprite2D
var _rng := RandomNumberGenerator.new()
var _caps: Node2D
var _content_n := 0           ## numérote les objets de la salle (clés de sauvegarde)


func setup(cell_in: Vector2i, data: Dictionary, floor_in: int, seed_value: int) -> void:
	cell = cell_in
	kind = data["kind"]
	doors = data["doors"]
	layout = data["layout"]
	dist_from_start = data["dist"]
	floor_index = floor_in
	theme = data.get("theme", Defs.FLOORS[floor_in]["theme"])
	position = Vector2(cell.x * W * T, cell.y * H * T)
	_rng.seed = hash([seed_value, floor_in, cell, "room"])
	is_cleared = kind != DungeonGen.Kind.COMBAT and kind != DungeonGen.Kind.BOSS


func _ready() -> void:
	y_sort_enabled = true
	visible = false
	var art := RoomArt.new()
	art.room = self
	art.z_index = -10
	add_child(art)
	_caps = RoomCaps.new()
	_caps.set("room", self)
	_caps.z_index = 6
	add_child(_caps)
	_build_walls()
	_build_doors()
	_blocked = DungeonGen.blocked_grid([])
	for p: Dictionary in layout:
		_add_prop(p["prop"], p["cell"])
	_build_content()


# ------------------------------------------------------------------- repères
func interior_rect() -> Rect2:
	return Rect2(global_position + Vector2(DungeonGen.INNER_ORIGIN) * T, Vector2(DungeonGen.INNER_W, DungeonGen.INNER_H) * T)


func cell_rect() -> Rect2:
	return Rect2(global_position, Vector2(W, H) * T)


func interior_center() -> Vector2:
	return interior_rect().get_center()


func tile_of(pos: Vector2) -> Vector2i:
	var local := (pos - interior_rect().position) / T
	return Vector2i(floori(local.x), floori(local.y))


func tile_center(tile: Vector2i) -> Vector2:
	return interior_rect().position + (Vector2(tile) + Vector2(0.5, 0.5)) * T


func _inside(tile: Vector2i) -> bool:
	return tile.x >= 0 and tile.y >= 0 and tile.x < DungeonGen.INNER_W and tile.y < DungeonGen.INNER_H


func is_free(tile: Vector2i) -> bool:
	return _inside(tile) and _blocked[tile.y * DungeonGen.INNER_W + tile.x] == 0


# ------------------------------------------------------------------- murs
## Segments de mur, en cases locales : Rect2i.
func wall_rects() -> Array[Rect2i]:
	var out: Array[Rect2i] = []
	var dc := DungeonGen.DOOR_COLS
	var dr := DungeonGen.DOOR_ROWS
	# Haut (dessus + face : rangées 0 à 2)
	if doors.has("up"):
		out.append(Rect2i(0, 0, dc.x, 3))
		out.append(Rect2i(dc.y + 1, 0, W - dc.y - 1, 3))
	else:
		out.append(Rect2i(0, 0, W, 3))
	# Bas
	if doors.has("down"):
		out.append(Rect2i(0, H - 1, dc.x, 1))
		out.append(Rect2i(dc.y + 1, H - 1, W - dc.y - 1, 1))
	else:
		out.append(Rect2i(0, H - 1, W, 1))
	# Côtés (rangées 3 à H-2)
	for side in ["left", "right"]:
		var x := 0 if side == "left" else W - 1
		if doors.has(side):
			out.append(Rect2i(x, 3, 1, dr.x - 3))
			out.append(Rect2i(x, dr.y + 1, 1, H - 2 - dr.y))
		else:
			out.append(Rect2i(x, 3, 1, H - 4))
	return out


func _build_walls() -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	for r in wall_rects():
		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(r.size) * T
		shape.shape = rect
		shape.position = (Vector2(r.position) + Vector2(r.size) / 2.0) * T
		body.add_child(shape)


func door_rect(name: String) -> Rect2i:
	var dc := DungeonGen.DOOR_COLS
	var dr := DungeonGen.DOOR_ROWS
	match name:
		"up": return Rect2i(dc.x, 0, dc.y - dc.x + 1, 3)
		"down": return Rect2i(dc.x, H - 1, dc.y - dc.x + 1, 1)
		"left": return Rect2i(0, dr.x, 1, dr.y - dr.x + 1)
		_: return Rect2i(W - 1, dr.x, 1, dr.y - dr.x + 1)


func _build_doors() -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	for name in doors:
		var r := door_rect(name)
		var px := Rect2(Vector2(r.position) * T, Vector2(r.size) * T)
		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = px.size
		shape.shape = rect
		shape.position = px.get_center()
		shape.disabled = true
		body.add_child(shape)
		_door_bodies[name] = shape
		var s := Sprite2D.new()
		if name == "up":
			s.texture = Spr.region("doors", Rect2(0, 0, 48, 32))
			s.scale = Art.DOWN * Vector2(px.size.x / 48.0, px.size.y / 32.0)
			s.z_index = -4
		else:
			s.texture = Spr.region("doors", Rect2(48, 0, 16, 48))
			if name == "down":
				s.rotation = PI / 2.0
				s.scale = Art.DOWN * Vector2(px.size.y / 16.0, px.size.x / 48.0)
			else:
				s.scale = Art.DOWN * Vector2(px.size.x / 16.0, px.size.y / 48.0)
			s.z_index = 6
		s.position = px.get_center()
		s.visible = false
		add_child(s)
		_door_sprites[name] = s


func set_doors_closed(closed: bool) -> void:
	for name: String in _door_bodies:
		(_door_bodies[name] as CollisionShape2D).set_deferred("disabled", not closed)
		var s: Sprite2D = _door_sprites[name]
		s.visible = true
		var tw := create_tween()
		if closed:
			s.modulate.a = 0.0
			tw.tween_property(s, "modulate:a", 1.0, 0.18)
		else:
			tw.tween_property(s, "modulate:a", 0.0, 0.25)
			tw.tween_callback(func() -> void: s.visible = false)
	World.current.sfx("door")


## Repère au-dessus des portes qui mènent au boss.
func mark_boss_doors() -> void:
	for name in doors:
		var n: Room = neighbours.get(name)
		if n == null or n.kind != DungeonGen.Kind.BOSS:
			continue
		var icon := Sprite2D.new()
		icon.texture = Spr.icon(Spr.Ui.BOSS)
		icon.scale = Art.DOWN
		icon.z_index = 7
		var r := door_rect(name)
		var c := (Vector2(r.position) + Vector2(r.size) / 2.0) * T
		match name:
			"up": c.y = 8
			"down": c.y = H * T - 8
		icon.position = c
		add_child(icon)


# --------------------------------------------------------------- obstacles
func _add_prop(index: int, c: Vector2i) -> Prop:
	var prop := Prop.new()
	prop.setup(index, c, self)
	var size: Vector2i = Spr.PROPS[index]["size"]
	var local := (Vector2(DungeonGen.INNER_ORIGIN) + Vector2(c) + Vector2(size.x / 2.0, size.y)) * T
	prop.position = local
	add_child(prop)
	for y in range(c.y, c.y + size.y):
		for x in range(c.x, c.x + size.x):
			_blocked[y * DungeonGen.INNER_W + x] = 1
	return prop


func prop_broken(prop: Prop) -> void:
	var size: Vector2i = Spr.PROPS[prop.index]["size"]
	for y in range(prop.cell.y, prop.cell.y + size.y):
		for x in range(prop.cell.x, prop.cell.x + size.x):
			_blocked[y * DungeonGen.INNER_W + x] = 0
	_flow_t = 0.0


# ---------------------------------------------------------------- contenu
## Ajoute un objet de la salle. Chaque objet reçoit une clé stable (salle +
## numéro d'ordre) : à la reprise au frigo, les objets déjà utilisés sont
## retirés (ou montrés ouverts), les armes échangées remises.
func _add_content(it: Interactable) -> void:
	it.key = "%d,%d:%d" % [cell.x, cell.y, _content_n]
	_content_n += 1
	var used: Dictionary = World.current.floor_state["used"] if World.current else {}
	if used.has(it.key):
		var v: String = used[it.key]
		if v != "":
			it.item = v
		elif it.kind in [Interactable.Kind.CHEST, Interactable.Kind.CLOCHE, Interactable.Kind.SAVE]:
			it.used = true
		else:
			it.free()
			return
	add_child(it)


func _build_content() -> void:
	var c := interior_center() - global_position
	match kind:
		DungeonGen.Kind.START:
			if floor_index == 0:
				_floor_text(c + Vector2(0, 26), "ZQSD / WASD : courir    Souris : viser    Clic gauche : tirer")
				_floor_text(c + Vector2(0, 40), "Espace / clic droit : glissade (invincible)    E : interagir    Tab / molette / 1-2-3 : changer d'arme")
				_floor_text(c + Vector2(0, 62), "Le plat du jour cuit : bats le boss de l'étage avant qu'il ne brûle !")
			else:
				_floor_text(c + Vector2(0, -80), Defs.FLOORS[floor_index]["name"])
				_add_content(Interactable.create(Interactable.Kind.SAVE, c + Vector2(0, -26)))
				_floor_text(c + Vector2(0, 14), "Frigo : sauvegarde la partie (une seule fois)")
		DungeonGen.Kind.SAVE:
			_add_content(Interactable.create(Interactable.Kind.SAVE, c + Vector2(0, -26)))
			_floor_text(c + Vector2(0, -80), "Le frigo de la brigade")
			_floor_text(c + Vector2(0, 14), "Sauvegarde avant le boss : en cas de KO, tu reprendras ici (une seule fois)")
		DungeonGen.Kind.HUB:
			_build_hub(c)
		DungeonGen.Kind.TREASURE:
			_add_content(Interactable.create(Interactable.Kind.CLOCHE, c + Vector2(-44, 0)))
			var pool := Game.weapon_pool().filter(func(w: String) -> bool: return not Game.weapons.has(w))
			if pool.is_empty():
				_add_content(Interactable.create(Interactable.Kind.CHEST, c + Vector2(44, 0)))
			else:
				_add_content(Interactable.create(Interactable.Kind.WEAPON, c + Vector2(44, 0), pool[_rng.randi_range(0, pool.size() - 1)]))
			_floor_text(c + Vector2(0, -40), "Trésor")
		DungeonGen.Kind.SHOP:
			var items: Array[String] = ["heart", "bonus"]
			var pool := Game.weapon_pool().filter(func(w: String) -> bool: return not Game.weapons.has(w))
			items.append(pool[_rng.randi_range(0, pool.size() - 1)] if not pool.is_empty() and _rng.randf() < 0.6 else "rare")
			for i in items.size():
				var id := items[i]
				var price: int = Defs.SHOP_PRICES.get(id, Defs.SHOP_PRICES["weapon"])
				var pos := Vector2((DungeonGen.INNER_ORIGIN.x + 9 + i * 4) * T, (DungeonGen.INNER_ORIGIN.y + 6.5) * T)
				_add_content(Interactable.create(Interactable.Kind.SHOP, pos, id, price))
			_floor_text(Vector2((DungeonGen.INNER_ORIGIN.x + 13) * T, (DungeonGen.INNER_ORIGIN.y + 3.2) * T), "Épicerie fine")


## La brigade : postes de la cuisine de départ et mannequins d'entraînement.
func _build_hub(c: Vector2) -> void:
	_floor_text(c + Vector2(0, -104), "La Brigade")
	var stations := [[Interactable.Kind.COOKBOOK, -150, "Recettes"], [Interactable.Kind.RACK, -86, "Râtelier"],
		[Interactable.Kind.BOARD, -20, "Service"], [Interactable.Kind.CONTINUE, 56, "Frigo"]]
	for st: Array in stations:
		add_child(Interactable.create(st[0], c + Vector2(st[1], -50)))
		_floor_text(c + Vector2(st[1], -40), st[2])
	add_child(Interactable.create(Interactable.Kind.LIFT, c + Vector2(136, 34)))
	_floor_text(c + Vector2(136, 64), "Monte-charge : partie au hasard")
	for i in 2:
		var d := Dummy.new()
		d.room = self
		d.position = c + Vector2(-140 + i * 46, 50 + i * 8)
		enemies.append(d)
		add_child(d)
	_floor_text(c + Vector2(-117, 82), "Mannequins : essaie tes armes")
	_floor_text(c + Vector2(0, 100), "ZQSD courir · Souris viser · Clic tirer · Espace glisser · E interagir · Tab / 1-2-3 arme")


func _floor_text(pos: Vector2, text: String) -> void:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 7)
	l.add_theme_color_override("font_color", Color(1, 0.97, 0.9, 0.85))
	l.add_theme_color_override("font_outline_color", Color(0.17, 0.11, 0.18, 0.8))
	l.add_theme_constant_override("outline_size", 3)
	l.size = Vector2(400, 12)
	l.position = pos - Vector2(200, 6)
	l.z_index = -8
	add_child(l)


# ------------------------------------------------------------------ combat
func enter() -> void:
	if not visited:
		visited = true
	visible = true
	for n: Room in neighbours.values():
		if is_cleared:
			n.visible = true


## Reprise au frigo : salle déjà nettoyée (portes ouvertes, voisines visibles).
func restore_cleared() -> void:
	is_cleared = true
	if visited:
		visible = true
		for n: Room in neighbours.values():
			n.visible = true
	if kind == DungeonGen.Kind.BOSS:
		_boss_rewards()


func check_trigger(player: Player) -> void:
	if is_cleared or in_combat:
		return
	if interior_rect().grow(-14).has_point(player.global_position):
		_start_combat()


func _start_combat() -> void:
	in_combat = true
	set_doors_closed(true)
	if kind == DungeonGen.Kind.BOSS:
		var b := Boss.new()
		b.setup_boss(floor_index, self)
		b.position = interior_center() - global_position + Vector2(0, -40)
		_register(b)
		World.current.boss_started(b)
		_waves_left = 0
	else:
		var fdata: Dictionary = Defs.FLOORS[floor_index]
		_waves_left = _rng.randi_range(1, int(fdata["waves"]))
		if dist_from_start <= 1:
			_waves_left = 1
		_spawn_wave()


func _spawn_wave() -> void:
	_waves_left -= 1
	var fdata: Dictionary = Defs.FLOORS[floor_index]
	var budget_range: Array = fdata["budget"]
	var budget := _rng.randi_range(int(budget_range[0]), int(budget_range[1])) + mini(dist_from_start / 3, 2)
	var pool: Array = fdata["enemies"]
	var spots := _spawn_spots()
	var guard := 0
	while budget > 0 and guard < 50 and not spots.is_empty():
		guard += 1
		var k: String = pool[_rng.randi_range(0, pool.size() - 1)]
		var cost: int = Defs.ENEMIES[k]["cost"]
		if cost > budget:
			continue
		budget -= cost
		var spot: Vector2 = spots.pop_at(_rng.randi_range(0, spots.size() - 1))
		_announce(k, spot)


func _spawn_spots() -> Array[Vector2]:
	var out: Array[Vector2] = []
	var p := World.current.player
	for y in range(1, DungeonGen.INNER_H - 1):
		for x in range(1, DungeonGen.INNER_W - 1):
			var t := Vector2i(x, y)
			if not is_free(t):
				continue
			var pos := tile_center(t)
			if p and pos.distance_to(p.global_position) < 90.0:
				continue
			out.append(pos)
	return out


## Cercle d'annonce, puis l'ennemi apparaît.
func _announce(k: String, pos: Vector2) -> void:
	_pending += 1
	var mark := SpawnMark.new()
	mark.position = pos - global_position
	add_child(mark)
	World.current.sfx("spawn")
	await get_tree().create_timer(0.7, false).timeout
	if not is_instance_valid(mark):
		return
	mark.queue_free()
	_pending -= 1
	spawn_enemy(k, pos)


func spawn_enemy(k: String, pos: Vector2) -> Enemy:
	var e := Enemy.new()
	e.setup(k, self, float(Defs.FLOORS[floor_index]["hp_mult"]))
	e.position = pos - global_position
	_register(e)
	return e


func _register(e: Enemy) -> void:
	enemies.append(e)
	e.killed.connect(_on_enemy_killed)
	add_child(e)


func _on_enemy_killed(e: Enemy) -> void:
	enemies.erase(e)
	if e is Boss:
		_finish_boss()
		return
	if not in_combat:
		return
	var alive := 0
	for other: Node in enemies:
		if (other as Enemy).alive:
			alive += 1
	if _pending > 0:
		return
	if alive == 0:
		if _waves_left > 0:
			_spawn_wave()
		else:
			_finish()
	elif alive <= 1 and _waves_left > 0:
		_spawn_wave()


func _finish() -> void:
	in_combat = false
	is_cleared = true
	set_doors_closed(false)
	World.current.room_cleared(self)
	for n: Room in neighbours.values():
		n.visible = true
	cleared.emit(self)


func _finish_boss() -> void:
	for e: Node in enemies.duplicate():
		if is_instance_valid(e) and (e as Enemy).alive:
			(e as Enemy)._die(false)
	enemies.clear()
	await get_tree().create_timer(1.0, false).timeout
	in_combat = false
	is_cleared = true
	set_doors_closed(false)
	_boss_rewards()
	World.current.boss_defeated(self)
	cleared.emit(self)


func _boss_rewards() -> void:
	var c := interior_center() - global_position
	add_child(Interactable.create(Interactable.Kind.TRAPDOOR, c + Vector2(0, 8)))
	_add_content(Interactable.create(Interactable.Kind.CLOCHE, c + Vector2(-48, 8)))
	_add_content(Interactable.create(Interactable.Kind.HEART_UP, c + Vector2(48, 8)))


func _physics_process(delta: float) -> void:
	if not in_combat:
		return
	_flow_t -= delta
	if _flow_t <= 0.0:
		_flow_t = 0.25
		_compute_flow()


# ------------------------------------------------------- champ de distances
func _compute_flow() -> void:
	var p := World.current.player
	if p == null:
		return
	var n := DungeonGen.INNER_W * DungeonGen.INNER_H
	_flow.resize(n)
	_flow.fill(-1)
	var start := tile_of(p.global_position)
	start = Vector2i(clampi(start.x, 0, DungeonGen.INNER_W - 1), clampi(start.y, 0, DungeonGen.INNER_H - 1))
	var queue: Array[Vector2i] = [start]
	_flow[start.y * DungeonGen.INNER_W + start.x] = 0
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		var d := _flow[c.y * DungeonGen.INNER_W + c.x]
		for dir: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var nb := c + dir
			if not is_free(nb):
				continue
			var i := nb.y * DungeonGen.INNER_W + nb.x
			if _flow[i] >= 0:
				continue
			_flow[i] = d + 1
			queue.append(nb)


func flow_dir(from: Vector2, target: Vector2) -> Vector2:
	var direct := (target - from).normalized()
	if _flow.is_empty():
		return direct
	var t := tile_of(from)
	if not _inside(t):
		return direct
	var here := _flow[t.y * DungeonGen.INNER_W + t.x]
	if here <= 1:
		return direct
	var best := t
	var best_d := here
	for dir: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN,
			Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
		var nb := t + dir
		if not is_free(nb):
			continue
		if dir.x != 0 and dir.y != 0 and (not is_free(t + Vector2i(dir.x, 0)) or not is_free(t + Vector2i(0, dir.y))):
			continue
		var d := _flow[nb.y * DungeonGen.INNER_W + nb.x]
		if d >= 0 and d < best_d:
			best_d = d
			best = nb
	if best == t:
		return direct
	return (tile_center(best) - from).normalized()


# =================================================================== dessin
class RoomArt extends Node2D:
	## Sol, face avant des murs du haut, ombres au pied des murs.
	var room: Room

	func _ready() -> void:
		texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED

	func _draw() -> void:
		var floor_tex := Spr.tex("floor_" + room.theme)
		var wall_tex := Spr.tex("wall_" + room.theme)
		var k := Art.SCALE
		draw_set_transform(Vector2.ZERO, 0.0, Art.DOWN)
		draw_texture_rect(floor_tex, Rect2(Vector2.ZERO, Vector2(W, H) * T * k), true)
		# Face des murs du haut (rangées 1-2), sauf l'ouverture de porte
		var dc := DungeonGen.DOOR_COLS
		var spans: Array[Vector2i] = []
		if room.doors.has("up"):
			spans = [Vector2i(1, dc.x), Vector2i(dc.y + 1, W - 1)]
		else:
			spans = [Vector2i(1, W - 1)]
		for s in spans:
			draw_texture_rect(wall_tex, Rect2(Vector2(s.x * T, T) * k, Vector2((s.y - s.x) * T, 2 * T) * k), true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var ink := Color(0.1, 0.06, 0.09)
		# Ombre portée sous le mur du haut et le long des murs de côté
		var top := 3.0 * T
		_grad(Rect2(T, top, (W - 2) * T, 14), Color(ink, 0.45), Color(ink, 0.0), true)
		_grad(Rect2(T, top, 10, (H - 4) * T), Color(ink, 0.3), Color(ink, 0.0), false)
		_grad(Rect2((W - 1) * T - 10, top, 10, (H - 4) * T), Color(ink, 0.0), Color(ink, 0.3), false)
		# Ouverture de la porte du haut : montants sombres
		if room.doors.has("up"):
			for x: int in [dc.x, dc.y + 1]:
				draw_rect(Rect2(x * T - 1, T, 2, 2 * T), Color(ink, 0.7))
		# Vignettage léger aux coins
		var tint: Color = Defs.FLOORS[room.floor_index]["tint"]
		if tint != Color(1, 1, 1):
			draw_rect(Rect2(Vector2.ZERO, Vector2(W, H) * T), Color(tint.r, tint.g, tint.b, 0.06))

	func _grad(r: Rect2, a: Color, b: Color, vertical: bool) -> void:
		var pts := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
		var cols := PackedColorArray([a, a, b, b]) if vertical else PackedColorArray([a, b, b, a])
		draw_polygon(pts, cols)


class RoomCaps extends Node2D:
	## Dessus des murs, avec un liseré clair côté sol et un contour sombre.
	var room: Room

	func _ready() -> void:
		texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED

	func _draw() -> void:
		var cap := Spr.tex("cap_" + room.theme)
		var k := Art.SCALE
		var ink := Color(0.1, 0.06, 0.09)
		var rects: Array[Rect2] = []
		for r in room.wall_rects():
			var px := Rect2(Vector2(r.position) * T, Vector2(r.size) * T)
			if r.position.y == 0:
				px.size.y = T   # seul le dessus du mur du haut ; la face est dessinée au sol
			rects.append(px)
		# Coins du haut : les colonnes de côté couvrent aussi la hauteur de la face.
		rects.append(Rect2(0, T, T, 2 * T))
		rects.append(Rect2((W - 1) * T, T, T, 2 * T))
		draw_set_transform(Vector2.ZERO, 0.0, Art.DOWN)
		for px in rects:
			draw_texture_rect(cap, Rect2(px.position * k, px.size * k), true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		for px in rects:
			draw_rect(px, Color(ink, 0.85), false, 1.0)
			draw_rect(px.grow(-1.5), Color(1, 1, 1, 0.08), false, 1.0)


class SpawnMark extends Node2D:
	## Cercle qui annonce l'arrivée d'un ennemi.
	var _t := 0.0

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var k := clampf(_t / 0.7, 0.0, 1.0)
		draw_circle(Vector2.ZERO, 3.0 + 7.0 * k, Color(1, 0.35, 0.3, 0.25 + 0.3 * k))
		draw_arc(Vector2.ZERO, 11.0 - 5.0 * k, 0.0, TAU, 24, Color(1, 0.85, 0.5, 0.9), 1.2)
