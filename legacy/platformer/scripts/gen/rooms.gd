class_name Rooms
extends RefCounted
## Bibliothèque de SALLES faites à la main, que le générateur (LevelGen) choisit,
## retourne et enchaîne à chaque partie.
##
## Une salle fait 20 × 12 cases. Seul l'intérieur (18 × 10) est décrit ici :
## le générateur ajoute le cadre (plafond, sol, murs) et ses ouvertures.
## Dans l'intérieur, « . » = vide (pour garder l'alignement lisible).
##
## Ouvertures (« exits ») — identiques pour toutes les salles, pour qu'elles se raccordent :
##   L / R : porte de 4 cases de haut dans le mur gauche / droit, au ras du sol
##           (lignes 6 à 9 de l'intérieur) ;
##   U     : trou de 4 cases dans le plafond (colonnes 7 à 10 de l'intérieur).
##           Pour monter, la salle doit permettre de se tenir debout juste sous
##           le trou (en général une baguette « ==== » à la ligne 1, colonnes 7 à 10) ;
##   D     : baguettes « ==== » dans le sol, sous les colonnes 7 à 10 (↓ pour descendre).
## Les ouvertures inutiles sont murées par le générateur.
##
## Caractères propres aux salles (en plus de la légende de Levels) :
##   ?  emplacement d'ingrédient commun (rempli ou non au hasard)
##   T  emplacement de trésor : ingrédient rare ou cuillère d'or (ou ingrédient commun)
##   !  emplacement de repère : départ, assiette ou drapeau selon la place de la salle
##
## "diff" : difficulté de 1 à 3. "side" : salle annexe (cul-de-sac à trésor).
## tests/room_check.gd vérifie que chaque salle se traverse d'une ouverture à
## l'autre dans les deux sens et que tout y est atteignable.

const W := 20
const H := 12
const INNER_W := 18
const INNER_H := 10
## Colonnes (dans la salle complète) du trou de plafond et des baguettes du sol.
const SHAFT_FROM := 8
const SHAFT_TO := 11
## Lignes (dans la salle complète) des portes gauche et droite.
const DOOR_FROM := 7
const DOOR_TO := 10

const LIST := [
	# ------------------------------------------------------------- Couloirs
	{
		"name": "comptoir", "exits": "LR", "diff": 1,
		"rows": [
			"####..............",
			"#T%%..............",
			"#%%%..............",
			"####...?..?.......",
			"......======......",
			"..................",
			"...?..............",
			"..===........?....",
			".........BB..B....",
			"..!....BBBBT.B..?.",
		],
	},
	{
		"name": "bocaux", "exits": "LR", "diff": 1,
		"rows": [
			"..................",
			".............T....",
			"...........=======",
			"..................",
			".......?..........",
			"......BBBB........",
			"..................",
			"..?.........==....",
			"..BB..............",
			".!BB.....?....B...",
		],
	},
	{
		"name": "beurre", "exits": "LR", "diff": 1,
		"rows": [
			"..................",
			"..................",
			"..................",
			"..................",
			"......?....?......",
			".....===...===....",
			"..................",
			"........?..?......",
			"...##bbbbbbbb##...",
			".!.##^^^^^^^^##...",
		],
	},
	{
		"name": "gelée", "exits": "LR", "diff": 1,
		"rows": [
			"..................",
			"..T........?......",
			"=====....=====....",
			"..................",
			"..................",
			"..................",
			"..................",
			"..................",
			"......?...........",
			".!.....j.....?....",
		],
	},
	{
		"name": "caramel", "exits": "LR", "diff": 2,
		"rows": [
			"..................",
			"..................",
			"..................",
			"..................",
			"..................",
			"........?.........",
			".......===........",
			"..................",
			"....##~~~~~~~~##..",
			".!..##~~~~~~~~##..",
		],
	},
	{
		"name": "râpe", "exits": "LR", "diff": 2,
		"rows": [
			"..................",
			"..................",
			"..................",
			"..........?.......",
			".........===......",
			"..................",
			".....?.......?....",
			"....BB.......BB...",
			".!..BB...B...BB...",
			"....BB^^^B^^^BB...",
		],
	},
	{
		"name": "mouches", "exits": "LR", "diff": 2,
		"rows": [
			"..................",
			"..................",
			"..................",
			"...?..........?...",
			"..===........===..",
			"........M.........",
			"..................",
			"......?....?......",
			".....====.===.....",
			".!...........M....",
		],
	},
	{
		"name": "spatule", "exits": "LR", "diff": 2,
		"rows": [
			"..................",
			"..................",
			"..................",
			".........?........",
			"..................",
			"..................",
			"..................",
			"!..H-----------...",
			"##..............##",
			"##^^^^^^^^^^^^^^##",
		],
	},
	{
		"name": "pop-corn", "exits": "LR", "diff": 2,
		"rows": [
			"..................",
			"..................",
			"..................",
			"......?.....?.....",
			".....===...===....",
			"..................",
			"..?............?..",
			".===..........===.",
			"...oooooooooooo...",
			".!.^^^^^^^^^^^^...",
		],
	},
	{
		"name": "pétrin", "exits": "LR", "diff": 2,
		"rows": [
			"..................",
			"..................",
			".......T..........",
			"......===.........",
			"..................",
			"..................",
			"..................",
			"..................",
			"..........?.......",
			".!..FFddddFF....?.",
		],
	},
	{
		"name": "biscuits", "exits": "LR", "diff": 3,
		"rows": [
			"..................",
			"..................",
			"..................",
			"..................",
			".........?........",
			"..................",
			".....k...k...k....",
			"!.................",
			"##..............##",
			"##^^^^^^^^^^^^^^##",
		],
	},
	{
		"name": "nid de mouches", "exits": "LR", "diff": 3,
		"rows": [
			"..................",
			"..................",
			"........T.........",
			".......===........",
			"..........M.......",
			"....M.............",
			"..===.......===...",
			"..................",
			"..................",
			".!.....^^^^.....?.",
		],
	},
	# ------------------------------------------------- Salles à étages (U et D)
	{
		"name": "étagères", "exits": "LRUD", "diff": 1,
		"rows": [
			"..................",
			".......====.......",
			"..................",
			"...?.......?......",
			"..====...====.....",
			"..................",
			".............?....",
			"......====..===...",
			"..................",
			".!..............?.",
		],
	},
	{
		"name": "puits", "exits": "LRUD", "diff": 1,
		"rows": [
			"..................",
			".......====.......",
			"..................",
			"..?...............",
			".====..====..?....",
			"............===...",
			"..................",
			".......====.......",
			"..................",
			".!.............T..",
		],
	},
	{
		"name": "réchaud", "exits": "LRUD", "diff": 2,
		"rows": [
			"..................",
			".......====.......",
			"..................",
			"..................",
			".......====.......",
			"...*..........*...",
			"..................",
			"..===........===..",
			"..................",
			".!..FFFF..FFFF..?.",
		],
	},
	{
		"name": "monte-charge", "exits": "LRUD", "diff": 2,
		"rows": [
			"..................",
			".......====.......",
			"..................",
			"..................",
			"...?..............",
			"..===....V........",
			".........|........",
			".........|........",
			".........|....?...",
			".!.......|........",
		],
	},
	{
		"name": "gelée verticale", "exits": "LRUD", "diff": 2,
		"rows": [
			"..................",
			".......====.......",
			"..................",
			"....?.......?.....",
			"...===.....===....",
			"..................",
			"..................",
			"..................",
			"..................",
			".!......j.......?.",
		],
	},
	{
		"name": "cheminée", "exits": "UD", "diff": 2,
		"rows": [
			"#######....#######",
			"#######....#######",
			"###T%%%....#######",
			"###%%%%....#######",
			"#######....#######",
			"#######....#######",
			"#######....#######",
			"#######....#######",
			"#######....#######",
			"#######..!.#######",
		],
	},
	{
		"name": "trappe", "exits": "LRD", "diff": 1,
		"rows": [
			"..................",
			"..................",
			"..................",
			"....?........?....",
			"...===......===...",
			"..................",
			"..................",
			"..................",
			".....B......B.....",
			".!..BB......BB..?.",
		],
	},
	{
		"name": "trappe au caramel", "exits": "LRD", "diff": 2,
		"rows": [
			"..................",
			"..................",
			"...?..........?...",
			"..===........===..",
			"..................",
			"......?....?......",
			".....===..===.....",
			"..................",
			"..................",
			".!.~~~~....~~~~.?.",
		],
	},
	# ------------------------------------------------- Salles annexes (trésors)
	{
		"name": "garde-manger", "exits": "L", "diff": 1, "side": true,
		"rows": [
			"..................",
			"..................",
			"..........T.......",
			".........====.....",
			"..................",
			"..................",
			"...?.......====...",
			"..====............",
			"..................",
			".!.......?.....T..",
		],
	},
	{
		"name": "cachette", "exits": "L", "diff": 2, "side": true,
		"rows": [
			"..................",
			"..................",
			"..................",
			"....?.....?.......",
			"...===...===......",
			"..................",
			"..........########",
			"..........%%%%%%%#",
			"..........%%%%%%T#",
			".!........########",
		],
	},
	{
		"name": "cave", "exits": "U", "diff": 1, "side": true,
		"rows": [
			"..................",
			".......====.......",
			"..................",
			"..................",
			".......====.......",
			"..................",
			"..................",
			"..T....====....T..",
			".====........====.",
			".!...?......?.....",
		],
	},
	{
		"name": "grenier", "exits": "D", "diff": 1, "side": true,
		"rows": [
			"..................",
			"..................",
			"..................",
			"...T..........T...",
			"..===........===..",
			"..................",
			"......?....?......",
			".....===..===.....",
			"..................",
			"..?.....!.......?.",
		],
	},
]


## Ouvertures d'une salle, retournée ou non (le retournement échange L et R).
static func exits_of(index: int, flipped: bool) -> String:
	var e: String = LIST[index]["exits"]
	if not flipped:
		return e
	var out := ""
	for c in e:
		out += {"L": "R", "R": "L"}.get(c, c)
	return out


## Intérieur d'une salle (18 × 10), retourné horizontalement si demandé.
static func inner_rows(index: int, flipped: bool) -> Array[String]:
	var out: Array[String] = []
	for row: String in LIST[index]["rows"]:
		var r := row.replace(".", " ").rpad(INNER_W)
		if flipped:
			r = _mirror(r)
		out.append(r)
	return out


## Retourne une ligne en gardant les spatules « H--- » dans le bon sens.
static func _mirror(row: String) -> String:
	var r := row.reverse()
	var re := RegEx.create_from_string("(-+)H")
	var m := re.search(r)
	while m:
		var run := m.get_string(1)
		r = r.substr(0, m.get_start()) + "H" + run + r.substr(m.get_end())
		m = re.search(r, m.get_start() + run.length() + 1)
	return r


## Salle complète (20 × 12) : cadre, ouvertures `open` et intérieur.
static func build(index: int, flipped: bool, open: String) -> Array[String]:
	var inner := inner_rows(index, flipped)
	var out: Array[String] = []
	for y in H:
		var row := ""
		for x in W:
			row += _frame_char(x, y, open, inner)
		out.append(row)
	return out


static func _frame_char(x: int, y: int, open: String, inner: Array[String]) -> String:
	var in_shaft := x >= SHAFT_FROM and x <= SHAFT_TO
	var in_door := y >= DOOR_FROM and y <= DOOR_TO
	if y == 0:
		return " " if in_shaft and open.contains("U") else "#"
	if y == H - 1:
		return "=" if in_shaft and open.contains("D") else "#"
	if x == 0:
		return " " if in_door and open.contains("L") else "#"
	if x == W - 1:
		return " " if in_door and open.contains("R") else "#"
	return inner[y - 1][x - 1]
