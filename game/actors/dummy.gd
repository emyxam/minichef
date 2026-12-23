class_name Dummy
extends Enemy
## Mannequin d'entraînement de la brigade (sac de patates à cible) : il encaisse
## sans jamais tomber, affiche les dégâts reçus et les dégâts par seconde.
## Il ne bouge pas et n'attaque pas : pratique pour essayer les armes.

const WINDOW := 2.0           ## fenêtre de calcul des dégâts par seconde (s)

var _hit_t := 0.0
var _hits: Array[Vector2] = []   ## (instant, dégâts)
var _clock := 0.0
var _label: Label
var _label_t := 0.0


func _init() -> void:
	kind = "dummy"
	data = {"row": 0, "coin": 0.0}
	hp = 1.0e9
	radius = 8.0
	speed = 0.0
	_state = "move"


func _ready() -> void:
	collision_layer = 4
	collision_mask = 0
	sprite = Spr.hub_sprite(Spr.Hub.DUMMY)
	add_child(sprite)
	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 7)
	_label.add_theme_color_override("font_color", Color(1, 0.86, 0.45))
	_label.add_theme_color_override("font_outline_color", Hud.INK)
	_label.add_theme_constant_override("outline_size", 3)
	_label.size = Vector2(80, 10)
	_label.position = Vector2(-40, -48)
	_label.z_index = 30
	add_child(_label)


func center() -> Vector2:
	return global_position + Vector2(0, -18)


func _physics_process(delta: float) -> void:
	_clock += delta
	_hit_t -= delta
	_flash -= delta
	sprite.frame = Spr.Hub.DUMMY_HIT if _hit_t > 0.0 else Spr.Hub.DUMMY
	sprite.modulate = Color(2.2, 2.2, 2.2) if _flash > 0.0 else Color.WHITE
	_label_t -= delta
	if _label_t <= 0.0:
		_label_t = 0.25
		while not _hits.is_empty() and _hits[0].x < _clock - WINDOW:
			_hits.pop_front()
		var total := 0.0
		for h in _hits:
			total += h.y
		_label.text = "%d dégâts/s" % roundi(total / WINDOW) if total > 0.0 else ""


func hurt(dmg: float, _dir: Vector2, _burn := 0.0, _slow := 0.0) -> void:
	_hit_t = 0.12
	_flash = 0.05
	_hits.append(Vector2(_clock, dmg))
	var world := World.current
	if world:
		world.float_text(center() + Vector2(randf_range(-6, 6), -4), str(snappedf(dmg, 0.1)), Color(1, 0.95, 0.8))
		world.sfx("dummy", -6.0)
