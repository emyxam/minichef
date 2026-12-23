class_name Burner
extends Node2D
## Brûleur dans le sol : éteint → préchauffe (lueur) → flamme mortelle.
## Plus la cuisson avance, plus il se rallume vite. Origine = dessus de la case.

const TEXTURE := preload("res://assets/sprites/burner.svg")
const WARN_TIME := 0.45
const ON_TIME := 0.9
const OFF_TIME_COLD := 2.2
const OFF_TIME_HOT := 0.7

var phase := 0.0  ## décalage pour désynchroniser les brûleurs voisins
var _heat := 0.0
var _clock := 0.0
var _sprite := Sprite2D.new()
var _kill: KillZone


func _ready() -> void:
	add_to_group("cooking")
	add_child(Art.setup(_sprite, TEXTURE, 4, 1, Vector2(0, -14)))
	_kill = KillZone.make(Vector2(12, 26), Vector2(0, -14))
	_kill.active = false
	add_child(_kill)
	_clock = phase


func set_heat(heat: float) -> void:
	_heat = heat


func _physics_process(delta: float) -> void:
	var off_time := lerpf(OFF_TIME_COLD, OFF_TIME_HOT, _heat)
	var cycle := off_time + WARN_TIME + ON_TIME
	_clock = fmod(_clock + delta, cycle)
	var was_on := _kill.active
	if _clock < off_time:
		_sprite.frame = 0
		_kill.active = false
	elif _clock < off_time + WARN_TIME:
		_sprite.frame = 1
		_kill.active = false
	else:
		_sprite.frame = 2 + int(_clock * 12.0) % 2
		_kill.active = true
		if not was_on:
			Fx.burst(get_parent(), global_position + Vector2(0, -20), Fx.Kind.EMBER, 5)


func is_on() -> bool:
	return _kill.active
