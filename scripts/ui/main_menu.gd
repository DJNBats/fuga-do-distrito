extends Control
## Menu principal: jogar, escolher dificuldade, ligar/desligar dificuldade
## adaptativa e abrir as CENAS DE DEMONSTRAÇÃO (um algoritmo por cena).

const DEMOS := [
	["1. Steering Behaviors (13 comportamentos)", "res://scenes/demos/demo_steering.tscn"],
	["2. Pathfinding (A* custom vs AStarGrid2D)", "res://scenes/demos/demo_pathfinding.tscn"],
	["3. FSM + Perceção (guarda)", "res://scenes/demos/demo_fsm.tscn"],
	["4. Flocking (pombos)", "res://scenes/demos/demo_flocking.tscn"],
	["5. Esquadrão (formação / leader following)", "res://scenes/demos/demo_squad.tscn"],
	["6. Behavior Tree (guarda elite)", "res://scenes/demos/demo_behavior_tree.tscn"],
	["7. Q-Learning (aprendizagem por reforço)", "res://scenes/demos/demo_qlearning.tscn"],
]

var _dda_label: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var background := ColorRect.new()
	background.color = Color(0.08, 0.09, 0.11)
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 60)
	center.add_child(columns)

	# Coluna esquerda: jogo
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(380, 0)
	left.add_theme_constant_override("separation", 10)
	columns.add_child(left)
	left.add_child(_label("FUGA DO DISTRITO", 40, Color(0.95, 0.35, 0.35)))
	left.add_child(_label("Stealth top-down · Projeto de IA para Jogos", 14, Color(0.7, 0.7, 0.75)))
	left.add_child(_spacer(16))
	left.add_child(_label("Recolhe os 3 documentos e chega à extração\nsem seres apanhado pelos guardas.", 15, Color.WHITE))
	left.add_child(_spacer(8))

	var play := Button.new()
	play.text = "▶  JOGAR"
	play.custom_minimum_size = Vector2(0, 48)
	play.pressed.connect(func(): GameManager.load_scene(GameManager.GAME_SCENE))
	left.add_child(play)

	var difficulty_row := HBoxContainer.new()
	difficulty_row.add_child(_label("Dificuldade base: ", 15, Color.WHITE))
	var difficulty := OptionButton.new()
	for preset in DifficultyManager.PRESET_NAMES.keys():
		difficulty.add_item(DifficultyManager.PRESET_NAMES[preset], preset)
	difficulty.select(difficulty.get_item_index(DifficultyManager.preset))
	difficulty.item_selected.connect(_on_difficulty_selected.bind(difficulty))
	difficulty_row.add_child(difficulty)
	left.add_child(difficulty_row)

	var adaptive := CheckBox.new()
	adaptive.text = "Dificuldade adaptativa (aprende com o jogador)"
	adaptive.button_pressed = DifficultyManager.adaptive_enabled
	adaptive.toggled.connect(_on_adaptive_toggled)
	left.add_child(adaptive)

	var reset := Button.new()
	reset.text = "Apagar aprendizagem da IA"
	reset.pressed.connect(_on_reset_pressed)
	left.add_child(reset)

	_dda_label = _label("", 12, Color(0.7, 0.8, 0.9))
	left.add_child(_dda_label)

	var quit := Button.new()
	quit.text = "Sair"
	quit.pressed.connect(func(): get_tree().quit())
	left.add_child(quit)

	# Coluna direita: demonstrações
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(420, 0)
	right.add_theme_constant_override("separation", 8)
	columns.add_child(right)
	right.add_child(_label("CENAS DE DEMONSTRAÇÃO", 22, Color(1.0, 0.85, 0.2)))
	right.add_child(_label("Cada cena isola um algoritmo. Esc volta ao menu.", 13, Color(0.7, 0.7, 0.75)))
	for demo in DEMOS:
		var button := Button.new()
		button.text = demo[0]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size = Vector2(0, 38)
		var path: String = demo[1]
		button.pressed.connect(func(): GameManager.load_scene(path))
		right.add_child(button)

	_refresh_dda()
	play.grab_focus()


func _on_difficulty_selected(index: int, option: OptionButton) -> void:
	DifficultyManager.set_preset(option.get_item_id(index))
	_refresh_dda()


func _on_adaptive_toggled(on: bool) -> void:
	DifficultyManager.adaptive_enabled = on
	DifficultyManager.set_preset(DifficultyManager.preset)   # guarda em disco
	_refresh_dda()


func _on_reset_pressed() -> void:
	DifficultyManager.reset_learning()
	_refresh_dda()


func _refresh_dda() -> void:
	var dm := DifficultyManager
	_dda_label.text = "%s\nPartidas: %d (vitórias: %d)\nVisão %.0f px / %.0f° · reação %.2f s · velocidade x%.2f" % [
		dm.describe(), dm.runs_played, dm.runs_won,
		dm.vision_range(), dm.vision_angle_deg(), dm.reaction_time(), dm.speed_multiplier()]


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label


func _spacer(height: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, height)
	return c
