class_name ControlsHelp
extends RefCounted
## Tableau des commandes, partagé par l'écran titre et le menu pause.

const ROWS := [
	["Courir", "← →  ou  Q D", "Stick / croix"],
	["Sauter (maintenir = plus haut)", "Espace  ou  C", "A"],
	["Dash (8 directions)", "X  ou  Maj  + direction", "X / B / RB"],
	["Viser le dash", "↑ ↓  ou  Z S", "Stick / croix"],
	["Rebond mural", "Sauter contre un mur", ""],
	["Descendre d'une baguette", "↓  ou  S", "Bas"],
	["Carte → cuisine", "Tab", "Y"],
	["Pause / aide", "Échap", "Start"],
]


static func build() -> PanelContainer:
	var panel := PanelContainer.new()
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 2)
	panel.add_child(grid)
	for header: String in ["Action", "Clavier", "Manette"]:
		var h := Label.new()
		h.text = header
		h.add_theme_color_override("font_color", Color(0.69, 0.16, 0.23))
		grid.add_child(h)
	for row: Array in ROWS:
		for cell: String in row:
			var l := Label.new()
			l.text = cell
			grid.add_child(l)
	return panel
