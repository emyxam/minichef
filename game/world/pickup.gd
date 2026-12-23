class_name Pickup
extends Node2D
## Objet ramassé au contact : pièce, cœur, ingrédient.
## Il jaillit en petite cloche, puis se laisse attirer quand le chef approche.

enum Kind { COIN, HEART, HALF_HEART, INGREDIENT }

var kind := Kind.COIN
var value := 1
var ingredient := ""
var _vel := Vector2.ZERO
var _z := 0.0
var _vz := 0.0
var _t := 0.0
var _sprite: Sprite2D


static func spawn(parent: Node, pos: Vector2, kind_in: int, extra := {}) -> Pickup:
	var p := Pickup.new()
	p.kind = kind_in as Kind
	p.value = extra.get("value", 1)
	p.ingredient = extra.get("ingredient", "")
	p.position = pos
	p._vel = Vector2.from_angle(randf() * TAU) * randf_range(20.0, 55.0)
	p._vz = randf_range(70.0, 110.0)
	parent.add_child(p)
	return p


func _ready() -> void:
	var shadow := Spr.shadow(9)
	shadow.z_index = -2
	add_child(shadow)
	match kind:
		Kind.COIN:
			_sprite = Spr.sprite("pickups", 8, 1)
		Kind.HEART:
			_sprite = Spr.sprite("pickups", 8, 1)
			_sprite.frame = 4
		Kind.HALF_HEART:
			_sprite = Spr.sprite("pickups", 8, 1)
			_sprite.frame = 5
		Kind.INGREDIENT:
			_sprite = Sprite2D.new()
			_sprite.texture = Catalog.ingredient_icon(ingredient)
			_sprite.scale = Art.DOWN * 0.8
	add_child(_sprite)


func _physics_process(delta: float) -> void:
	_t += delta
	if _vz != 0.0 or _z > 0.0:
		_vz -= 320.0 * delta
		_z = maxf(_z + _vz * delta, 0.0)
		if _z == 0.0:
			_vz = -_vz * 0.35 if absf(_vz) > 30.0 else 0.0
	position += _vel * delta
	_vel = _vel.move_toward(Vector2.ZERO, 140.0 * delta)
	var bob := sin(_t * 4.0) * 1.0 if _z == 0.0 else 0.0
	_sprite.position = Vector2(0, -6.0 - _z + bob)
	if kind == Kind.COIN:
		_sprite.frame = int(_t * 10.0) % 4
	var world := World.current
	if world == null or world.player == null or not world.player.alive or _t < 0.35:
		return
	var p := world.player
	var to := p.center() - global_position - Vector2(0, -6)
	var d := to.length()
	var heart := kind == Kind.HEART or kind == Kind.HALF_HEART
	if heart and Game.hp >= Game.max_hp:
		return
	var pull := 22.0 + Game.stat("magnet")
	if d < pull:
		position += to.normalized() * minf(d, (pull - d + 40.0) * 3.0 * delta)
	if d < 9.0:
		_collect()


func _collect() -> void:
	var world := World.current
	match kind:
		Kind.COIN:
			Game.add_coins(value)
			world.sfx("coin")
		Kind.HEART:
			Game.heal(2)
			world.sfx("heal")
		Kind.HALF_HEART:
			Game.heal(1)
			world.sfx("heal")
		Kind.INGREDIENT:
			Game.add_ingredient(ingredient)
			world.toast("+1 %s (gardé même si tu perds)" % Catalog.INGREDIENTS[ingredient]["name"], Catalog.ingredient_icon(ingredient))
			world.sfx("pickup")
	World.current.fx(global_position + Vector2(0, -6), Fx.Kind.SPARKLE, 5)
	queue_free()
