class_name Hud
extends CanvasLayer
## Interface en jeu, dessinée à la main (une seule Control) :
## cœurs, pièces, ingrédients, plat du jour, mini-carte, arme, bonus, vie du boss,
## viseur. Les annonces (bannière, messages) sont des Label animés.

const INK := Color(0.17, 0.11, 0.18)
const CREAM := Color(1, 0.97, 0.9)
const TEAL := Color(0.18, 0.71, 0.66)
const GOLD := Color(1, 0.82, 0.25)

var world: World
var _draw_node: Control
var _banner: Label
var _banner_sub: Label
var _toasts: VBoxContainer
var _fade: ColorRect
var _boss: Boss
var _boss_ratio := 1.0
var _map_dirty := true


func setup(w: World) -> void:
	world = w
	layer = 5
	_draw_node = HudDraw.new()
	_draw_node.set("hud", self)
	_draw_node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_draw_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_draw_node)
	_banner = _label(20, CREAM)
	_banner.position = Vector2(0, 62)
	_banner.size = Vector2(480, 30)
	_banner_sub = _label(8, Color(1, 0.92, 0.75))
	_banner_sub.position = Vector2(40, 90)
	_banner_sub.size = Vector2(400, 24)
	_banner_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_banner.modulate.a = 0.0
	_banner_sub.modulate.a = 0.0
	_toasts = VBoxContainer.new()
	_toasts.position = Vector2(90, 196)
	_toasts.size = Vector2(300, 40)
	_toasts.alignment = BoxContainer.ALIGNMENT_END
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_toasts)
	_fade = ColorRect.new()
	_fade.color = Color(0.05, 0.03, 0.05, 1.0)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 0.0, 0.45)


func _label(size: int, color: Color) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", INK)
	l.add_theme_constant_override("outline_size", 5 if size > 12 else 3)
	if size > 12:
		l.add_theme_font_override("font", preload("res://assets/fonts/fredoka.ttf"))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


func _process(_delta: float) -> void:
	_draw_node.queue_redraw()


func refresh_map() -> void:
	_map_dirty = true


var _banner_tweens: Array[Tween] = []


func banner(title: String, sub := "") -> void:
	_banner.text = title
	_banner_sub.text = sub
	clear_banner()
	for l: Label in [_banner, _banner_sub]:
		var tw := l.create_tween()
		_banner_tweens.append(tw)
		tw.tween_property(l, "modulate:a", 1.0, 0.25)
		tw.tween_interval(2.6)
		tw.tween_property(l, "modulate:a", 0.0, 0.6)


func clear_banner() -> void:
	for tw in _banner_tweens:
		if tw.is_valid():
			tw.kill()
	_banner_tweens.clear()
	_banner.modulate.a = 0.0
	_banner_sub.modulate.a = 0.0


func toast(text: String, icon: Texture2D = null) -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if icon:
		var r := Art.icon(icon, Vector2(12, 12))
		row.add_child(r)
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 8)
	l.add_theme_color_override("font_outline_color", INK)
	l.add_theme_constant_override("outline_size", 3)
	row.add_child(l)
	_toasts.add_child(row)
	if _toasts.get_child_count() > 3:
		_toasts.get_child(0).queue_free()
	var tw := row.create_tween()
	tw.tween_interval(2.4)
	tw.tween_property(row, "modulate:a", 0.0, 0.5)
	tw.tween_callback(row.queue_free)


func show_boss(b: Boss) -> void:
	_boss = b
	_boss_ratio = 1.0
	b.health_changed.connect(func(r: float) -> void: _boss_ratio = r)


func hide_boss() -> void:
	_boss = null


func fade(to_black: bool) -> void:
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0 if to_black else 0.0, 0.45)
	await tw.finished


class HudDraw extends Control:
	var hud: Hud

	func _draw() -> void:
		if hud == null or hud.world == null:
			return
		var font := get_theme_default_font()
		if hud.world.hub:
			_weapon(font)
			_pantry(font)
			_crosshair()
			return
		_hearts()
		_resources(font)
		_dish(font)
		_minimap()
		_weapon(font)
		_bonuses()
		_boss_bar(font)
		_crosshair()

	func _icon(index: int, pos: Vector2, size := 12.0, mod := Color.WHITE) -> void:
		draw_texture_rect(Spr.icon(index), Rect2(pos, Vector2(size, size)), false, mod)

	func _text(font: Font, pos: Vector2, text: String, size := 8, color := Hud.CREAM, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
		draw_string_outline(font, pos, text, align, width, size, 3, Hud.INK)
		draw_string(font, pos, text, align, width, size, color)

	func _hearts() -> void:
		var n := mini(ceili(Game.max_hp / 2.0), 16)
		for i in n:
			var v := Game.hp - i * 2
			var idx := Spr.Ui.HEART if v >= 2 else (Spr.Ui.HEART_HALF if v == 1 else Spr.Ui.HEART_EMPTY)
			_icon(idx, Vector2(6 + i * 13, 5), 13.0)

	func _resources(font: Font) -> void:
		_icon(Spr.Ui.COIN, Vector2(6, 20), 11.0)
		_text(font, Vector2(19, 29), str(Game.coins), 9, Hud.GOLD)
		var total := 0
		for id: String in Game.loot:
			total += int(Game.loot[id])
		_icon(Spr.Ui.BASKET, Vector2(44, 19), 12.0)
		_text(font, Vector2(58, 29), str(total), 9)

	func _dish(font: Font) -> void:
		var w := hud.world
		var ratio := clampf(w.cook_elapsed / w.cook_time, 0.0, 1.0)
		var x := 175.0
		var y := 8.0
		var bw := 130.0
		_icon(Spr.Ui.FLAME, Vector2(x - 14, y - 4), 12.0)
		draw_rect(Rect2(x - 1, y - 1, bw + 2, 7), Hud.INK)
		draw_rect(Rect2(x, y, bw, 5), Color(0.25, 0.18, 0.2))
		var col := Color(0.55, 0.85, 0.4).lerp(Color(1, 0.6, 0.2), clampf(ratio * 1.6, 0, 1)).lerp(Color(0.9, 0.2, 0.15), clampf(ratio * 2.0 - 1.0, 0, 1))
		if not w.dish_done or ratio >= 1.0:
			draw_rect(Rect2(x, y, bw * ratio, 5), col)
		draw_rect(Rect2(x, y, bw * ratio, 1.5), Color(1, 1, 1, 0.3))
		var label: String = Game.floor_data()["dish"]
		if w.dish_done:
			label = ("Servi : " if not Game.enraged else "Brûlé : ") + label
		else:
			label += " · %d s" % ceili(w.cook_time - w.cook_elapsed)
		_text(font, Vector2(x, y + 15), label, 7, Hud.CREAM if not Game.enraged else Color(1, 0.55, 0.45), HORIZONTAL_ALIGNMENT_CENTER, bw)

	func _minimap() -> void:
		var w := hud.world
		var size: Vector2i = w.plan["size"]
		var cell := Vector2(9, 6)
		var gap := 2.0
		var origin := Vector2(474 - size.x * (cell.x + gap), 6)
		draw_rect(Rect2(origin - Vector2(4, 3), Vector2(size) * (cell + Vector2(gap, gap)) + Vector2(6, 5)), Color(0.08, 0.05, 0.08, 0.55))
		for c: Vector2i in w.rooms:
			var r: Room = w.rooms[c]
			if not r.visible:
				continue
			var p := origin + Vector2(c) * (cell + Vector2(gap, gap))
			for name: String in r.doors:
				var n: Room = r.neighbours[name]
				if n.visible:
					var d: Vector2 = Vector2(DungeonGen.DIRS[name])
					draw_line(p + cell / 2.0, p + cell / 2.0 + d * (cell + Vector2(gap, gap)) / 2.0, Color(0.9, 0.85, 0.8, 0.6), 1.0)
		for c: Vector2i in w.rooms:
			var r: Room = w.rooms[c]
			if not r.visible:
				continue
			var p := origin + Vector2(c) * (cell + Vector2(gap, gap))
			var col := Color(0.95, 0.9, 0.82) if r.visited else Color(0.5, 0.45, 0.45)
			if r == w.room:
				col = Hud.TEAL
			draw_rect(Rect2(p, cell), col)
			draw_rect(Rect2(p, cell), Hud.INK, false, 1.0)
			var icon := -1
			match r.kind:
				DungeonGen.Kind.BOSS: icon = Spr.Ui.BOSS
				DungeonGen.Kind.TREASURE: icon = Spr.Ui.CHEST
				DungeonGen.Kind.SHOP: icon = Spr.Ui.SHOP
			if icon >= 0:
				_icon(icon, p + cell / 2.0 - Vector2(4.5, 4.5), 9.0)
			elif r.kind == DungeonGen.Kind.SAVE:
				draw_texture_rect(Spr.cell("hub", Spr.Hub.FRIDGE, 0, Spr.HUB), Rect2(p + cell / 2.0 - Vector2(6, 7), Vector2(12, 12)), false)

	func _weapon(font: Font) -> void:
		var box := Rect2(6, 238, 118, 26)
		draw_rect(box, Color(0.08, 0.05, 0.08, 0.6))
		draw_rect(box, Color(1, 1, 1, 0.15), false, 1.0)
		var id := Game.weapon()
		draw_texture_rect(Spr.weapon_icon(id), Rect2(box.position + Vector2(3, 3), Vector2(36, 18)), false)
		_text(font, box.position + Vector2(42, 11), Defs.WEAPONS[id]["name"], 7)
		# Emplacements : 1-2-3, l'arme en main encadrée.
		for i in Defs.WEAPON_SLOTS:
			var slot := Rect2(box.position + Vector2(42 + i * 25, 13), Vector2(23, 11))
			draw_rect(slot, Color(1, 1, 1, 0.08))
			if i < Game.weapons.size():
				var mod := Color.WHITE if i == Game.weapon_slot else Color(1, 1, 1, 0.5)
				draw_texture_rect(Spr.weapon_icon(Game.weapons[i]), Rect2(slot.position + Vector2(1, 0.5), Vector2(20, 10)), false, mod)
			draw_rect(slot, Hud.GOLD if i == Game.weapon_slot else Color(1, 1, 1, 0.2), false, 1.0)
			_text(font, slot.position + Vector2(1, 6), str(i + 1), 5, Color(1, 1, 1, 0.55))

	func _pantry(font: Font) -> void:
		var x := 132.0
		draw_rect(Rect2(x - 3, 244, 230, 18), Color(0.08, 0.05, 0.08, 0.6))
		for id: String in Defs.COMMON_INGREDIENTS + Defs.RARE_INGREDIENTS:
			draw_texture_rect(Catalog.ingredient_icon(id), Rect2(x, 247, 12, 12), false, Color.WHITE if Game.pantry.get(id, 0) > 0 else Color(1, 1, 1, 0.45))
			_text(font, Vector2(x + 13, 257), str(Game.pantry.get(id, 0)), 7)
			x += 28.0

	func _bonuses() -> void:
		var x := 474.0
		var y := 252.0
		for i in Game.bonuses.size():
			var id := Game.bonuses[Game.bonuses.size() - 1 - i]
			x -= 13.0
			if x < 330.0:
				x = 461.0
				y -= 13.0
			draw_texture_rect(Spr.bonus_icon(id), Rect2(x, y, 12, 12), false)

	func _boss_bar(font: Font) -> void:
		if hud._boss == null:
			return
		var bw := 220.0
		var x := 240.0 - bw / 2.0
		var y := 222.0
		_text(font, Vector2(x, y - 3), hud._boss.bdata["name"], 8, Color(1, 0.85, 0.75), HORIZONTAL_ALIGNMENT_CENTER, bw)
		draw_rect(Rect2(x - 1, y - 1, bw + 2, 8), Hud.INK)
		draw_rect(Rect2(x, y, bw, 6), Color(0.3, 0.1, 0.12))
		draw_rect(Rect2(x, y, bw * hud._boss_ratio, 6), Color(0.9, 0.22, 0.2))
		draw_rect(Rect2(x, y, bw * hud._boss_ratio, 2), Color(1, 1, 1, 0.3))

	func _crosshair() -> void:
		if Input.mouse_mode != Input.MOUSE_MODE_HIDDEN:
			return
		var m := get_local_mouse_position()
		_icon(Spr.Ui.CROSSHAIR, m - Vector2(7, 7), 14.0)
