class_name Prop
extends StaticBody2D
## Obstacle d'une salle (caisse, sac, bocal, comptoir…). Arrête les projectiles ;
## certains se cassent et peuvent lâcher une pièce ou un ingrédient.
## La position du nœud est le milieu du bas de son emprise au sol (tri en profondeur).

var index := 0
var cell := Vector2i.ZERO     ## case intérieure (coin haut-gauche)
var hp := 0.0
var room: Room
var _sprite: Sprite2D
var _shape: CollisionShape2D


func setup(prop_index: int, cell_in: Vector2i, room_in: Room) -> void:
	index = prop_index
	cell = cell_in
	room = room_in
	hp = Spr.PROPS[index]["hp"]


func _ready() -> void:
	collision_layer = 8
	collision_mask = 0
	var size: Vector2i = Spr.PROPS[index]["size"]
	var px := Vector2(size) * Defs.TILE
	_shape = CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = px - Vector2(1, 2)
	_shape.shape = rect
	_shape.position = Vector2(0, -px.y / 2.0 + 0.5)
	add_child(_shape)
	_sprite = Spr.sprite("props", 12, 1)
	_sprite.frame = index
	# Le bas de l'emprise (PROP_BASE dans la case) se pose sur le bas des cases occupées.
	_sprite.position = Vector2(0, -(Spr.PROP_BASE - Spr.PROP.y / 2.0))
	add_child(_sprite)
	var shadow := Spr.shadow(px.x + 6.0)
	shadow.position = Vector2(0, -1.0)
	shadow.z_index = -2
	add_child(shadow)


func breakable() -> bool:
	return hp > 0.0


func hit(dmg: float) -> void:
	if hp <= 0.0:
		return
	hp -= dmg
	var tw := create_tween()
	_sprite.modulate = Color(2.2, 2.2, 2.2)
	tw.tween_property(_sprite, "modulate", Color.WHITE, 0.1)
	if hp <= 0.0:
		_break()


func _break() -> void:
	var size: Vector2i = Spr.PROPS[index]["size"]
	var c := global_position - Vector2(0, size.y * Defs.TILE / 2.0)
	World.current.fx(c, Fx.Kind.FLOUR if index == 1 else Fx.Kind.DUST, 10)
	World.current.sfx("break")
	_shape.set_deferred("disabled", true)
	collision_layer = 0
	_sprite.frame = Spr.DEBRIS
	_sprite.z_index = -3
	if room:
		room.prop_broken(self)
	var loot: float = Spr.PROPS[index].get("loot", 0.0)
	World.current.prop_drop(c, loot)
