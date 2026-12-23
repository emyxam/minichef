class_name Defs
extends RefCounted
## Données de jeu du rogue-like : armes, bonus, ennemis, boss, étages, recettes.
## Les numéros d'image (frame, row) renvoient aux planches de assets/td
## (voir tools/gen_art_td.py et game/data/spr.gd).

const TILE := 16

# ------------------------------------------------------------------- armes
## rate : tirs par seconde · dmg : dégâts par projectile · speed : px/s
## spread : dispersion totale (degrés) · count : projectiles par tir
## life : durée de vie (s) · bullet : image dans bullets.svg · sfx : bruitage du tir
## pierce / bounce : traversées et rebonds de base · burn : chance d'enflammer
## shake : secousse de l'écran à chaque tir
## Facultatif : slow (chance de ralentir) · homing (tête chercheuse)
##   explode / explode_dmg (rayon et dégâts de l'explosion à l'impact)
##   boomerang (revient vers le chef) · spinup (s pour atteindre la pleine cadence)
##   orient (l'image suit la trajectoire)
const WEAPONS := {
	"pepper": {"name": "Poivrier", "desc": "Rafales de poivre rose. Fidèle, jamais à sec.", "frame": 0,
		"rate": 5.5, "dmg": 3.0, "speed": 330.0, "spread": 5.0, "count": 1, "life": 0.62, "bullet": 0,
		"pierce": 0, "bounce": 0, "burn": 0.0, "shake": 0.6, "radius": 2.5, "sfx": "shoot_pepper"},
	"siphon": {"name": "Siphon à chantilly", "desc": "Gerbe de crème à courte portée.", "frame": 1,
		"rate": 1.7, "dmg": 3.0, "speed": 270.0, "spread": 34.0, "count": 6, "life": 0.36, "bullet": 1,
		"pierce": 0, "bounce": 0, "burn": 0.0, "shake": 2.5, "radius": 3.0, "sfx": "shoot_spray"},
	"olives": {"name": "Lance-olives", "desc": "Des olives qui rebondissent sur les murs.", "frame": 2,
		"rate": 3.2, "dmg": 5.0, "speed": 250.0, "spread": 4.0, "count": 1, "life": 1.3, "bullet": 2,
		"pierce": 0, "bounce": 2, "burn": 0.0, "shake": 1.2, "radius": 3.0, "sfx": "shoot_olive"},
	"torch": {"name": "Chalumeau", "desc": "Flamme continue, courte, qui enflamme.", "frame": 3,
		"rate": 15.0, "dmg": 1.3, "speed": 210.0, "spread": 12.0, "count": 1, "life": 0.3, "bullet": 3,
		"pierce": 1, "bounce": 0, "burn": 0.12, "shake": 0.3, "radius": 3.5, "sfx": "shoot_flame", "orient": true},
	"cork": {"name": "Tire-bouchon", "desc": "Bouchons lourds qui traversent tout.", "frame": 4,
		"rate": 1.4, "dmg": 13.0, "speed": 480.0, "spread": 0.0, "count": 1, "life": 0.9, "bullet": 4,
		"pierce": 3, "bounce": 0, "burn": 0.0, "shake": 3.0, "radius": 3.0, "sfx": "shoot_cork", "orient": true},
	"mixer": {"name": "Batteur électrique", "desc": "Démarre doucement, puis crache des noisettes à toute vitesse.", "frame": 5,
		"rate": 12.0, "dmg": 1.7, "speed": 340.0, "spread": 10.0, "count": 1, "life": 0.55, "bullet": 18,
		"pierce": 0, "bounce": 0, "burn": 0.0, "shake": 0.4, "radius": 2.3, "sfx": "shoot_mixer", "spinup": 0.9},
	"eggs": {"name": "Lance-œufs", "desc": "Des œufs qui éclatent en omelette brûlante.", "frame": 6,
		"rate": 1.25, "dmg": 5.0, "speed": 230.0, "spread": 2.0, "count": 1, "life": 0.85, "bullet": 12,
		"pierce": 0, "bounce": 0, "burn": 0.0, "shake": 2.0, "radius": 3.5, "sfx": "shoot_egg",
		"explode": 30.0, "explode_dmg": 11.0},
	"baguette": {"name": "Baguette laser", "desc": "Un trait de croûte qui transperce toute une rangée.", "frame": 7,
		"rate": 1.6, "dmg": 9.0, "speed": 640.0, "spread": 0.0, "count": 1, "life": 0.7, "bullet": 13,
		"pierce": 99, "bounce": 0, "burn": 0.0, "shake": 2.2, "radius": 2.5, "sfx": "shoot_baguette", "orient": true},
	"knives": {"name": "Couteaux de lancer", "desc": "Trois lames en éventail qui traversent un ennemi.", "frame": 8,
		"rate": 2.4, "dmg": 4.0, "speed": 360.0, "spread": 18.0, "count": 3, "life": 0.55, "bullet": 14,
		"pierce": 1, "bounce": 0, "burn": 0.0, "shake": 1.0, "radius": 2.5, "sfx": "shoot_knife", "orient": true},
	"salt": {"name": "Salière chercheuse", "desc": "Des cristaux de sel qui trouvent tout seuls leur cible.", "frame": 9,
		"rate": 4.2, "dmg": 2.8, "speed": 220.0, "spread": 22.0, "count": 1, "life": 1.1, "bullet": 15,
		"pierce": 0, "bounce": 0, "burn": 0.0, "shake": 0.5, "radius": 2.5, "sfx": "shoot_salt", "homing": 2.5},
	"sorbet": {"name": "Pistolet à sorbet", "desc": "Chaque boule glacée ralentit l'ennemi touché.", "frame": 10,
		"rate": 3.4, "dmg": 3.6, "speed": 280.0, "spread": 4.0, "count": 1, "life": 0.75, "bullet": 16,
		"pierce": 0, "bounce": 0, "burn": 0.0, "shake": 0.8, "radius": 3.0, "sfx": "shoot_sorbet", "slow": 1.0},
	"wok": {"name": "Wok boomerang", "desc": "Part en tournoyant, traverse tout, et revient dans la main.", "frame": 11,
		"rate": 1.15, "dmg": 7.0, "speed": 300.0, "spread": 0.0, "count": 1, "life": 1.6, "bullet": 17,
		"pierce": 99, "bounce": 0, "burn": 0.0, "shake": 1.5, "radius": 4.5, "sfx": "shoot_wok", "boomerang": true},
}
const STARTER_WEAPON := "pepper"
## Ordre d'affichage (râtelier de la brigade, collection).
const WEAPON_ORDER: Array[String] = ["pepper", "siphon", "cork", "knives", "sorbet", "salt", "mixer", "eggs",
	"baguette", "wok", "olives", "torch"]
## Armes trouvables dès le départ ; le Lance-olives et le Chalumeau se débloquent en cuisine.
const BASE_WEAPON_POOL: Array[String] = ["siphon", "cork", "knives", "sorbet", "salt", "mixer", "eggs", "baguette", "wok"]
## Nombre d'armes portées en même temps.
const WEAPON_SLOTS := 3

# ------------------------------------------------------------------- bonus
## Chaque bonus modifie les statistiques de la partie (voir Game.STAT_DEFAULTS).
## mul : multiplie · add : ajoute · special : traité à part.
const BONUSES := {
	"cayenne": {"name": "Poivre de Cayenne", "desc": "+25 % de dégâts", "icon": 0, "mul": {"dmg": 1.25}},
	"coffee": {"name": "Café serré", "desc": "+22 % de cadence de tir", "icon": 1, "mul": {"rate": 1.22}},
	"clogs": {"name": "Sabots de chef", "desc": "+12 % de vitesse de course", "icon": 2, "mul": {"move": 1.12}},
	"yeast": {"name": "Levure", "desc": "Projectiles plus gros, +12 % de dégâts", "icon": 3, "mul": {"size": 1.35, "dmg": 1.12}},
	"double": {"name": "Double portion", "desc": "Un projectile de plus à chaque tir", "icon": 4, "add": {"shots": 1}, "mul": {"dmg": 0.85}},
	"puff": {"name": "Pâte feuilletée", "desc": "Les projectiles traversent un ennemi de plus", "icon": 5, "add": {"pierce": 1}},
	"bouncy": {"name": "Sauce élastique", "desc": "Les projectiles rebondissent sur les murs", "icon": 6, "add": {"bounce": 1}},
	"espelette": {"name": "Piment d'Espelette", "desc": "20 % de chances d'enflammer", "icon": 7, "add": {"burn": 0.2}},
	"frosting": {"name": "Glaçage", "desc": "18 % de chances de ralentir l'ennemi", "icon": 8, "add": {"slow": 0.18}},
	"magnet": {"name": "Aimant à frigo", "desc": "Attire pièces et ingrédients de loin", "icon": 9, "add": {"magnet": 70.0}},
	"apron": {"name": "Tablier renforcé", "desc": "+1 cœur maximum (et soigne 1 cœur)", "icon": 10, "special": "max_hp"},
	"broth": {"name": "Bouillon de grand-mère", "desc": "Soigne tous les cœurs", "icon": 11, "special": "heal", "stack": false},
	"oil": {"name": "Glissade huilée", "desc": "La glissade se recharge 35 % plus vite", "icon": 12, "mul": {"dodge_cd": 0.65}},
	"popcorn": {"name": "Pop-corn", "desc": "La glissade fait éclater 8 grains autour du chef", "icon": 13, "add": {"popcorn": 8}},
	"eye": {"name": "Œil du chef", "desc": "Les projectiles visent un peu tout seuls", "icon": 14, "add": {"homing": 1.0}},
	"slowcook": {"name": "Couteau du chef", "desc": "+30 % de portée et de vitesse des projectiles", "icon": 15, "mul": {"range": 1.3, "shot_speed": 1.3}},
	"tip": {"name": "Pourboire", "desc": "+50 % de pièces", "icon": 16, "mul": {"coins": 1.5}},
	"timer": {"name": "Minuteur", "desc": "Le plat du jour cuit 25 % moins vite", "icon": 17, "mul": {"cook": 0.75}},
	"lastcall": {"name": "Coup de feu", "desc": "+60 % de dégâts quand il reste 1 cœur ou moins", "icon": 18, "add": {"lastcall": 0.6}},
	"salt": {"name": "Sel de Guérande", "desc": "Chaque salle nettoyée : 25 % de chances d'un demi-cœur", "icon": 19, "add": {"salt": 0.25}},
}

# ------------------------------------------------------------------ ennemis
## row : ligne dans enemies.svg · hp : points de vie (étage 1) · speed : px/s
## radius : rayon du corps · cost : poids dans le budget d'une salle
## fly : vole par-dessus les obstacles · min_floor : premier étage où il apparaît
const ENEMIES := {
	"fly": {"name": "Mouche", "row": 0, "hp": 7.0, "speed": 62.0, "radius": 5.0, "cost": 1, "fly": true, "coin": 0.25},
	"meatball": {"name": "Boulette", "row": 1, "hp": 18.0, "speed": 34.0, "radius": 7.0, "cost": 2, "coin": 0.45},
	"pea": {"name": "Cosse sniper", "row": 2, "hp": 13.0, "speed": 18.0, "radius": 6.0, "cost": 2, "coin": 0.45},
	"chili": {"name": "Piment kamikaze", "row": 3, "hp": 11.0, "speed": 52.0, "radius": 6.0, "cost": 2, "coin": 0.4},
	"onion": {"name": "Oignon pleureur", "row": 4, "hp": 24.0, "speed": 22.0, "radius": 7.0, "cost": 3, "coin": 0.6},
	"carrot": {"name": "Carotte tireuse", "row": 5, "hp": 14.0, "speed": 30.0, "radius": 6.0, "cost": 3, "coin": 0.55},
	"ice": {"name": "Glaçon fou", "row": 6, "hp": 22.0, "speed": 70.0, "radius": 7.0, "cost": 3, "coin": 0.6},
}

# --------------------------------------------------------------------- boss
## patterns : attaques enchaînées, plus rapides sous 50 % de vie.
const BOSSES := [
	{"name": "Mama Boulette", "title": "La reine du garde-manger", "row": 0, "hp": 420.0, "radius": 20.0, "speed": 30.0,
		"patterns": ["ring", "charge", "summon_meatball", "spread", "ring_double"], "bullet": 9},
	{"name": "Le Piment Furieux", "title": "Il a le sang chaud", "row": 1, "hp": 560.0, "radius": 18.0, "speed": 40.0,
		"patterns": ["spiral", "dash_fire", "spread", "summon_chili", "ring_double"], "bullet": 6},
	{"name": "Le Chou Givré", "title": "Cœur de glace, feuilles tranchantes", "row": 2, "hp": 640.0, "radius": 20.0, "speed": 26.0,
		"patterns": ["leaf_wall", "spread_fan", "spiral_double", "summon_ice", "ring"], "bullet": 10},
]

# ------------------------------------------------------------------- étages
## rooms : nombre de salles (hors départ) · budget : poids d'ennemis par vague
## waves : nombre de vagues max · cook : durée de cuisson du plat du jour (s)
const FLOORS := [
	{"name": "Le Garde-manger", "theme": "pantry", "rooms": 8, "budget": [4, 6], "waves": 2, "cook": 240.0, "hp_mult": 1.0,
		"enemies": ["fly", "meatball", "pea", "onion"], "dish": "Tarte à la tomate", "dish_icon": "tomato",
		"bg": Color(0.11, 0.07, 0.07), "tint": Color(1.0, 0.97, 0.92), "big_prop": 6},
	{"name": "Les Fourneaux", "theme": "kitchen", "rooms": 10, "budget": [7, 10], "waves": 2, "cook": 280.0, "hp_mult": 1.3,
		"enemies": ["fly", "meatball", "pea", "chili", "carrot", "onion"], "dish": "Gratin dauphinois", "dish_icon": "cheese",
		"bg": Color(0.09, 0.07, 0.09), "tint": Color(1.0, 0.95, 0.9), "big_prop": 7},
	{"name": "La Chambre froide", "theme": "cold", "rooms": 12, "budget": [9, 13], "waves": 3, "cook": 330.0, "hp_mult": 1.5,
		"enemies": ["fly", "chili", "carrot", "onion", "ice", "pea"], "dish": "Soufflé glacé", "dish_icon": "egg",
		"bg": Color(0.05, 0.07, 0.1), "tint": Color(0.92, 0.97, 1.05), "big_prop": 8},
]

# ----------------------------------------------------------------- recettes
## Ingrédients : tomato, cheese, flour, egg (communs) ; saffron, truffle,
## vanilla, chocolate (rares, laissés par les boss). On les garde toujours,
## même quand la partie est perdue. Chaque recette débloque une amélioration
## permanente.
const RECIPES := {
	"omelette": {"name": "Omelette au fromage", "desc": "+1 cœur au départ de chaque partie",
		"needs": {"egg": 2, "cheese": 2}, "unlock": "heart"},
	"crepes": {"name": "Crêpes au sucre", "desc": "Glissade 25 % plus rapide à recharger",
		"needs": {"flour": 3, "egg": 2}, "unlock": "dodge"},
	"pizza": {"name": "Pizza Margherita", "desc": "Le Lance-olives apparaît dans le donjon",
		"needs": {"tomato": 3, "cheese": 2, "flour": 2}, "unlock": "olives"},
	"gratin": {"name": "Gratin du chef", "desc": "Départ avec 20 pièces",
		"needs": {"cheese": 3, "flour": 2, "tomato": 2}, "unlock": "coins"},
	"risotto": {"name": "Risotto truffé au safran", "desc": "Le Chalumeau apparaît dans le donjon",
		"needs": {"saffron": 1, "truffle": 1, "cheese": 2}, "unlock": "torch"},
	"fondant": {"name": "Fondant choco-vanille", "desc": "Départ avec un bonus au choix",
		"needs": {"vanilla": 1, "chocolate": 1, "egg": 2, "flour": 1}, "unlock": "start_bonus"},
}
const RECIPE_ORDER: Array[String] = ["omelette", "crepes", "pizza", "gratin", "risotto", "fondant"]

const COMMON_INGREDIENTS: Array[String] = ["tomato", "cheese", "flour", "egg"]
const RARE_INGREDIENTS: Array[String] = ["saffron", "truffle", "vanilla", "chocolate"]

# ----------------------------------------------------------------- boutique
const SHOP_PRICES := {"heart": 12, "bonus": 30, "weapon": 38, "rare": 26}
