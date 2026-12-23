class_name MovingPlatform
extends AnimatableBody2D
## Spatule mobile : plateforme de 2 cases (traversable par-dessous) qui fait des
## allers-retours entre `from` et `to` et transporte le chef.
## Origine = coin haut gauche de la plateforme.

const TEXTURE := preload("res://assets/sprites/spatula.svg")
const WIDTH := 32.0
const SPEED := 42.0  ## px/s en moyenne
const PAUSE := 0.35  ## s d'arrêt à chaque bout

var from := Vector2.ZERO
var to := Vector2.ZERO
var _time := 0.0
var _period := 1.0


func _ready() -> void:
	collision_layer = 1 << 4  # calque « planks » : on peut sauter au travers par-dessous
	collision_mask = 0
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(WIDTH, 6)
	shape.shape = rect
	shape.position = Vector2(WIDTH / 2.0, 3)
	shape.one_way_collision = true
	shape.one_way_collision_margin = 4.0
	add_child(shape)
	var sprite := Art.setup(Sprite2D.new(), TEXTURE)
	sprite.centered = false
	add_child(sprite)
	position = from
	var travel := from.distance_to(to) / SPEED
	_period = maxf(travel, 0.1) * 2.0 + PAUSE * 2.0
	# Déphasage selon la position : deux spatules voisines ne bougent pas ensemble.
	_time = fmod(from.x * 0.013 + from.y * 0.007, 1.0) * _period


func _physics_process(delta: float) -> void:
	_time = fmod(_time + delta, _period)
	var half := _period / 2.0
	var travel := half - PAUSE
	var t := clampf((fmod(_time, half) - PAUSE * 0.5) / travel, 0.0, 1.0)
	t = smoothstep(0.0, 1.0, t)
	position = from.lerp(to, t if _time < half else 1.0 - t)
