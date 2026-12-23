class_name LevelGen
extends RefCounted
## Génère un niveau à partir d'une graine (seed) et du numéro d'étape dans la partie.
## La même graine donne toujours le même niveau (rejouer, partager, reproduire un bug).
##
## 1. Une grille de salles (plus grande à chaque étape) ;
## 2. un CHEMIN principal tiré au hasard, du départ à l'assiette, qui part à
##    gauche, à droite, monte et descend ;
## 3. des SALLES ANNEXES branchées sur le chemin (culs-de-sac à trésors) ;
## 4. pour chaque case, une salle de la bibliothèque (Rooms) qui a au moins les
##    ouvertures demandées, retournée au hasard ; les autres ouvertures sont murées ;
## 5. les objets : départ, assiette, drapeaux, ingrédients communs, l'ingrédient
##    RARE (toujours présent, de préférence caché) et les cuillères d'or ;
## 6. la VALIDATION : Reach vérifie que tout est atteignable et sans impasse.
##    Sinon, on retire un autre niveau (même graine, tirage suivant).
## Le résultat a le même format qu'un niveau écrit à la main (voir Levels).

const STAGES := 4
const MAX_TRIES := 40

## Par étape : taille de la grille, longueur du chemin, salles annexes, difficulté.
const STAGE_RULES := [
	{"cols": 4, "rows": 2, "path": [4, 5], "sides": [1, 1], "weights": [4, 1, 0]},
	{"cols": 4, "rows": 3, "path": [5, 7], "sides": [1, 2], "weights": [2, 3, 1]},
	{"cols": 5, "rows": 3, "path": [6, 8], "sides": [2, 2], "weights": [1, 3, 2]},
	{"cols": 5, "rows": 4, "path": [7, 10], "sides": [2, 3], "weights": [1, 3, 4]},
]
## Thème et noms possibles de chaque étape.
const STAGE_THEMES := ["counter", "stove", "counter", "stove"]
const NAMES := {
	"counter": ["Le Plan de travail", "L'Étagère à épices", "La Planche à découper", "Le Buffet"],
	"stove": ["La Poêle", "Le Fourneau", "Le Four", "La Plaque brûlante"],
}
## Durée de cuisson : base + secondes par salle du chemin (+ un peu par annexe).
const TIME_BASE := 30.0
const TIME_PER_ROOM := 14.0
const TIME_PER_SIDE := 5.0
const TIME_FACTOR := [1.0, 0.95, 0.9, 0.85]
const COMMON_CHANCE := 0.6

const DIRS := {"L": Vector2i.LEFT, "R": Vector2i.RIGHT, "U": Vector2i.UP, "D": Vector2i.DOWN}
const OPPOSITE := {"L": "R", "R": "L", "U": "D", "D": "U"}

var _rng := RandomNumberGenerator.new()
var _stage := 0
var _rules: Dictionary


## Point d'entrée : un niveau jouable et vérifié.
static func generate(run_seed: int, stage: int) -> Dictionary:
	var gen := LevelGen.new()
	return gen._generate(run_seed, stage)


## Graine d'une étape, dérivée de la graine de la partie.
static func stage_seed(run_seed: int, stage: int) -> int:
	return hash([run_seed, stage, "miniChef"])


func _generate(run_seed: int, stage: int) -> Dictionary:
	_stage = clampi(stage, 0, STAGES - 1)
	_rules = STAGE_RULES[_stage]
	_rng.seed = stage_seed(run_seed, stage)
	var best: Dictionary = {}
	var best_problems := 1 << 30
	for attempt in MAX_TRIES:
		var level := _attempt()
		if level.is_empty():
			continue
		var problems := Reach.check_level(level["map"], int(Levels.get_param(level, "dough_rise")))
		level["attempts"] = attempt + 1
		if problems.is_empty():
			return _finish(level, run_seed, stage)
		if problems.size() < best_problems:
			best_problems = problems.size()
			best = level
			best["problems"] = problems
	push_warning("LevelGen : aucun niveau parfait pour la graine %d, étape %d" % [run_seed, stage])
	return _finish(best, run_seed, stage)


func _finish(level: Dictionary, run_seed: int, stage: int) -> Dictionary:
	level["seed"] = run_seed
	level["stage"] = stage
	return level


# ------------------------------------------------------------------- Tirage
func _attempt() -> Dictionary:
	var cols: int = _rules["cols"]
	var rows: int = _rules["rows"]
	var path := _random_path(cols, rows)
	if path.is_empty():
		return {}
	# Ouvertures demandées pour chaque salle
	var needs := {}
	for i in path.size():
		needs[path[i]] = ""
	for i in path.size() - 1:
		_link(needs, path[i], path[i + 1])
	var sides := _attach_sides(path, needs, cols, rows)

	# Choix des salles
	var used := {}
	var rooms := {}  ## Vector2i -> [index, retournée]
	for cell: Vector2i in needs:
		var is_side := sides.has(cell)
		var pick := _pick_room(needs[cell], is_side, cell == path[0], used)
		if pick.is_empty():
			return {}
		rooms[cell] = pick
		used[pick[0]] = used.get(pick[0], 0) + 1

	# Assemblage de la carte
	var grid: Array = []
	for y in rows * Rooms.H:
		var line: Array[String] = []
		line.resize(cols * Rooms.W)
		line.fill("#")
		grid.append(line)
	for cell: Vector2i in rooms:
		var pick: Array = rooms[cell]
		var room := Rooms.build(pick[0], pick[1], needs[cell])
		for y in Rooms.H:
			for x in Rooms.W:
				grid[cell.y * Rooms.H + y][cell.x * Rooms.W + x] = room[y][x]

	var counts := _place_objects(grid, path, sides)
	# On ne garde que le rectangle des salles utilisées (pas de grands pans de mur vides).
	var lo := Vector2i(cols, rows)
	var hi := Vector2i(-1, -1)
	for cell: Vector2i in rooms:
		lo = lo.min(cell)
		hi = hi.max(cell)
	var map: Array = []
	for y in range(lo.y * Rooms.H, (hi.y + 1) * Rooms.H):
		var line: Array = grid[y]
		map.append("".join(line.slice(lo.x * Rooms.W, (hi.x + 1) * Rooms.W)))

	var theme: String = STAGE_THEMES[_stage]
	var names: Array = NAMES[theme]
	var short: String = names[_rng.randi_range(0, names.size() - 1)]
	var time: float = (TIME_BASE + TIME_PER_ROOM * path.size() + TIME_PER_SIDE * sides.size()) * TIME_FACTOR[_stage]
	var room_names: Array[String] = []
	var room_cells: Array[Vector2i] = []  ## salles du chemin, dans la carte recadrée
	for cell in path:
		room_names.append(Rooms.LIST[rooms[cell][0]]["name"])
		room_cells.append(cell - lo)
	return {
		"name": "Étape %d/%d · %s" % [_stage + 1, STAGES, short],
		"short": short,
		"theme": theme,
		"time": roundf(time / 5.0) * 5.0,
		"rare": counts["rare"],
		"map": map,
		"path": path.size(),
		"sides": sides.size(),
		"rooms": room_names,
		"room_cells": room_cells,
		"butter_melt": snappedf(_rng.randf_range(0.3, 0.45), 0.01),
		"caramel_set": snappedf(_rng.randf_range(0.4, 0.6), 0.01),
		"dough_start": snappedf(_rng.randf_range(0.1, 0.2), 0.01),
		"dough_end": snappedf(_rng.randf_range(0.45, 0.6), 0.01),
		"popcorn_at": snappedf(_rng.randf_range(0.25, 0.4), 0.01),
	}


## Marche au hasard sans repasser par la même case : on part dans tous les sens,
## plus souvent à l'horizontale.
func _random_path(cols: int, rows: int) -> Array[Vector2i]:
	var range_len: Array = _rules["path"]
	var want := _rng.randi_range(range_len[0], range_len[1])
	for tries in 200:
		var path: Array[Vector2i] = [Vector2i(_rng.randi_range(0, cols - 1), _rng.randi_range(0, rows - 1))]
		while path.size() < want:
			var here: Vector2i = path[path.size() - 1]
			var options: Array[Vector2i] = []
			var weights: Array[float] = []
			for d: String in DIRS:
				var next: Vector2i = here + DIRS[d]
				if next.x < 0 or next.y < 0 or next.x >= cols or next.y >= rows or path.has(next):
					continue
				options.append(next)
				weights.append({"L": 3.0, "R": 3.0, "U": 1.2, "D": 1.5}[d])
			if options.is_empty():
				break
			path.append(options[_rng.rand_weighted(PackedFloat32Array(weights))])
		if path.size() >= want:
			return path
	return []


func _link(needs: Dictionary, a: Vector2i, b: Vector2i) -> void:
	for d: String in DIRS:
		if a + DIRS[d] == b:
			needs[a] += d
			needs[b] += OPPOSITE[d]
			return


## Salles annexes branchées sur le chemin (pas sur le départ ni sur l'assiette).
func _attach_sides(path: Array[Vector2i], needs: Dictionary, cols: int, rows: int) -> Dictionary:
	var range_n: Array = _rules["sides"]
	var want := _rng.randi_range(range_n[0], range_n[1])
	var spots: Array = []
	for i in range(1, path.size() - 1):
		for d: String in DIRS:
			var cell: Vector2i = path[i] + DIRS[d]
			if cell.x < 0 or cell.y < 0 or cell.x >= cols or cell.y >= rows or needs.has(cell):
				continue
			spots.append([path[i], cell, d])
	_shuffle(spots)
	var sides := {}
	for s: Array in spots:
		if sides.size() >= want:
			break
		var cell: Vector2i = s[1]
		if needs.has(cell):
			continue
		needs[cell] = ""
		_link(needs, s[0], cell)
		sides[cell] = true
	return sides


## Une salle (index, retournée) qui a au moins les ouvertures `need`.
func _pick_room(need: String, is_side: bool, is_start: bool, used: Dictionary) -> Array:
	var weights: Array = _rules["weights"]
	var options: Array = []
	var scores: Array[float] = []
	for i in Rooms.LIST.size():
		var room: Dictionary = Rooms.LIST[i]
		var diff: int = room["diff"]
		var w: float = weights[diff - 1]
		if is_start:
			w = 1.0 if diff == 1 else 0.0
		if w <= 0.0:
			continue
		var side_room: bool = room.get("side", false)
		if side_room and not is_side:
			continue
		if is_side:
			w *= 6.0 if side_room else 1.0
		w /= 1.0 + 3.0 * used.get(i, 0)  # on évite de répéter une salle
		for flipped: bool in [false, true]:
			var exits := Rooms.exits_of(i, flipped)
			var ok := true
			for c in need:
				if not exits.contains(c):
					ok = false
					break
			if ok:
				options.append([i, flipped])
				# Une salle qui a juste les bonnes ouvertures est préférée.
				scores.append(w * (2.0 if exits.length() == need.length() else 1.0))
	if options.is_empty():
		return []
	return options[_rng.rand_weighted(PackedFloat32Array(scores))]


# ------------------------------------------------------------------- Objets
## Remplace les emplacements « ! ? T » par le départ, l'assiette, les drapeaux,
## les ingrédients, le rare et les cuillères d'or.
func _place_objects(grid: Array, path: Array[Vector2i], sides: Dictionary) -> Dictionary:
	var anchors := {}    ## salle -> Array de cases « ! »
	var treasures: Array = []  ## [case, score]
	var commons: Array[Vector2i] = []
	for y in grid.size():
		var line: Array = grid[y]
		for x in line.size():
			var c: String = line[x]
			var cell := Vector2i(x, y)
			var room := Vector2i(x / Rooms.W, y / Rooms.H)
			match c:
				"!":
					if not anchors.has(room):
						anchors[room] = []
					anchors[room].append(cell)
					line[x] = " "
				"?":
					commons.append(cell)
					line[x] = " "
				"T":
					# Les trésors cachés (près d'un passage secret) et ceux des annexes d'abord.
					var score := _rng.randf()
					if _near_secret(grid, cell):
						score += 2.0
					if sides.has(room):
						score += 1.0
					if path.has(room) and room == path[0]:
						score -= 3.0
					treasures.append([cell, score])
					line[x] = " "
	# Départ, assiette, drapeaux (un par salle du chemin)
	for i in path.size():
		var spots: Array = anchors.get(path[i], [])
		if spots.is_empty():
			continue
		var spot: Vector2i = spots[_rng.randi_range(0, spots.size() - 1)]
		var mark := "!"
		if i == 0:
			mark = "P"
		elif i == path.size() - 1:
			mark = "G"
		grid[spot.y][spot.x] = mark
	# Trésors : le rare, puis les cuillères d'or ; le reste devient ingrédient possible.
	treasures.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	var rare: String = Catalog.RARE_ORDER[_rng.randi_range(0, Catalog.RARE_ORDER.size() - 1)]
	var spoons_wanted := 2 if _stage < 2 else 3
	var spoons := 0
	var rare_placed := false
	for t: Array in treasures:
		var cell: Vector2i = t[0]
		if not rare_placed:
			grid[cell.y][cell.x] = "R"
			rare_placed = true
		elif spoons < spoons_wanted:
			grid[cell.y][cell.x] = "$"
			spoons += 1
		else:
			commons.append(cell)
	# Sans emplacement de trésor, le rare prend la place d'un ingrédient.
	if not rare_placed and not commons.is_empty():
		var cell: Vector2i = commons.pop_at(_rng.randi_range(0, commons.size() - 1))
		grid[cell.y][cell.x] = "R"
	var chars: Array = Levels.INGREDIENT_CHARS.keys()
	for cell in commons:
		if _rng.randf() < COMMON_CHANCE:
			grid[cell.y][cell.x] = chars[_rng.randi_range(0, chars.size() - 1)]
	return {"rare": rare, "spoons": spoons}


func _near_secret(grid: Array, cell: Vector2i) -> bool:
	for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var n := cell + d
		if n.y >= 0 and n.y < grid.size() and n.x >= 0 and n.x < (grid[n.y] as Array).size():
			if grid[n.y][n.x] == "%":
				return true
	return false


func _shuffle(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var tmp: Variant = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp
