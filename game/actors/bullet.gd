class_name Bullet
extends Node2D
## Projectile du chef ou des ennemis.
## Murs et obstacles : lancer de rayon à chaque image (on connaît ainsi la normale
## pour rebondir). Cibles : simple test de distance avec les ennemis de la salle
## (tirs du chef) ou avec le chef (tirs ennemis).

const WALL_MASK := 1 | 8   ## couches « murs » et « obstacles »

var velocity := Vector2.ZERO
var damage := 1.0
var life := 1.0
var radius := 3.0
var from_player := true
var pierce := 0
var bounce := 0
var burn := 0.0
var slow := 0.0
var homing := 0.0
var accel := 0.0            ## variation de vitesse (px/s²), pour certains motifs de boss
var curve := 0.0            ## rotation de la trajectoire (rad/s)
var orient := false         ## l'image suit la direction (projectiles allongés)
var explode := 0.0          ## rayon de l'explosion à l'impact (0 : aucune)
var explode_dmg := 0.0
var boomerang := false      ## revient vers le chef à mi-course (ou contre un mur)
var spin := 0.0             ## rotation de l'image (rad/s), pour le wok

var _returning := false
var _life0 := 0.0

var _hit := {}
var _sprite: Sprite2D


## Crée un projectile dans `parent`. `opts` reprend les noms des variables.
static func spawn(parent: Node, pos: Vector2, vel: Vector2, frame: int, opts := {}) -> Bullet:
	var b := Bullet.new()
	b.velocity = vel
	for key: String in opts:
		b.set(key, opts[key])
	b._sprite = Spr.sprite("bullets", Spr.BULLET_FRAMES, 1)
	b._sprite.frame = frame
	var scale_k := b.radius / (2.5 if b.from_player else 3.0)
	b._sprite.scale *= clampf(scale_k, 0.7, 2.2)
	b.add_child(b._sprite)
	b.position = pos
	b.z_index = 4
	if b.orient:
		b.rotation = vel.angle()
	b._life0 = b.life
	parent.add_child(b)
	b.reset_physics_interpolation()
	return b


func _physics_process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		_die(explode > 0.0)
		return
	if spin != 0.0:
		_sprite.rotation += spin * delta
	if boomerang and _boomerang(delta):
		return
	if accel != 0.0:
		velocity = velocity.normalized() * maxf(velocity.length() + accel * delta, 20.0)
	if curve != 0.0:
		velocity = velocity.rotated(curve * delta)
	if homing > 0.0 and from_player:
		_home(delta)
	var motion := velocity * delta
	var query := PhysicsRayQueryParameters2D.create(global_position, global_position + motion, WALL_MASK)
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		var collider: Object = hit["collider"]
		if collider != null and collider.has_method("hit"):
			collider.call("hit", damage if from_player else damage * 4.0)
		if boomerang:
			global_position = (hit["position"] as Vector2) + (hit["normal"] as Vector2) * 0.6
			_start_return()
		elif bounce > 0:
			bounce -= 1
			var normal: Vector2 = hit["normal"]
			global_position = (hit["position"] as Vector2) + normal * 0.6
			velocity = velocity.bounce(normal)
			_hit.clear()
			if from_player:
				World.current.sfx("bounce")
		else:
			global_position = hit["position"]
			_die(true)
			return
	else:
		global_position += motion
	if orient:
		rotation = velocity.angle()
	if from_player:
		_hit_enemies()
	else:
		_hit_player()


func _hit_enemies() -> void:
	var world := World.current
	if world == null:
		return
	for e: Node in world.enemies().duplicate():   # une cible tuée quitte la liste
		var enemy := e as Enemy
		if enemy == null or not enemy.alive or _hit.has(enemy):
			continue
		var r := radius + enemy.radius
		if global_position.distance_squared_to(enemy.center()) < r * r:
			_hit[enemy] = true
			enemy.hurt(damage, velocity.normalized(), burn, slow)
			world.sfx("hit")
			if pierce > 0:
				pierce -= 1
			else:
				_die(true)
				return


func _hit_player() -> void:
	var world := World.current
	if world == null or world.player == null:
		return
	var p := world.player
	if not p.can_be_hit():
		return
	var r := radius + Player.HIT_RADIUS
	if global_position.distance_squared_to(p.center()) < r * r:
		p.hurt(1, velocity.normalized())
		_die(true)


func _home(delta: float) -> void:
	var best: Enemy = null
	var best_d := 110.0 * 110.0
	for e: Node in World.current.enemies():
		var enemy := e as Enemy
		if enemy == null or not enemy.alive:
			continue
		var d := global_position.distance_squared_to(enemy.center())
		if d < best_d:
			best_d = d
			best = enemy
	if best:
		var want := (best.center() - global_position).angle()
		var turn := clampf(angle_difference(velocity.angle(), want), -homing * 4.0 * delta, homing * 4.0 * delta)
		velocity = velocity.rotated(turn)


## Wok : file droit pendant la moitié de sa vie, puis revient à la main du chef.
## Renvoie vrai si le projectile a été rangé (rattrapé).
func _boomerang(delta: float) -> bool:
	if not _returning and life < _life0 * 0.5:
		_start_return()
	if not _returning:
		return false
	var p := World.current.player if World.current else null
	if p == null:
		return false
	var to := p.center() - global_position
	if to.length() < 10.0:
		queue_free()
		return true
	var speed := maxf(velocity.length(), 260.0)
	velocity = velocity.lerp(to.normalized() * speed * 1.15, clampf(8.0 * delta, 0.0, 1.0))
	global_position += velocity * delta
	life = maxf(life, 0.2)   # tant qu'il revient, il ne disparaît pas
	_hit_enemies()
	return true


func _start_return() -> void:
	if _returning:
		return
	_returning = true
	_hit.clear()
	velocity = -velocity * 0.6


func _die(impact: bool) -> void:
	if impact:
		World.current.fx(global_position, Fx.Kind.DUST if from_player else Fx.Kind.SPARKLE, 3)
	if explode > 0.0:
		_explode()
	queue_free()


## Œuf : dégâts de zone autour du point d'impact.
func _explode() -> void:
	var world := World.current
	world.fx(global_position, Fx.Kind.EMBER, 10)
	world.fx(global_position, Fx.Kind.FLOUR, 6)
	world.shake(3.0)
	world.sfx("explode")
	world.ring(global_position, explode)
	for e: Node in world.enemies().duplicate():
		var enemy := e as Enemy
		if enemy == null or not enemy.alive or _hit.has(enemy):
			continue
		var d := global_position.distance_to(enemy.center())
		if d < explode + enemy.radius:
			enemy.hurt(explode_dmg, (enemy.center() - global_position).normalized(), 0.25, 0.0)
