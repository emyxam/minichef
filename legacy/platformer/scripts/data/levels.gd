class_name Levels
extends RefCounted
## Format des niveaux : une carte ASCII (une tuile de 16 px par caractère).
## Tous les niveaux sont GÉNÉRÉS à chaque partie (LevelGen), à partir de salles
## faites à la main (Rooms) ; Reach vérifie que tout reste accessible.
##
## Concept : le niveau CUIT EN TEMPS RÉEL. La jauge de cuisson avance dès que le
## chef bouge (Cru → Saisi → Doré → Brûlé) et le terrain change avec elle.
## Les niveaux s'explorent dans tous les sens : salles à étages, caves, greniers.
##
## Légende :
##   #  sol (bois du plan de travail ou métal du fourneau, selon "theme")
##   B  morceau de sucre (bloc)        =  baguette (traversable, ↓ pour descendre)
##   b  beurre : fond quand la chaleur monte ("butter_melt")
##   ~  caramel : liquide brûlant, puis durcit et devient un sol ("caramel_set")
##   d  pâte : lève de "dough_rise" cases entre "dough_start" et "dough_end"
##   o  pop-corn : éclate à "popcorn_at" et devient une plateforme
##   k  biscuit friable : cède sous les pieds, puis se reforme
##   j  gelée : fait rebondir très haut
##   H---  spatule mobile horizontale (2 cases) : va et vient sur toute la ligne de « - »
##   V     spatule mobile verticale (2 cases) : monte et descend sur la colonne de « | » en dessous
##   %  passage secret : ressemble au sol, mais se traverse (révélé quand on entre)
##   F  brûleur (dans le sol) : s'allume de plus en plus souvent
##   ^  râpe (mortelle)     M  mouche (mortelle, tranchée par le dash)
##   *  gros sel : recharge le dash     !  drapeau : point de reprise
##   P  départ du chef      G  assiette (fin du niveau)
##   t  tomate   c  fromage   f  farine   e  œuf   (ingrédients communs)
##   R  ingrédient RARE du niveau ("rare")         $  cuillère d'or (secret)
##
## "time" : durée de cuisson en secondes avant que le plat ne brûle.
## "rare" : l'ingrédient rare caché dans le niveau (il y en a toujours un).
## "butter_melt", "caramel_set"... : seuils de cuisson (voir DEFAULTS), tirés au hasard.
## "hints" (facultatif) : panneaux [colonne, ligne, texte].

const DEFAULTS := {
	"butter_melt": 0.35,
	"caramel_set": 0.5,
	"dough_start": 0.15,
	"dough_end": 0.55,
	"dough_rise": 4,
	"popcorn_at": 0.3,
}


static func get_param(level: Dictionary, key: String) -> Variant:
	return level.get(key, DEFAULTS[key])


## Nombre d'occurrences d'un caractère dans la carte d'un niveau.
static func count_char(level: Dictionary, ch: String) -> int:
	var n := 0
	for row: String in level["map"]:
		n += row.count(ch)
	return n


static func spoon_count(level: Dictionary) -> int:
	return count_char(level, "$")


## Ingrédients communs présents dans un niveau : id -> quantité.
static func common_counts(level: Dictionary) -> Dictionary:
	var out := {}
	for ch: String in INGREDIENT_CHARS:
		var n := count_char(level, ch)
		if n > 0:
			out[INGREDIENT_CHARS[ch]] = n
	return out


const INGREDIENT_CHARS := {"t": "tomato", "c": "cheese", "f": "flour", "e": "egg"}
