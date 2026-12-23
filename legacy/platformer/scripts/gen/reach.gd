class_name Reach
extends RefCounted
## Accessibilité d'une carte ASCII, sans moteur physique.
## Sert au générateur de niveaux (chaque niveau tiré est vérifié avant d'être joué)
## et aux tests (tests/level_check.gd, tests/room_check.gd).
##
## Modèle simplifié des capacités du chef, mesurées dans le jeu :
##   saut ≈ 3 cases de haut / 4 de long ; saut + dash ≈ 5 de haut ou 6 de long ;
##   rebond mural (en s'éloignant du mur) ; gelée ≈ 8 cases ; gros sel = dash rechargé.
## Le terrain qui cuit est pris dans ses deux états (beurre, caramel, pop-corn...).
## Le chef occupe 1 case de large et 2 de haut. Une trajectoire est approchée par
## un « L » : montée verticale, déplacement horizontal au sommet, descente.
## Hors de la carte : mur à gauche et à droite, ciel au-dessus, vide en dessous.

const SOLID := "#FBkj~d"    ## bloque le passage, on peut se tenir dessus
const ONEWAY := "=o"        ## on peut se tenir dessus et passer au travers
const DEADLY := "^"
## Objets à ramasser : ils doivent être sur une trajectoire possible.
const ITEMS := "tcfe$R*!?T"

## [montée max, portée horizontale max] par tranche de hauteur
const PLAIN: Array = [[2, 4], [3, 3]]
const DASH: Array = [[2, 6], [3, 5], [4, 3], [5, 1]]
const JELLY: Array = [[3, 4], [8, 3]]
const JELLY_DASH: Array = [[3, 6], [8, 4], [10, 2]]
const SLIDE: Array = [[0, 0]]

const WIN_UP := 11
const WIN_DOWN := 15
const WIN_X := 10
const PAD_T := 14  ## lignes de ciel ajoutées au-dessus (trajectoires hautes)
const PAD_B := 16  ## lignes de vide ajoutées en dessous

var w := 0
var h := 0
var _rows: Array = []
var _ph := 0                      ## hauteur avec les marges
var _bok := PackedByteArray()     ## le corps (2 cases) tient ici
var _kind := PackedByteArray()    ## 0 rien, 1 debout, 2 contre un mur, 3 gros sel
var _side := PackedByteArray()    ## mur à gauche (0) ou à droite (2), 1 sinon
var _jelly := PackedByteArray()   ## debout sur de la gelée
var _seen := PackedByteArray()    ## états atteints : (case, dash) -> 1
var _touched := PackedByteArray() ## cases traversées
var _preds: Array = []            ## état -> états précédents (pour les impasses)
var _order := PackedInt32Array()  ## états dans l'ordre de découverte

# Mémo de la passe en cours (évite les doublons sans tout remettre à zéro)
var _stamp := PackedInt32Array()
var _cost := PackedByteArray()
var _gen := 0


func _init(rows: Array, dough_rise := 4) -> void:
	_rows = rows
	h = rows.size()
	for r: String in rows:
		w = maxi(w, r.length())
	_ph = h + PAD_T + PAD_B
	var n := w * _ph
	var passable := PackedByteArray()
	var support := PackedByteArray()
	var wall := PackedByteArray()
	passable.resize(n)
	support.resize(n)
	wall.resize(n)
	var extra := _extra_support(dough_rise)
	for py in _ph:
		var y := py - PAD_T
		for x in w:
			var c := ch(x, y)
			var i := py * w + x
			passable[i] = 1 if not SOLID.contains(c) and not DEADLY.contains(c) else 0
			if y >= 0 and y < h:
				var solid := SOLID.contains(c)
				wall[i] = 1 if solid else 0
				if solid or ONEWAY.contains(c) or c == "b" or extra.has(Vector2i(x, y)):
					support[i] = 1
	_bok.resize(n)
	for py in range(1, _ph):
		for x in w:
			var i := py * w + x
			_bok[i] = 1 if passable[i] == 1 and passable[i - w] == 1 else 0
	_kind.resize(n)
	_side.resize(n)
	_side.fill(1)
	_jelly.resize(n)
	for y in h:
		var py := y + PAD_T
		for x in w:
			var i := py * w + x
			if _bok[i] == 0:
				continue
			if support[i + w] == 1:
				_kind[i] = 1
				_jelly[i] = 1 if ch(x, y + 1) == "j" else 0
			elif ch(x, y) == "*":
				_kind[i] = 3
			else:
				var left := x == 0 or (wall[i - 1] == 1 and wall[i - 1 - w] == 1)
				var right := x == w - 1 or (wall[i + 1] == 1 and wall[i + 1 - w] == 1)
				if left:
					_kind[i] = 2
					_side[i] = 0
				elif right:
					_kind[i] = 2
					_side[i] = 2
	_stamp.resize(n)
	_cost.resize(n)


func ch(x: int, y: int) -> String:
	if x < 0 or x >= w:
		return "#"
	if y < 0 or y >= h:
		return " "
	var row: String = _rows[y]
	return row[x] if x < row.length() else " "


## Cases où l'on peut se tenir en plus du décor : spatules, pâte levée.
func _extra_support(dough_rise: int) -> Dictionary:
	var extra := {}
	for y in h:
		var row: String = _rows[y]
		for x in row.length():
			match row[x]:
				"H":
					var n := 1
					while ch(x + n, y) == "-":
						n += 1
					for k in n:
						extra[Vector2i(x + k, y)] = true
				"V":
					var n := 1
					while ch(x, y + n) == "|":
						n += 1
					for k in n:
						extra[Vector2i(x, y + k)] = true
						extra[Vector2i(x + 1, y + k)] = true
				"d":
					for k in range(1, dough_rise + 1):
						extra[Vector2i(x, y - k)] = true
	return extra


func kind_at(x: int, y: int) -> int:
	if x < 0 or x >= w or y < 0 or y >= h:
		return 0
	return _kind[(y + PAD_T) * w + x]


# ------------------------------------------------------------------ Parcours
## Parcours en largeur depuis `start` (case des pieds). Remplit les états
## atteints, les cases traversées et le graphe inverse.
func explore(start: Vector2i) -> void:
	var n := w * _ph
	_seen = PackedByteArray()
	_seen.resize(n * 2)
	_touched = PackedByteArray()
	_touched.resize(n)
	_preds = []
	_preds.resize(n * 2)
	_order = PackedInt32Array()
	var s0 := ((start.y + PAD_T) * w + start.x) * 2 + 1
	_seen[s0] = 1
	var queue := PackedInt32Array([s0])
	var head := 0
	var targets := PackedInt32Array()
	while head < queue.size():
		var s := queue[head]
		head += 1
		_order.append(s)
		var i := s >> 1
		var px := i % w
		var py := i / w
		var k := _kind[i]
		var dash := 1 if k == 1 or k == 3 else (s & 1)
		_mark(i)
		targets.clear()
		_sweep(px, py, k, dash, targets)
		for t in targets:
			var cell := t >> 1
			var used := t & 1
			var k2 := _kind[cell]
			var d2 := 1
			if k2 == 2:
				d2 = 1 if dash == 1 and used == 0 else 0
			var s2 := cell * 2 + d2
			if _preds[s2] == null:
				_preds[s2] = PackedInt32Array()
			var p: PackedInt32Array = _preds[s2]
			p.append(s)
			_preds[s2] = p
			if _seen[s2] == 0:
				_seen[s2] = 1
				queue.append(s2)


## Toutes les cibles atteignables depuis (px, py) [coordonnées avec marge].
## `out` reçoit cellule * 2 + (1 si le dash a servi).
func _sweep(px: int, py: int, k: int, dash: int, out: PackedInt32Array) -> void:
	var i0 := py * w + px
	var jelly := _jelly[i0] == 1
	var side := int(_side[i0]) - 1
	# Règles : [table, chute, direction imposée (0 = libre), montée seulement ?, coût en dash]
	var rules: Array = []
	match k:
		1:
			rules.append([JELLY if jelly else PLAIN, 4, 0, 0, 0])
			if dash == 1:
				rules.append([JELLY_DASH if jelly else DASH, 6, 0, 0, 1])
		2:
			rules.append([PLAIN, 4, -side, 1, 0])
			rules.append([SLIDE, 3, 0, -1, 0])
			if dash == 1:
				rules.append([DASH, 6, 0, 0, 1])
		3:
			rules.append([DASH, 6, 0, 0, 1])
	var max_apex := 0
	for r: Array in rules:
		var table: Array = r[0]
		max_apex = maxi(max_apex, table[table.size() - 1][0])
	_gen += 1
	var gen := _gen
	var y_min := py - WIN_UP
	var y_max := mini(py + WIN_DOWN, h + PAD_T - 1)
	var found := PackedInt32Array()
	for a in range(0, max_apex + 1):
		var top := py - a
		if top < 1 or _bok[top * w + px] == 0:
			break
		var apex_hit := false
		for dir: int in [0, -1, 1]:
			var dx := 0
			var hor_hit := 0
			while dx <= WIN_X:
				var cx := px + dir * dx
				if dir == 0:
					if dx > 0:
						break
				elif dx == 0:
					dx += 1
					continue
				if cx < 0 or cx >= w or _bok[top * w + cx] == 0:
					break
				# Descente dans la colonne cx
				var fy := top
				var deepest := -1
				while fy <= y_max:
					var ci := fy * w + cx
					if _bok[ci] == 0:
						break
					var kc := _kind[ci]
					if kc != 0 and fy >= y_min and ci != i0:
						var c := _best_cost(rules, py - fy, dx, signi(cx - px))
						if c >= 0:
							deepest = fy
							if _stamp[ci] != gen:
								_stamp[ci] = gen
								_cost[ci] = c
								found.append(ci)
							elif c < _cost[ci]:
								_cost[ci] = c
					fy += 1
				if deepest >= 0:
					apex_hit = true
					hor_hit = dx
					for yy in range(top, deepest + 1):
						_mark(yy * w + cx)
				dx += 1
			# Déplacement au sommet jusqu'à la colonne la plus lointaine réussie
			if dir != 0:
				for d in range(1, hor_hit + 1):
					_mark(top * w + px + dir * d)
		if apex_hit:
			for yy in range(top, py + 1):
				_mark(yy * w + px)
	for ci in found:
		out.append(ci * 2 + _cost[ci])


func _best_cost(rules: Array, up: int, dx: int, dir: int) -> int:
	var best := -1
	for r: Array in rules:
		var forced: int = r[2]
		if forced != 0 and dir != forced:
			continue
		var vert: int = r[3]
		if vert == 1 and up < 0:
			continue
		if vert == -1 and up >= 0:
			continue
		var cost: int = r[4]
		if best >= 0 and cost >= best:
			continue
		if _allowed(r[0], r[1], up, dx):
			best = cost
	return best


static func _allowed(table: Array, fall_dx: int, up: int, dx: int) -> bool:
	if up > 0:
		for e: Array in table:
			if up <= e[0]:
				return dx <= e[1]
		return false
	return dx <= fall_dx + (-up) / 2


func _mark(i: int) -> void:
	_touched[i] = 1
	if i >= w:
		_touched[i - w] = 1


# ------------------------------------------------------------------ Résultats
func reached(p: Vector2i) -> bool:
	if p.x < 0 or p.x >= w or p.y < 0 or p.y >= h:
		return false
	var i := (p.y + PAD_T) * w + p.x
	return _seen[i * 2] == 1 or _seen[i * 2 + 1] == 1


func touched(p: Vector2i) -> bool:
	if p.x < 0 or p.x >= w or p.y + PAD_T < 0 or p.y >= h + PAD_B:
		return false
	return _touched[(p.y + PAD_T) * w + p.x] == 1


func reached_count() -> int:
	var cells := {}
	for s in _order:
		cells[s >> 1] = true
	return cells.size()


## États atteints aux cases données.
func states_at(cells: Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	for c: Vector2i in cells:
		if c.x < 0 or c.x >= w or c.y < 0 or c.y >= h:
			continue
		var i := (c.y + PAD_T) * w + c.x
		for d in 2:
			if _seen[i * 2 + d] == 1:
				out.append(i * 2 + d)
	return out


## Positions debout atteintes d'où l'on ne peut plus rejoindre `goal_states`.
func stuck(goal_states: PackedInt32Array) -> Array[Vector2i]:
	var ok := PackedByteArray()
	ok.resize(_seen.size())
	var stack := PackedInt32Array()
	for s in goal_states:
		if ok[s] == 0:
			ok[s] = 1
			stack.append(s)
	while not stack.is_empty():
		var s := stack[stack.size() - 1]
		stack.resize(stack.size() - 1)
		var preds: Variant = _preds[s]
		if preds == null:
			continue
		for p in preds as PackedInt32Array:
			if ok[p] == 0:
				ok[p] = 1
				stack.append(p)
	var out: Array[Vector2i] = []
	var cells := {}
	for s in _order:
		var i := s >> 1
		if ok[s] == 0 and _kind[i] == 1 and not cells.has(i):
			cells[i] = true
			out.append(Vector2i(i % w, i / w - PAD_T))
	out.sort()
	return out


# ------------------------------------------------------------------ Niveau
## Vérifie un niveau complet : départ P, assiette G atteignable, chaque objet
## atteignable, aucune impasse. Renvoie la liste des problèmes (vide si tout va bien).
static func check_level(rows: Array, dough_rise := 4) -> Array[String]:
	var r := Reach.new(rows, dough_rise)
	return r.check()


func check() -> Array[String]:
	var problems: Array[String] = []
	var start := Vector2i(-1, -1)
	var goal := Vector2i(-1, -1)
	for y in h:
		var row: String = _rows[y]
		var px := row.find("P")
		if px >= 0:
			start = Vector2i(px, y)
		var gx := row.find("G")
		if gx >= 0:
			goal = Vector2i(gx, y)
	if start.x < 0:
		problems.append("pas de départ P")
		return problems
	explore(start)
	var goal_states := PackedInt32Array()
	if goal.x < 0:
		problems.append("pas d'assiette G")
	else:
		goal_states = states_at([goal + Vector2i.LEFT, goal, goal + Vector2i.RIGHT])
		if goal_states.is_empty():
			problems.append("assiette G inatteignable (%d, %d)" % [goal.x, goal.y])
	for y in h:
		var row: String = _rows[y]
		for x in row.length():
			if ITEMS.contains(row[x]) and not touched(Vector2i(x, y)):
				problems.append("« %s » inatteignable en (%d, %d)" % [row[x], x, y])
	if not goal_states.is_empty():
		var s := stuck(goal_states)
		if not s.is_empty():
			problems.append("%d impasse(s), ex. %s" % [s.size(), str(s.slice(0, 6))])
	return problems
