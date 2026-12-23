extends SceneTree
## Test de masse du générateur de niveaux : génère de nombreux niveaux (toutes les
## étapes, graines 1..N) et vérifie avec Reach que chacun est faisable :
## départ et assiette présents, tout est atteignable, aucune impasse.
## Mesure aussi le nombre de tirages nécessaires et le temps de génération.
##
## Usage :
##   godot --headless --path . --script res://tests/level_check.gd [-- <nombre de graines>]
##   godot ... -- seed <graine> <étape> [map]   (un seul niveau, carte affichée)

var _failures := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() >= 3 and args[0] == "seed":
		_one(int(args[1]), int(args[2]), args.size() > 3 and args[3] == "map")
	else:
		_mass(int(args[0]) if args.size() > 0 else 50)
	print("VÉRIFICATION DES NIVEAUX : %d problème(s)" % _failures)
	quit(1 if _failures > 0 else 0)


func _mass(count: int) -> void:
	for stage in LevelGen.STAGES:
		var total_ms := 0
		var worst_ms := 0
		var attempts := 0
		var worst_attempts := 0
		var rooms := {}
		for s in range(1, count + 1):
			var t := Time.get_ticks_msec()
			var level := LevelGen.generate(s, stage)
			var ms := Time.get_ticks_msec() - t
			total_ms += ms
			worst_ms = maxi(worst_ms, ms)
			attempts += int(level.get("attempts", 0))
			worst_attempts = maxi(worst_attempts, int(level.get("attempts", 0)))
			for r: String in level.get("rooms", []):
				rooms[r] = rooms.get(r, 0) + 1
			_validate(level, "graine %d étape %d" % [s, stage + 1])
		print("Étape %d : %d niveaux, %.0f ms en moyenne (pire %d ms), %.2f tirages en moyenne (pire %d), %d salles différentes" % [
			stage + 1, count, float(total_ms) / count, worst_ms, float(attempts) / count, worst_attempts, rooms.size()])


func _one(seed_value: int, stage: int, show_map: bool) -> void:
	var t := Time.get_ticks_msec()
	var level := LevelGen.generate(seed_value, stage - 1)
	print("%s — graine %d, %d ms, %d tirage(s), chemin %d salles, %d annexes, %.0f s, rare %s" % [
		level["name"], seed_value, Time.get_ticks_msec() - t, level.get("attempts", 0),
		level["path"], level["sides"], level["time"], level["rare"]])
	print("Salles : ", ", ".join(level["rooms"]))
	_validate(level, "graine %d étape %d" % [seed_value, stage])
	if show_map:
		var map: Array = level["map"]
		for y in map.size():
			print("%3d %s" % [y, map[y]])


func _validate(level: Dictionary, label: String) -> void:
	if level.is_empty():
		_fail(label, "aucun niveau généré")
		return
	var problems := Reach.check_level(level["map"], int(Levels.get_param(level, "dough_rise")))
	for p in problems:
		_fail(label, p)
	if Levels.count_char(level, "P") != 1 or Levels.count_char(level, "G") != 1:
		_fail(label, "il faut exactement un départ et une assiette")
	if Levels.count_char(level, "R") != 1 or not Catalog.is_rare(level["rare"]):
		_fail(label, "il faut exactement un ingrédient rare")


func _fail(label: String, what: String) -> void:
	_failures += 1
	if _failures <= 30:
		print("  PROBLÈME  %s : %s" % [label, what])
