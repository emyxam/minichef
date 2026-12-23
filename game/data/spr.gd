class_name Spr
extends RefCounted
## Accès aux planches de assets/td (générées par tools/gen_art_td.py).
## Toutes les tailles sont en pixels du monde ; les textures sont 4× plus fines
## (Art.SCALE) et affichées à 1/4 : l'image reste nette quelle que soit la fenêtre.

const DIR := "res://assets/td/"

const CHEF := Vector2(24, 28)
const WEAPON := Vector2(24, 12)
const BULLET := Vector2(12, 12)
const ENEMY := Vector2(24, 24)
const BOSS := Vector2(64, 64)
const PROP := Vector2(32, 40)
const PROP_BASE := 36.0
const ICON := Vector2(16, 16)
const HUB := Vector2(48, 48)
const HUB_BASE := 44.0
const BULLET_FRAMES := 19
const WEAPON_FRAMES := 12

## Cases de hub.svg
enum Hub { FRIDGE, FRIDGE_USED, COOKBOOK, RACK, DUMMY, DUMMY_HIT, LIFT, BOARD }

## Lignes de chef.svg
enum ChefRow { DOWN, UP, SIDE, ROLL, MISC }

## Cases de ui.svg
enum Ui { HEART, HEART_HALF, HEART_EMPTY, COIN, CROSSHAIR, BOSS, CHEST, CLOCHE, SHOP, TRAPDOOR,
	HEART_UP, BASKET, FLAME, DODGE, SKULL, STAR }

## Obstacles de props.svg : footprint (cases), points de vie (0 = indestructible)
const PROPS := [
	{"name": "crate", "size": Vector2i(1, 1), "hp": 9.0, "loot": 0.25},
	{"name": "flour", "size": Vector2i(1, 1), "hp": 6.0, "loot": 0.3},
	{"name": "jar", "size": Vector2i(1, 1), "hp": 3.0, "loot": 0.6},
	{"name": "barrel", "size": Vector2i(1, 1), "hp": 12.0, "loot": 0.25},
	{"name": "cheese", "size": Vector2i(1, 1), "hp": 10.0, "loot": 0.35},
	{"name": "counter", "size": Vector2i(2, 1), "hp": 0.0},
	{"name": "shelf", "size": Vector2i(2, 2), "hp": 0.0},
	{"name": "stove", "size": Vector2i(2, 2), "hp": 0.0},
	{"name": "freezer", "size": Vector2i(2, 2), "hp": 0.0},
	{"name": "pot", "size": Vector2i(1, 1), "hp": 0.0},
	{"name": "debris", "size": Vector2i(1, 1), "hp": 0.0},
	{"name": "ice", "size": Vector2i(1, 1), "hp": 8.0, "loot": 0.2},
]
const DEBRIS := 10

static var _cache: Dictionary = {}
static var _cells: Dictionary = {}


## Charge d'avance toutes les planches : pas d'à-coup la première fois qu'un
## boss, un projectile ou un décor apparaît.
static func preload_all() -> void:
	for name in ["chef", "weapons", "bullets", "enemies", "bosses", "props", "pickups", "chest", "cloche", "trapdoor",
			"doors", "shadow", "ui", "bonus", "hub"]:
		tex(name)
	for theme in ["pantry", "kitchen", "cold", "brigade"]:
		for kind in ["floor_", "wall_", "cap_"]:
			tex(kind + theme)


static func tex(name: String) -> Texture2D:
	if not _cache.has(name):
		_cache[name] = load(DIR + name + ".svg")
	return _cache[name]


## Région d'une planche (en pixels du monde).
static func region(sheet: String, rect: Rect2) -> AtlasTexture:
	return Art.region(tex(sheet), rect)


## Case d'une planche ; mise en cache (l'interface en redemande à chaque image).
static func cell(sheet: String, col: int, row: int, size: Vector2) -> AtlasTexture:
	var key := "%s:%d:%d:%d:%d" % [sheet, col, row, size.x, size.y]
	if not _cells.has(key):
		_cells[key] = region(sheet, Rect2(Vector2(col, row) * size, size))
	return _cells[key]


static func icon(index: int) -> AtlasTexture:
	return cell("ui", index, 0, ICON)


static func bonus_icon(id: String) -> AtlasTexture:
	return cell("bonus", Defs.BONUSES[id]["icon"], 0, ICON)


static func weapon_icon(id: String) -> AtlasTexture:
	return cell("weapons", Defs.WEAPONS[id]["frame"], 0, WEAPON)


## Sprite HD découpé en images ; `offset` en pixels du monde.
static func sprite(sheet: String, hframes: int, vframes: int, offset := Vector2.ZERO) -> Sprite2D:
	var s := Sprite2D.new()
	Art.setup(s, tex(sheet), hframes, vframes, offset)
	return s


## Ombre portée douce sous un personnage.
static func hub_sprite(index: int) -> Sprite2D:
	var s := sprite("hub", 8, 1, Vector2(0, HUB.y / 2.0 - HUB_BASE))
	s.frame = index
	return s


static func shadow(width: float) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex("shadow")
	s.scale = Art.DOWN * (width / 16.0)
	s.z_index = -1
	return s
