class_name Fx
extends RefCounted
## Petits effets visuels réutilisables : particules, texte flottant, hit-stop.

enum Kind { SPARKLE, STAR, DUST, FLOUR, EMBER, DRIP, STEAM, DASH }

## particles.svg : une case de 8×8 px du monde par particule, dans l'ordre de Kind.
const CELL := 8

static var _textures: Dictionary = {}
static var _fade: Gradient


static func texture(kind: Kind) -> AtlasTexture:
	if not _textures.has(kind):
		_textures[kind] = Art.region(load("res://assets/sprites/particles.svg"), Rect2(int(kind) * CELL, 0, CELL, CELL))
	return _textures[kind]


## Gerbe de particules unique, libérée automatiquement.
static func burst(parent: Node, pos: Vector2, kind: Kind, amount: int = 6) -> void:
	var p := CPUParticles2D.new()
	p.texture = texture(kind)
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = amount
	p.position = pos
	p.z_index = 10
	if _fade == null:
		_fade = Gradient.new()
		_fade.set_color(0, Color.WHITE)
		_fade.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = _fade
	match kind:
		Kind.SPARKLE:
			p.lifetime = 0.45
			p.spread = 180.0
			p.initial_velocity_min = 25.0
			p.initial_velocity_max = 50.0
			p.gravity = Vector2(0, 40)
			p.damping_min = 40.0
			p.damping_max = 60.0
		Kind.STAR:
			p.lifetime = 0.5
			p.direction = Vector2.UP
			p.spread = 70.0
			p.initial_velocity_min = 50.0
			p.initial_velocity_max = 80.0
			p.gravity = Vector2(0, 220)
		Kind.DUST:
			p.lifetime = 0.35
			p.direction = Vector2.UP
			p.spread = 80.0
			p.initial_velocity_min = 8.0
			p.initial_velocity_max = 22.0
			p.gravity = Vector2(0, -10)
			p.scale_amount_min = 0.5
			p.scale_amount_max = 1.0
		Kind.FLOUR:
			p.lifetime = 0.6
			p.spread = 180.0
			p.initial_velocity_min = 30.0
			p.initial_velocity_max = 90.0
			p.damping_min = 80.0
			p.damping_max = 120.0
			p.gravity = Vector2(0, -20)
			p.scale_amount_min = 1.0
			p.scale_amount_max = 2.0
		Kind.EMBER:
			p.lifetime = 0.8
			p.direction = Vector2.UP
			p.spread = 40.0
			p.initial_velocity_min = 20.0
			p.initial_velocity_max = 50.0
			p.gravity = Vector2(0, -30)
		Kind.DRIP:
			p.lifetime = 0.5
			p.direction = Vector2.DOWN
			p.spread = 20.0
			p.initial_velocity_min = 10.0
			p.initial_velocity_max = 30.0
			p.gravity = Vector2(0, 300)
			p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
			p.emission_rect_extents = Vector2(7, 1)
		Kind.STEAM:
			p.lifetime = 0.9
			p.direction = Vector2.UP
			p.spread = 30.0
			p.initial_velocity_min = 10.0
			p.initial_velocity_max = 25.0
			p.gravity = Vector2(0, -15)
			p.scale_amount_min = 1.0
			p.scale_amount_max = 2.5
			p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
			p.emission_rect_extents = Vector2(8, 2)
		Kind.DASH:
			p.lifetime = 0.35
			p.spread = 180.0
			p.initial_velocity_min = 20.0
			p.initial_velocity_max = 60.0
			p.damping_min = 60.0
			p.damping_max = 100.0
	# Les textures sont en HD (×4) : on ramène les particules à l'échelle du monde.
	p.scale_amount_min *= Art.DOWN.x
	p.scale_amount_max *= Art.DOWN.x
	parent.add_child(p)
	p.emitting = true
	p.get_tree().create_timer(p.lifetime + 0.2).timeout.connect(p.queue_free)


## Texte qui s'élève puis disparaît (ex. « +1 »).
static func float_text(parent: Node, pos: Vector2, text: String, color: Color = Color.WHITE) -> void:
	var label := Label.new()
	label.text = text
	var settings := LabelSettings.new()
	settings.font_color = color
	settings.outline_size = 2
	settings.outline_color = Color(0.17, 0.11, 0.18)
	label.label_settings = settings
	label.position = pos + Vector2(-6, -18)
	label.z_index = 20
	parent.add_child(label)
	var tween := label.create_tween()
	tween.tween_property(label, "position:y", label.position.y - 14.0, 0.6).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 0.3).set_delay(0.35)
	tween.tween_callback(label.queue_free)


## Micro-pause du jeu pour donner du poids aux impacts.
static func hitstop(tree: SceneTree, duration: float = 0.06) -> void:
	Engine.time_scale = 0.05
	await tree.create_timer(duration, true, false, true).timeout
	Engine.time_scale = 1.0


## Silhouette du chef qui s'efface derrière lui pendant le dash.
static func afterimage(parent: Node, sprite: Sprite2D, color: Color) -> void:
	var ghost := Sprite2D.new()
	ghost.texture = sprite.texture
	ghost.hframes = sprite.hframes
	ghost.vframes = sprite.vframes
	ghost.frame = sprite.frame
	ghost.flip_h = sprite.flip_h
	ghost.offset = sprite.offset
	ghost.scale = sprite.global_scale
	ghost.global_position = sprite.global_position
	ghost.rotation = sprite.global_rotation
	ghost.modulate = color
	ghost.z_index = -1
	parent.add_child(ghost)
	var tween := ghost.create_tween()
	tween.tween_property(ghost, "modulate:a", 0.0, 0.22)
	tween.tween_callback(ghost.queue_free)
