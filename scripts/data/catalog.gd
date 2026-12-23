class_name Catalog
extends RefCounted
## Données de jeu statiques (ingrédients et recettes).
## Phase 1 : migrer vers des Resources typées (IngredientData / RecipeData en .tres)
## pour pouvoir les éditer dans l'inspecteur.

## Ingrédients communs, dans l'ordre d'affichage du HUD et de la cuisine.
const INGREDIENT_ORDER: Array[String] = ["tomato", "cheese", "flour", "egg"]
## Ingrédients rares : un seul par niveau, caché ou difficile d'accès.
const RARE_ORDER: Array[String] = ["saffron", "truffle", "vanilla", "chocolate"]

## id -> { name, frame, rare } ; frame = index dans ingredients.svg ou rare.svg
const INGREDIENTS := {
	"tomato": {"name": "Tomate", "frame": 0},
	"cheese": {"name": "Fromage", "frame": 1},
	"flour": {"name": "Farine", "frame": 2},
	"egg": {"name": "Œuf", "frame": 3},
	"saffron": {"name": "Safran", "frame": 0, "rare": true},
	"truffle": {"name": "Truffe noire", "frame": 1, "rare": true},
	"vanilla": {"name": "Vanille", "frame": 2, "rare": true},
	"chocolate": {"name": "Chocolat grand cru", "frame": 3, "rare": true},
}

## id -> { name, desc, needs: { ingredient_id: quantité }, upgrade }
## Chaque recette débloque une amélioration permanente (une seule fois).
const RECIPES := {
	"omelette": {
		"name": "Omelette au fromage",
		"desc": "Feu doux : cuisson 25 % plus lente",
		"needs": {"egg": 2, "cheese": 1},
		"upgrade": "slow_cook",
	},
	"pizza": {
		"name": "Pizza Margherita",
		"desc": "Deux dashs avant de toucher le sol",
		"needs": {"tomato": 3, "cheese": 2, "flour": 3},
		"upgrade": "double_dash",
	},
	"risotto": {
		"name": "Risotto truffé au safran",
		"desc": "Flair : passages secrets visibles",
		"needs": {"saffron": 1, "truffle": 1, "cheese": 2},
		"upgrade": "flair",
	},
	"fondant": {
		"name": "Fondant choco-vanille",
		"desc": "Seconde chance : un coup pardonné",
		"needs": {"vanilla": 1, "chocolate": 1, "egg": 2, "flour": 1},
		"upgrade": "second_chance",
	},
}

const RECIPE_ORDER: Array[String] = ["omelette", "pizza", "risotto", "fondant"]

const INGREDIENTS_TEXTURE := "res://assets/sprites/ingredients.svg"
const RARE_TEXTURE := "res://assets/sprites/rare.svg"


static func is_rare(id: String) -> bool:
	return INGREDIENTS[id].get("rare", false)


static func ingredient_icon(id: String) -> AtlasTexture:
	# load() plutôt que preload() : GameState (autoload) dépend de ce script,
	# et preload échoue si la texture n'est pas encore importée (premier lancement).
	var sheet := RARE_TEXTURE if is_rare(id) else INGREDIENTS_TEXTURE
	return Art.region(load(sheet), Rect2(INGREDIENTS[id]["frame"] * 16, 0, 16, 16))


static func spoon_icon() -> AtlasTexture:
	return Art.region(load("res://assets/sprites/spoon.svg"), Rect2(0, 0, 16, 16))
