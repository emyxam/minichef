extends Control
## Écran titre : Jouer (ou Continuer) / Tout recommencer / Commandes / Quitter.

const MAP_SCENE := "res://scenes/ui/world_map.tscn"

var _time := 0.0

@onready var chef: Sprite2D = $Chef
@onready var menu: VBoxContainer = $Menu
@onready var help: VBoxContainer = $Help
@onready var play_button: Button = $Menu/Play


func _ready() -> void:
	$Menu/Play.pressed.connect(_on_play)
	if GameState.has_save():
		play_button.text = "Continuer"
		var fresh := Button.new()
		fresh.text = "Tout recommencer"
		fresh.pressed.connect(_on_new_game)
		menu.add_child(fresh)
		menu.move_child(fresh, 1)
	$Menu/Controls.pressed.connect(_show_help.bind(true))
	$Menu/Quit.pressed.connect(get_tree().quit)
	help.add_child(ControlsHelp.build())
	help.move_child(help.get_child(help.get_child_count() - 1), 0)
	$Help/Back.pressed.connect(_show_help.bind(false))
	_show_help(false)


func _process(delta: float) -> void:
	_time += delta
	chef.frame = Player.IDLE_FRAMES[int(_time * 5.0) % Player.IDLE_FRAMES.size()]


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and help.visible:
		_show_help(false)


func _on_play() -> void:
	get_tree().change_scene_to_file(MAP_SCENE)


## Deux appuis pour effacer : on ne perd pas sa progression par erreur.
func _on_new_game() -> void:
	var fresh: Button = menu.get_child(1)
	if fresh.text != "Effacer toute la progression ?":
		fresh.text = "Effacer toute la progression ?"
		return
	GameState.reset()
	get_tree().change_scene_to_file(MAP_SCENE)


func _show_help(show: bool) -> void:
	help.visible = show
	menu.visible = not show
	if show:
		($Help/Back as Button).grab_focus()
	else:
		play_button.grab_focus()
