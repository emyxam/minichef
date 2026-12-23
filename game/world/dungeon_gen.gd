class_name DungeonGen
extends RefCounted
## Génération procédurale d'un étage.
##
## 1. PLAN : les salles occupent une grille. On part de la salle de départ et on
##    ajoute des salles voisines au hasard, à condition qu'une nouvelle salle ne
##    touche qu'une seule salle existante : le plan est un arbre, sans boucle.
##    Les culs-de-sac accueillent le boss (le plus éloigné), le trésor et
##    l'épicerie. La salle juste avant le boss abrite un FRIGO : le point de
##    sauvegarde de l'étage.
## 2. SALLES : chaque salle de combat reçoit des obstacles disposés selon un
##    motif symétrique tiré au hasard (piliers, comptoirs, caisses…). Les accès
##    aux portes restent dégagés, et on vérifie que tout le sol libre est
##    accessible.
##
## Coordonnées d'une salle (en cases de 16 px) : cellule de CELL_W × CELL_H ;
## rangée 0 = dessus du mur du haut, rangées 1-2 = face avant du mur du haut,
## rangée CELL_H-1 = mur du bas, colonnes 0 et CELL_W-1 = murs de côté.
## Le sol intérieur fait INNER_W × INNER_H cases, à partir de INNER_ORIGIN.

const CELL_W := 28
const CELL_H := 18
const INNER_W := 26
const INNER_H := 14
const INNER_ORIGIN := Vector2i(1, 3)
## Portes (cases absolues dans la cellule) : 4 cases de large.
const DOOR_COLS := Vector2i(12, 15)   ## portes du haut et du bas
const DOOR_ROWS := Vector2i(8, 11)    ## portes de gauche et de droite

const DIRS := {"up": Vector2i(0, -1), "down": Vector2i(0, 1), "left": Vector2i(-1, 0), "right": Vector2i(1, 0)}
const OPPOSITE := {"up": "down", "down": "up", "left": "right", "right": "left"}

enum Kind { START, COMBAT, TREASURE, SHOP, BOSS, SAVE, HUB }

const MAX_TRIES := 200


## Plan d'un étage : { rooms: { Vector2i: {kind, doors: Array[String], layout} }, start, boss, size, attempts }
static func generate(seed_value: int, floor_index: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, floor_index, "floor"])
	var fdata: Dictionary = Defs.FLOORS[floor_index]
	var target: int = int(fdata["rooms"]) + 1
	for attempt in MAX_TRIES:
		var plan := _try_plan(rng, target)
		if plan.is_empty():
			continue
		plan["attempts"] = attempt + 1
		for cell: Vector2i in plan["rooms"]:
			var room: Dictionary = plan["rooms"][cell]
			room["layout"] = room_layout(rng, room["kind"], room["doors"], floor_index)
		return plan
	push_error("DungeonGen : aucun plan valable")
	return {}


static func _try_plan(rng: RandomNumberGenerator, target: int) -> Dictionary:
	var cells: Array[Vector2i] = [Vector2i.ZERO]
	var taken := {Vector2i.ZERO: true}
	var guard := 0
	while cells.size() < target and guard < 2000:
		guard += 1
		# On part plutôt des salles récentes : des branches plus longues.
		var idx := rng.randi_range(0, cells.size() - 1)
		if rng.randf() < 0.5:
			idx = cells.size() - 1 - mini(idx, rng.randi_range(0, 2))
		var from: Vector2i = cells[idx]
		var d: Vector2i = DIRS.values()[rng.randi_range(0, 3)]
		var n := from + d
		if taken.has(n) or _neighbours(n, taken) != 1:
			continue
		cells.append(n)
		taken[n] = true
	if cells.size() < target:
		return {}
	# Distances depuis le départ (parcours en largeur)
	var dist := {Vector2i.ZERO: 0}
	var queue: Array[Vector2i] = [Vector2i.ZERO]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		for d: Vector2i in DIRS.values():
			if taken.has(c + d) and not dist.has(c + d):
				dist[c + d] = dist[c] + 1
				queue.append(c + d)
	var dead_ends: Array[Vector2i] = []
	for c in cells:
		if c != Vector2i.ZERO and _neighbours(c, taken) == 1:
			dead_ends.append(c)
	if dead_ends.size() < 3:
		return {}
	dead_ends.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return dist[a] > dist[b])
	var boss: Vector2i = dead_ends[0]
	if dist[boss] < 3:
		return {}
	var others := dead_ends.slice(1)
	# Le trésor et l'épicerie ne doivent pas être collés au départ si possible.
	for i in range(others.size() - 1, 0, -1):   # mélange avec le générateur de la graine
		var j := rng.randi_range(0, i)
		var tmp: Vector2i = others[i]
		others[i] = others[j]
		others[j] = tmp
	others.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return mini(dist[a], 2) > mini(dist[b], 2))
	var treasure: Vector2i = others[0]
	var shop: Vector2i = others[1]
	# Salle du frigo : l'unique voisine du boss (jamais le départ : le boss est à 3 salles ou plus).
	var save_room := boss
	for d: Vector2i in DIRS.values():
		if taken.has(boss + d):
			save_room = boss + d
	# Normalisation : coordonnées positives
	var min_c := Vector2i(999, 999)
	var max_c := Vector2i(-999, -999)
	for c in cells:
		min_c = Vector2i(mini(min_c.x, c.x), mini(min_c.y, c.y))
		max_c = Vector2i(maxi(max_c.x, c.x), maxi(max_c.y, c.y))
	var rooms := {}
	for c in cells:
		var kind := Kind.COMBAT
		if c == Vector2i.ZERO:
			kind = Kind.START
		elif c == boss:
			kind = Kind.BOSS
		elif c == treasure:
			kind = Kind.TREASURE
		elif c == shop:
			kind = Kind.SHOP
		elif c == save_room:
			kind = Kind.SAVE
		var doors: Array[String] = []
		for name: String in DIRS:
			if taken.has(c + DIRS[name]):
				doors.append(name)
		rooms[c - min_c] = {"kind": kind, "doors": doors, "dist": dist[c]}
	return {"rooms": rooms, "start": Vector2i.ZERO - min_c, "boss": boss - min_c, "save": save_room - min_c,
		"size": max_c - min_c + Vector2i.ONE}


static func _neighbours(c: Vector2i, taken: Dictionary) -> int:
	var n := 0
	for d: Vector2i in DIRS.values():
		if taken.has(c + d):
			n += 1
	return n


# ----------------------------------------------------------------- salles
## Obstacles d'une salle : Array de { prop: index dans Spr.PROPS, cell: Vector2i (case
## intérieure, coin haut-gauche) }.
static func room_layout(rng: RandomNumberGenerator, kind: int, doors: Array[String], floor_index: int) -> Array:
	var big: int = Defs.FLOORS[floor_index]["big_prop"]
	match kind:
		Kind.START:
			return [{"prop": 2, "cell": Vector2i(1, 0)}, {"prop": 0, "cell": Vector2i(24, 0)},
				{"prop": 1, "cell": Vector2i(0, 13)}, {"prop": 2, "cell": Vector2i(25, 13)}]
		Kind.TREASURE:
			return [{"prop": big, "cell": Vector2i(2, 1)}, {"prop": big, "cell": Vector2i(22, 1)},
				{"prop": 9, "cell": Vector2i(3, 11)}, {"prop": 9, "cell": Vector2i(22, 11)}]
		Kind.SAVE:
			return [{"prop": 9, "cell": Vector2i(2, 1)}, {"prop": 9, "cell": Vector2i(23, 1)},
				{"prop": 4, "cell": Vector2i(2, 12)}, {"prop": 2, "cell": Vector2i(23, 12)}]
		Kind.HUB:
			return []
		Kind.SHOP:
			return [{"prop": 5, "cell": Vector2i(8, 4)}, {"prop": 5, "cell": Vector2i(12, 4)}, {"prop": 5, "cell": Vector2i(16, 4)},
				{"prop": 3, "cell": Vector2i(1, 1)}, {"prop": 1, "cell": Vector2i(24, 1)}, {"prop": 0, "cell": Vector2i(25, 2)}]
		Kind.BOSS:
			return [{"prop": 9, "cell": Vector2i(5, 3)}, {"prop": 9, "cell": Vector2i(20, 3)},
				{"prop": 9, "cell": Vector2i(5, 10)}, {"prop": 9, "cell": Vector2i(20, 10)}]
	for attempt in 30:
		var props := _combat_layout(rng, doors, floor_index, big)
		if _connected(props, doors):
			return props
	return []


static func _combat_layout(rng: RandomNumberGenerator, doors: Array[String], floor_index: int, big: int) -> Array:
	var occ := PackedByteArray()
	occ.resize(INNER_W * INNER_H)
	_reserve(occ, doors)
	var props: Array = []
	var small: Array[int] = [0, 1, 2, 3, 4]
	if floor_index == 2:
		small = [0, 2, 11, 11, 3]
	var pattern := rng.randi_range(0, 5)
	var mirror_x := true
	var mirror_y := rng.randf() < 0.7
	var quad: Array = []   # objets du quart haut-gauche (cols 0-12, rangées 0-6)
	match pattern:
		0:  # piliers : gros meubles
			quad.append({"prop": big, "cell": Vector2i(rng.randi_range(4, 7), rng.randi_range(2, 3))})
		1:  # comptoirs
			quad.append({"prop": 5, "cell": Vector2i(rng.randi_range(3, 6), rng.randi_range(2, 4))})
			quad.append({"prop": 5, "cell": Vector2i(rng.randi_range(8, 9), rng.randi_range(2, 4))})
		2:  # caisses éparpillées
			for i in rng.randi_range(3, 5):
				quad.append({"prop": small[rng.randi_range(0, small.size() - 1)], "cell": Vector2i(rng.randi_range(2, 11), rng.randi_range(1, 6))})
		3:  # îlot central + caisses
			props.append({"prop": big, "cell": Vector2i(12, 6)})
			for i in rng.randi_range(1, 3):
				quad.append({"prop": small[rng.randi_range(0, small.size() - 1)], "cell": Vector2i(rng.randi_range(2, 8), rng.randi_range(1, 4))})
		4:  # marmites en ligne
			for i in 3:
				quad.append({"prop": 9 if i != 1 else small[rng.randi_range(0, small.size() - 1)], "cell": Vector2i(4 + i * 3, rng.randi_range(3, 4))})
		_:  # presque vide : quelques bocaux
			for i in rng.randi_range(1, 2):
				quad.append({"prop": 2, "cell": Vector2i(rng.randi_range(3, 10), rng.randi_range(1, 5))})
	for p: Dictionary in quad:
		var copies: Array = [p]
		var size: Vector2i = Spr.PROPS[p["prop"]]["size"]
		var c: Vector2i = p["cell"]
		if mirror_x:
			copies.append({"prop": p["prop"], "cell": Vector2i(INNER_W - c.x - size.x, c.y)})
		if mirror_y:
			copies.append({"prop": p["prop"], "cell": Vector2i(c.x, INNER_H - c.y - size.y)})
			if mirror_x:
				copies.append({"prop": p["prop"], "cell": Vector2i(INNER_W - c.x - size.x, INNER_H - c.y - size.y)})
		props.append_array(copies)
	var out: Array = []
	for p: Dictionary in props:
		if _place(occ, p):
			out.append(p)
	return out


## Bloque les accès aux portes et le centre de la salle.
static func _reserve(occ: PackedByteArray, doors: Array[String]) -> void:
	var dc := Vector2i(DOOR_COLS.x - INNER_ORIGIN.x, DOOR_COLS.y - INNER_ORIGIN.x)
	var dr := Vector2i(DOOR_ROWS.x - INNER_ORIGIN.y, DOOR_ROWS.y - INNER_ORIGIN.y)
	for name in doors:
		var r := Rect2i()
		match name:
			"up": r = Rect2i(dc.x - 1, 0, 6, 4)
			"down": r = Rect2i(dc.x - 1, INNER_H - 4, 6, 4)
			"left": r = Rect2i(0, dr.x - 1, 4, 6)
			"right": r = Rect2i(INNER_W - 4, dr.x - 1, 4, 6)
		_fill(occ, r, 2)
	_fill(occ, Rect2i(INNER_W / 2 - 2, INNER_H / 2 - 1, 4, 2), 2)


static func _fill(occ: PackedByteArray, r: Rect2i, v: int) -> void:
	for y in range(maxi(r.position.y, 0), mini(r.end.y, INNER_H)):
		for x in range(maxi(r.position.x, 0), mini(r.end.x, INNER_W)):
			occ[y * INNER_W + x] = v


static func _place(occ: PackedByteArray, p: Dictionary) -> bool:
	var size: Vector2i = Spr.PROPS[p["prop"]]["size"]
	var c: Vector2i = p["cell"]
	if c.x < 0 or c.y < 0 or c.x + size.x > INNER_W or c.y + size.y > INNER_H:
		return false
	for y in range(c.y, c.y + size.y):
		for x in range(c.x, c.x + size.x):
			if occ[y * INNER_W + x] != 0:
				return false
	_fill(occ, Rect2i(c, size), 1)
	return true


## Tout le sol libre est-il accessible depuis une porte ? (obstacles = murs)
static func _connected(props: Array, doors: Array[String]) -> bool:
	var solid := blocked_grid(props)
	var start := Vector2i(INNER_W / 2, INNER_H / 2)
	var seen := PackedByteArray()
	seen.resize(INNER_W * INNER_H)
	var queue: Array[Vector2i] = [start]
	seen[start.y * INNER_W + start.x] = 1
	var count := 1
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		for d: Vector2i in DIRS.values():
			var n := c + d
			if n.x < 0 or n.y < 0 or n.x >= INNER_W or n.y >= INNER_H:
				continue
			var i := n.y * INNER_W + n.x
			if seen[i] == 1 or solid[i] == 1:
				continue
			seen[i] = 1
			count += 1
			queue.append(n)
	var free := 0
	for v in solid:
		if v == 0:
			free += 1
	return count == free


## Grille INNER_W × INNER_H : 1 = case occupée par un obstacle.
static func blocked_grid(props: Array) -> PackedByteArray:
	var solid := PackedByteArray()
	solid.resize(INNER_W * INNER_H)
	for p: Dictionary in props:
		var size: Vector2i = Spr.PROPS[p["prop"]]["size"]
		var c: Vector2i = p["cell"]
		for y in range(c.y, c.y + size.y):
			for x in range(c.x, c.x + size.x):
				solid[y * INNER_W + x] = 1
	return solid
