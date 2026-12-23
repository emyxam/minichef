class_name Art
extends RefCounted
## L'art est vectoriel (SVG, voir tools/gen_art.py) et rastérisé à SCALE fois la
## taille du monde : 1 px du monde = 4 px de texture. Les sprites sont donc affichés
## à l'échelle 1/SCALE ; comme le rendu se fait à la résolution de la fenêtre
## (stretch « canvas_items »), tout reste net en 720p comme en 1080p.

const SCALE := 4.0
const DOWN := Vector2(1.0 / SCALE, 1.0 / SCALE)


## Prépare un sprite : texture, découpage en images, échelle HD.
## `offset` est exprimé en pixels du monde.
static func setup(sprite: Sprite2D, texture: Texture2D, hframes: int = 1, vframes: int = 1,
		offset: Vector2 = Vector2.ZERO) -> Sprite2D:
	sprite.texture = texture
	sprite.hframes = hframes
	sprite.vframes = vframes
	sprite.offset = offset * SCALE
	sprite.scale = DOWN
	# Évite que le filtrage lisse ne « bave » sur l'image voisine de la planche.
	sprite.region_filter_clip_enabled = true
	return sprite


## Région d'un atlas, en pixels du monde.
static func region(atlas: Texture2D, rect: Rect2) -> AtlasTexture:
	var tex := AtlasTexture.new()
	tex.atlas = atlas
	tex.region = Rect2(rect.position * SCALE, rect.size * SCALE)
	return tex


## Icône d'interface de `size` pixels du monde.
static func icon(texture: Texture2D, size: Vector2 = Vector2(16, 16)) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = size
	rect.pivot_offset = size / 2.0
	return rect
