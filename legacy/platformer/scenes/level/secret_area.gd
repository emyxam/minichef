class_name SecretArea
extends Node2D
## Passage secret : des cases qui ont l'air d'un mur (ou d'un sol) ordinaire, mais
## que le chef peut traverser. Quand il entre dedans, le « faux mur » devient
## transparent et révèle ce qu'il cache ; il se referme quand il ressort.
## De temps en temps, une petite étincelle trahit le passage.

const TILE := 16
const HIDDEN_ALPHA := 1.0
const REVEALED_ALPHA := 0.18
const FLAIR_ALPHA := 0.55  ## amélioration « Flair du chef » : passage toujours deviné

var index := 0
var cells: Array[Vector2i] = []
var cover := TileMapLayer.new()

var _area := Area2D.new()
var _inside := 0
var _discovered := false
var _sparkle_timer := 2.0
var _rest_alpha := HIDDEN_ALPHA


func _init() -> void:
	z_index = 6  # par-dessus le chef et les objets : ils disparaissent derrière le faux mur
	cover.collision_enabled = false
	cover.scale = Art.DOWN
	add_child(cover)


func _ready() -> void:
	_area.collision_layer = 0
	_area.collision_mask = 2
	_area.monitorable = false
	for c in cells:
		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(TILE - 2, TILE - 2)
		shape.shape = rect
		shape.position = Vector2(c.x * TILE + TILE / 2.0, c.y * TILE + TILE / 2.0)
		_area.add_child(shape)
	add_child(_area)
	_area.body_entered.connect(_on_body_entered)
	_area.body_exited.connect(_on_body_exited)
	if GameState.has_upgrade("flair"):
		_rest_alpha = FLAIR_ALPHA
	cover.modulate.a = _rest_alpha
	_sparkle_timer = randf_range(1.0, 4.0)


func _process(delta: float) -> void:
	if _inside > 0 or cells.is_empty():
		return
	_sparkle_timer -= delta
	if _sparkle_timer <= 0.0:
		_sparkle_timer = randf_range(2.5, 5.0)
		var c: Vector2i = cells.pick_random()
		var pos := Vector2(c.x * TILE + randf_range(2, 14), c.y * TILE + randf_range(2, 14))
		Fx.burst(get_parent(), pos, Fx.Kind.SPARKLE, 1)


func _on_body_entered(body: Node2D) -> void:
	if not body is Player:
		return
	_inside += 1
	if _inside == 1:
		_fade(REVEALED_ALPHA)
		if not _discovered:
			_discovered = true
			var player := body as Player
			Fx.float_text(get_parent(), player.global_position + Vector2(-26, -14), "Passage secret !", Color(0.56, 0.95, 0.87))
			Fx.burst(get_parent(), player.global_position + Vector2(0, -10), Fx.Kind.SPARKLE, 10)


func _on_body_exited(body: Node2D) -> void:
	if not body is Player:
		return
	_inside = maxi(_inside - 1, 0)
	if _inside == 0:
		_fade(_rest_alpha)


func _fade(alpha: float) -> void:
	create_tween().tween_property(cover, "modulate:a", alpha, 0.25)


func is_revealed() -> bool:
	return _inside > 0
