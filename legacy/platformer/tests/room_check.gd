extends SceneTree
## Vérifie chaque salle de la bibliothèque (scripts/gen/rooms.gd), à l'endroit
## et retournée, pour chaque combinaison de ses ouvertures :
##   - taille de l'intérieur (18 × 10) et présence d'un emplacement « ! » ;
##   - chaque ouverture mène à toutes les autres (dans les deux sens) ;
##   - tous les objets (? T !) sont atteignables, sans impasse.
## La salle est entourée de petits « bouts » de salles voisines, raccordés
## exactement comme dans un vrai niveau.
## Usage : godot --headless --path . --script res://tests/room_check.gd [-- <nom> [map]]

const PAD_X := 2
const PAD_TOP := 4
const PAD_BOTTOM := 4

var _failures := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var only: String = args[0] if args.size() > 0 else ""
	var show_map := args.size() > 1 and args[1] == "map"
	for i in Rooms.LIST.size():
		var room: Dictionary = Rooms.LIST[i]
		if only != "" and room["name"] != only:
			continue
		_check_room(i, show_map)
	print("VÉRIFICATION DES SALLES : %d problème(s)" % _failures)
	quit(1 if _failures > 0 else 0)


func _check_room(index: int, show_map: bool) -> void:
	var room: Dictionary = Rooms.LIST[index]
	var name: String = room["name"]
	var rows: Array = room["rows"]
	if rows.size() != Rooms.INNER_H:
		_fail(name, "%d lignes au lieu de %d" % [rows.size(), Rooms.INNER_H])
		return
	for r: String in rows:
		if r.length() != Rooms.INNER_W:
			_fail(name, "ligne de %d caractères : « %s »" % [r.length(), r])
			return
	if "".join(rows).count("!") == 0:
		_fail(name, "aucun emplacement « ! »")
	var checks := 0
	for flipped: bool in [false, true]:
		var exits := Rooms.exits_of(index, flipped)
		for mask in range(1, 1 << exits.length()):
			var open := ""
			for b in exits.length():
				if mask & (1 << b):
					open += exits[b]
			checks += 1
			_check_variant(index, flipped, open, show_map and mask == (1 << exits.length()) - 1)
	print("%-18s %-5s diff %d : %d combinaisons vérifiées" % [name, room["exits"], room["diff"], checks])


func _check_variant(index: int, flipped: bool, open: String, show_map: bool) -> void:
	var label := "%s%s [%s]" % [Rooms.LIST[index]["name"], " (retournée)" if flipped else "", open]
	var room := Rooms.build(index, flipped, open)
	var w := Rooms.W + PAD_X * 2
	var h := Rooms.H + PAD_TOP + PAD_BOTTOM
	var grid: Array = []
	for y in h:
		var line: Array[String] = []
		line.resize(w)
		line.fill("#")
		grid.append(line)
	for y in Rooms.H:
		for x in Rooms.W:
			grid[y + PAD_TOP][x + PAD_X] = room[y][x]
	var anchors: Array[Vector2i] = []
	var s0 := PAD_X + Rooms.SHAFT_FROM
	var s1 := PAD_X + Rooms.SHAFT_TO
	if open.contains("L"):
		for y in range(Rooms.DOOR_FROM, Rooms.DOOR_TO + 1):
			for x in PAD_X:
				grid[y + PAD_TOP][x] = " "
		anchors.append(Vector2i(0, PAD_TOP + Rooms.DOOR_TO))
	if open.contains("R"):
		for y in range(Rooms.DOOR_FROM, Rooms.DOOR_TO + 1):
			for x in range(w - PAD_X, w):
				grid[y + PAD_TOP][x] = " "
		anchors.append(Vector2i(w - 1, PAD_TOP + Rooms.DOOR_TO))
	if open.contains("U"):
		# Salle du dessus : son sol (baguettes au-dessus du trou) et un peu d'espace.
		for x in range(s0 - 3, s1 + 4):
			grid[1][x] = " "
			grid[2][x] = " "
		for x in range(s0, s1 + 1):
			grid[3][x] = "="
		anchors.append(Vector2i(s0 - 2, 2))
	if open.contains("D"):
		# Salle du dessous : trou dans son plafond, puis une baguette où se poser.
		var top := PAD_TOP + Rooms.H
		for x in range(s0, s1 + 1):
			grid[top][x] = " "
			grid[top + 1][x] = " "
			grid[top + 2][x] = "="
		anchors.append(Vector2i(s0, top + 1))
	var rows: Array = []
	for line: Array in grid:
		rows.append("".join(line))

	var reach := Reach.new(rows)
	reach.explore(anchors[0])
	for a in anchors:
		if not reach.reached(a):
			_fail(label, "ouverture en %s inatteignable depuis %s" % [a, anchors[0]])
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			if "?T!".contains(row[x]) and not reach.touched(Vector2i(x, y)):
				_fail(label, "« %s » inatteignable en (%d, %d) de la salle" % [row[x], x - PAD_X, y - PAD_TOP])
	var stuck := reach.stuck(reach.states_at([anchors[0]]))
	if not stuck.is_empty():
		var local: Array[Vector2i] = []
		for p in stuck.slice(0, 6):
			local.append(p - Vector2i(PAD_X, PAD_TOP))
		_fail(label, "%d impasse(s) (coordonnées de la salle), ex. %s" % [stuck.size(), str(local)])
	# Dans l'autre sens : chaque ouverture ramène à la première.
	for a in anchors.slice(1):
		var back := Reach.new(rows)
		back.explore(a)
		if not back.reached(anchors[0]):
			_fail(label, "retour impossible de %s vers %s" % [a, anchors[0]])
	if show_map:
		for y in rows.size():
			var line := ""
			for x in (rows[y] as String).length():
				var c: String = rows[y][x]
				if c == " " and reach.reached(Vector2i(x, y)):
					c = "."
				elif c == " " and reach.touched(Vector2i(x, y)):
					c = ","
				line += c
			print("%3d %s" % [y - PAD_TOP, line])


func _fail(what: String, msg: String) -> void:
	_failures += 1
	print("  PROBLÈME  %s : %s" % [what, msg])
