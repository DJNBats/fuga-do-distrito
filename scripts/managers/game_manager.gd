extends Node
## GameManager (autoload) — estado global da partida e navegação entre cenas.
##
## Responsabilidades:
##  - registar o mapa ativo (World) e o jogador, para que os NPCs os encontrem;
##  - contar itens recolhidos e decidir vitória/derrota;
##  - criar o mapa de teclas (Input Map) em código, para não depender do editor.

const MAIN_MENU_SCENE := "res://scenes/main/main_menu.tscn"
const GAME_SCENE := "res://scenes/levels/level_district.tscn"

## Mapa ativo (script world.gd). Dá acesso ao pathfinder, ao jogador e aos NPCs.
var world: Node = null
## Jogador ativo.
var player: Node2D = null

var items_collected: int = 0
var items_required: int = 3
var is_game_over: bool = false
var run_time: float = 0.0


func _ready() -> void:
	# Continua a funcionar com o jogo em pausa (ecrã de fim de jogo).
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_input_map()


func _process(delta: float) -> void:
	if has_world() and not is_game_over and not get_tree().paused:
		run_time += delta


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart") and has_world():
		restart()
	elif event.is_action_pressed("back_to_menu"):
		go_to_menu()


# --------------------------------------------------------------------------
# Registo de mapa / jogador
# --------------------------------------------------------------------------

func register_world(new_world: Node, required_items: int) -> void:
	world = new_world
	items_required = required_items
	items_collected = 0
	is_game_over = false
	run_time = 0.0
	DifficultyManager.start_run()


func register_player(new_player: Node2D) -> void:
	player = new_player


func has_world() -> bool:
	return world != null and is_instance_valid(world)


func get_player() -> Node2D:
	if player != null and is_instance_valid(player):
		return player
	return null


## Atalho para o pathfinder do mapa ativo (ou null numa cena sem mapa).
func get_pathfinder() -> GridPathfinder:
	if has_world() and "pathfinder" in world:
		return world.pathfinder
	return null


# --------------------------------------------------------------------------
# Regras do jogo
# --------------------------------------------------------------------------

func collect_item() -> void:
	items_collected += 1
	EventBus.item_collected.emit(items_collected, items_required)


func can_extract() -> bool:
	return items_collected >= items_required


func finish_game(victory: bool) -> void:
	if is_game_over:
		return
	is_game_over = true
	DifficultyManager.end_run(victory, run_time)
	EventBus.game_finished.emit(victory)
	get_tree().paused = true


func restart() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


func go_to_menu() -> void:
	get_tree().paused = false
	world = null
	player = null
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)


func load_scene(path: String) -> void:
	get_tree().paused = false
	world = null
	player = null
	get_tree().change_scene_to_file(path)


# --------------------------------------------------------------------------
# Input Map criado em código (WASD usa teclas físicas: funciona em AZERTY/QWERTZ)
# --------------------------------------------------------------------------

func _setup_input_map() -> void:
	_add_action("move_up", [KEY_W, KEY_UP])
	_add_action("move_down", [KEY_S, KEY_DOWN])
	_add_action("move_left", [KEY_A, KEY_LEFT])
	_add_action("move_right", [KEY_D, KEY_RIGHT])
	_add_action("run", [KEY_SHIFT])
	_add_action("sneak", [KEY_CTRL, KEY_C])
	_add_action("taser", [KEY_SPACE])
	_add_action("throw", [KEY_Q], [MOUSE_BUTTON_RIGHT])
	_add_action("restart", [KEY_R])
	_add_action("back_to_menu", [KEY_ESCAPE])


func _add_action(action: String, keys: Array, mouse_buttons: Array = []) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	for key in keys:
		var key_event := InputEventKey.new()
		key_event.physical_keycode = key
		InputMap.action_add_event(action, key_event)
	for button in mouse_buttons:
		var mouse_event := InputEventMouseButton.new()
		mouse_event.button_index = button
		InputMap.action_add_event(action, mouse_event)
