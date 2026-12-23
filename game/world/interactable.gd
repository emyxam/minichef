class_name Interactable
extends Node2D
## Élément qu'on active avec « Interagir » quand on est à côté :
##   CHEST    : coffre (arme ou poignée de pièces)
##   CLOCHE   : cloche de service, choisir 1 bonus parmi 3
##   WEAPON   : arme posée au sol, à prendre (l'arme tenue est posée à la place
##              quand les emplacements sont pleins)
##   SHOP     : article de l'épicerie (cœur, bonus, arme, ingrédient rare) contre des pièces
##   TRAPDOOR : trappe vers l'étage suivant
##   HEART_UP : réceptacle de cœur (+1 cœur maximum)
##   SAVE     : frigo, point de sauvegarde (une seule fois)
## Dans la brigade (hub) :
##   LIFT     : monte-charge, lance une partie au hasard
##   CONTINUE : frigo de la brigade, reprend la partie sauvegardée
##   COOKBOOK : livre de recettes (la cuisine)
##   RACK     : râtelier, choix de l'arme de départ
##   BOARD    : tableau de service (statistiques)

enum Kind { CHEST, CLOCHE, WEAPON, SHOP, TRAPDOOR, HEART_UP, SAVE, LIFT, CONTINUE, COOKBOOK, RACK, BOARD }

const RANGE := 20.0

var kind := Kind.CHEST
var item := ""            ## arme, ou article de l'épicerie
var price := 0
var used := false
var key := ""             ## clé de sauvegarde (objets posés par la salle) ; "" sinon
var extra_range := 0.0    ## les grands objets s'activent d'un peu plus loin
var _sprite: Sprite2D
var _item_sprite: Sprite2D
var _label: Label
var _t := 0.0
var _rare := ""


static func create(kind_in: int, pos: Vector2, item_in := "", price_in := 0) -> Interactable:
	var it := Interactable.new()
	it.kind = kind_in as Kind
	it.item = item_in
	it.price = price_in
	it.position = pos
	return it


func _ready() -> void:
	var shadow := Spr.shadow(20)
	shadow.z_index = -2
	add_child(shadow)
	match kind:
		Kind.CHEST:
			_sprite = Spr.sprite("chest", 2, 1, Vector2(0, -9))
		Kind.CLOCHE:
			_sprite = Spr.sprite("cloche", 2, 1, Vector2(0, -10))
		Kind.TRAPDOOR:
			_sprite = Spr.sprite("trapdoor", 2, 1, Vector2(0, -2))
			_sprite.frame = 1
			_sprite.z_index = -3
			shadow.visible = false
		Kind.WEAPON:
			_item_sprite = Spr.sprite("weapons", Spr.WEAPON_FRAMES, 1)
			_item_sprite.frame = Defs.WEAPONS[item]["frame"]
		Kind.HEART_UP:
			_item_sprite = Sprite2D.new()
			_item_sprite.texture = Spr.icon(Spr.Ui.HEART_UP)
			_item_sprite.scale = Art.DOWN
		Kind.SAVE, Kind.CONTINUE:
			_sprite = Spr.hub_sprite(Spr.Hub.FRIDGE)
			shadow.visible = false
			extra_range = 8.0
		Kind.COOKBOOK:
			_sprite = Spr.hub_sprite(Spr.Hub.COOKBOOK)
			shadow.visible = false
			extra_range = 6.0
		Kind.RACK:
			_sprite = Spr.hub_sprite(Spr.Hub.RACK)
			shadow.visible = false
			extra_range = 8.0
		Kind.BOARD:
			_sprite = Spr.hub_sprite(Spr.Hub.BOARD)
			shadow.visible = false
			extra_range = 6.0
		Kind.LIFT:
			_sprite = Spr.hub_sprite(Spr.Hub.LIFT)
			_sprite.position.y = 12.0
			_sprite.z_index = -3
			shadow.visible = false
			extra_range = 10.0
		Kind.SHOP:
			_item_sprite = Sprite2D.new()
			_item_sprite.scale = Art.DOWN
			match item:
				"heart": _item_sprite.texture = Spr.icon(Spr.Ui.HEART)
				"rare":
					_rare = Defs.RARE_INGREDIENTS[Game.rng.randi_range(0, 3)]
					_item_sprite.texture = Catalog.ingredient_icon(_rare)
				"bonus": _item_sprite.texture = Spr.icon(Spr.Ui.CLOCHE)
				_:
					_item_sprite.texture = Spr.weapon_icon(item)
	if _sprite:
		add_child(_sprite)
	if _item_sprite:
		add_child(_item_sprite)
	if kind in [Kind.SAVE, Kind.CONTINUE, Kind.COOKBOOK, Kind.RACK, Kind.BOARD]:
		# Meuble : on ne le traverse pas.
		var body := StaticBody2D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(24, 8)
		shape.shape = rect
		shape.position = Vector2(0, -4)
		body.add_child(shape)
		add_child(body)
	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 7)
	_label.add_theme_color_override("font_color", Hud.CREAM)
	_label.add_theme_color_override("font_outline_color", Color(0.17, 0.11, 0.18))
	_label.add_theme_constant_override("outline_size", 3)
	_label.size = Vector2(200, 12)
	_label.position = Vector2(-100, -50 if kind >= Kind.SAVE and kind != Kind.LIFT else -34)
	_label.z_index = 30
	_label.visible = false
	add_child(_label)
	if kind == Kind.SHOP:
		var tag := Label.new()
		tag.text = "%d" % price
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag.add_theme_font_size_override("font_size", 7)
		tag.add_theme_color_override("font_color", Color(1, 0.86, 0.3))
		tag.add_theme_color_override("font_outline_color", Color(0.17, 0.11, 0.18))
		tag.add_theme_constant_override("outline_size", 3)
		tag.size = Vector2(30, 10)
		tag.position = Vector2(-15, 2)
		add_child(tag)
	_refresh_used()


## Aspect « déjà utilisé » (coffre ouvert, frigo éclairé).
func _refresh_used() -> void:
	if kind == Kind.CONTINUE:
		var full := Game.has_run_save()
		_sprite.frame = Spr.Hub.FRIDGE_USED if full else Spr.Hub.FRIDGE
		_sprite.modulate = Color.WHITE if full else Color(0.75, 0.75, 0.8)
		return
	if not used:
		return
	match kind:
		Kind.CHEST, Kind.CLOCHE:
			_sprite.frame = 1
		Kind.SAVE:
			_sprite.frame = Spr.Hub.FRIDGE_USED


func prompt() -> String:
	match kind:
		Kind.CHEST: return "Ouvrir le coffre"
		Kind.CLOCHE: return "Soulever la cloche : choisir un bonus"
		Kind.WEAPON:
			var full := Game.weapons.size() >= Defs.WEAPON_SLOTS
			return "Prendre : %s%s" % [Defs.WEAPONS[item]["name"], " (pose l'arme en main)" if full else ""]
		Kind.TRAPDOOR: return "Descendre à l'étage suivant"
		Kind.HEART_UP: return "Prendre : +1 cœur maximum"
		Kind.SAVE: return "Frigo : sauvegarder la partie"
		Kind.LIFT:
			return "Descendre : nouvelle partie au hasard" + (" (remplace la partie au frigo)" if Game.has_run_save() else "")
		Kind.CONTINUE:
			if not Game.has_run_save():
				return "Frigo vide : aucune partie sauvegardée"
			var info := Game.run_save_info()
			return "Reprendre la partie (étage %d, graine %d)" % [int(info.get("floor_index", 0)) + 1, int(info.get("seed_value", 0))]
		Kind.COOKBOOK: return "Livre de recettes : cuisiner"
		Kind.RACK: return "Râtelier : choisir l'arme de départ"
		Kind.BOARD: return "Tableau de service : statistiques"
		Kind.SHOP:
			var what := ""
			match item:
				"heart": what = "Un cœur"
				"rare": what = Catalog.INGREDIENTS[_rare]["name"] if _rare != "" else "Ingrédient rare"
				"bonus": what = "Bonus au choix"
				_: what = Defs.WEAPONS[item]["name"]
			return "%s : %d pièces" % [what, price]
	return ""


func show_prompt(on: bool) -> void:
	_label.visible = on and not used
	if on:
		_label.text = prompt()


func _process(delta: float) -> void:
	_t += delta
	if _item_sprite and not used:
		_item_sprite.position = Vector2(0, -10.0 + sin(_t * 3.0) * 1.5)
	if kind == Kind.LIFT and _sprite:
		_sprite.modulate = Color(1, 1, 1).lerp(Color(1.25, 1.15, 0.8), 0.5 + 0.5 * sin(_t * 3.0))


## Renvoie vrai si l'élément a été utilisé.
func activate(world: World) -> bool:
	if used:
		return false
	match kind:
		Kind.CHEST:
			_sprite.frame = 1
			used = true
			world.open_chest(global_position)
		Kind.CLOCHE:
			_sprite.frame = 1
			used = true
			world.sfx("chest")
			world.offer_bonuses("Cloche de service : choisis un bonus")
		Kind.WEAPON:
			var dropped := Game.take_weapon(item)
			world.toast("Nouvelle arme : %s" % Defs.WEAPONS[item]["name"], Spr.weapon_icon(item))
			world.sfx("pickup")
			if dropped != "":
				item = dropped
				_item_sprite.frame = Defs.WEAPONS[item]["frame"]
				world.note_interactable(self)
				show_prompt(true)
				return true
			used = true
			world.note_interactable(self)
			queue_free()
		Kind.HEART_UP:
			Game.max_hp += 2
			Game.heal(2)
			world.toast("+1 cœur maximum", Spr.icon(Spr.Ui.HEART_UP))
			world.sfx("heal")
			used = true
			world.note_interactable(self)
			queue_free()
		Kind.TRAPDOOR:
			used = true
			world.descend()
		Kind.SAVE:
			used = true
			_refresh_used()
			world.save_at(self)
		Kind.LIFT:
			world.start_run()
			return true
		Kind.CONTINUE:
			if not Game.has_run_save():
				world.toast("Le frigo est vide : sauvegarde une partie dans un frigo du donjon")
				world.sfx("deny")
				return false
			world.continue_run()
			return true
		Kind.COOKBOOK:
			world.sfx("ui_click")
			world.get_tree().change_scene_to_file("res://game/ui/kitchen.tscn")
			return true
		Kind.RACK:
			world.sfx("ui_click")
			world.add_child(RackMenu.new())
			return true
		Kind.BOARD:
			var st := Game.stats
			world.sfx("ui_click")
			world.banner("Tableau de service", "Parties : %d · Victoires : %d · Meilleur étage : %d · Boss vaincus : %d · Ennemis : %d\nArmes découvertes : %d / %d · Recettes : %d / %d" % [
				st["runs"], st["wins"], st["best_floor"], st["bosses"], st["kills"], Game.discovered.size(), Defs.WEAPONS.size(),
				Game.cooked.size(), Defs.RECIPES.size()])
			return true
		Kind.SHOP:
			if item == "heart" and Game.hp >= Game.max_hp:
				world.toast("Tes cœurs sont déjà pleins")
				world.sfx("deny")
				return false
			if not Game.spend(price):
				world.toast("Pas assez de pièces")
				world.sfx("deny")
				return false
			used = true
			world.note_interactable(self)
			world.sfx("buy")
			match item:
				"heart": Game.heal(2)
				"bonus": world.offer_bonuses("Épicerie : choisis un bonus")
				"rare":
					Game.add_ingredient(_rare)
					world.toast("+1 %s" % Catalog.INGREDIENTS[_rare]["name"], Catalog.ingredient_icon(_rare))
				_:
					var dropped := Game.take_weapon(item)
					if dropped != "":
						world.add_interactable(Interactable.create(Kind.WEAPON, global_position + Vector2(0, 22), dropped))
			queue_free()
	if used:
		world.note_interactable(self)
	_label.visible = false
	return true
