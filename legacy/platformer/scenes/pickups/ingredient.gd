extends Area2D
## Ingrédient à ramasser. Définir ingredient_id avant l'ajout à l'arbre.

@export var ingredient_id := "tomato"

var _collected := false
var _float_tween: Tween

@onready var sprite: Sprite2D = $Sprite


func _ready() -> void:
	sprite.frame = Catalog.INGREDIENTS[ingredient_id]["frame"]
	body_entered.connect(_on_body_entered)
	# Flottement léger, déphasé selon la position pour éviter un mouvement synchrone.
	sprite.position.y = fmod(global_position.x / 8.0, 3.0) - 2.0
	_float_tween = create_tween().set_loops()
	_float_tween.tween_property(sprite, "position:y", -2.0, 0.6).set_trans(Tween.TRANS_SINE)
	_float_tween.tween_property(sprite, "position:y", 1.0, 0.6).set_trans(Tween.TRANS_SINE)


func _on_body_entered(body: Node2D) -> void:
	if _collected or not body is Player:
		return
	_collected = true
	GameState.add_to_basket(ingredient_id)
	Fx.burst(get_parent(), global_position, Fx.Kind.SPARKLE, 8)
	Fx.float_text(get_parent(), global_position, "+1")
	set_deferred("monitoring", false)
	_float_tween.kill()
	var tween := create_tween().set_parallel()
	tween.tween_property(sprite, "position:y", sprite.position.y - 14.0, 0.25).set_ease(Tween.EASE_OUT)
	tween.tween_property(sprite, "scale", Art.DOWN * 1.4, 0.25)
	tween.tween_property(sprite, "modulate:a", 0.0, 0.25)
	tween.chain().tween_callback(queue_free)
