extends CanvasLayer
## HUD do jogo: documentos, vida, cooldowns, dificuldade, estado do esquadrão,
## mensagens e ecrã de fim de jogo. Construído em código (sem dependências de
## temas ou fontes externas).

var _items_label: Label
var _health_bar: ProgressBar
var _tools_label: Label
var _ai_label: Label
var _message_label: Label
var _end_panel: PanelContainer
var _end_label: Label
var _message_time: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	EventBus.item_collected.connect(_on_item_collected)
	EventBus.player_health_changed.connect(_on_health_changed)
	EventBus.game_finished.connect(_on_game_finished)
	EventBus.player_spotted.connect(func(_by, _pos): show_message("Foste detetado!", 1.2))
	EventBus.reinforcements_requested.connect(func(_pos, _r): show_message("Um guarda pediu reforços pelo rádio!", 2.0))
	# Liga-se às zonas de extração que já existam na cena.
	await get_tree().process_frame
	for zone in _find_extraction_zones():
		if not zone.player_entered_without_items.is_connected(_on_missing_items):
			zone.player_entered_without_items.connect(_on_missing_items)
	_on_item_collected(GameManager.items_collected, GameManager.items_required)


func _find_extraction_zones() -> Array:
	var found: Array = []
	var stack: Array = [get_tree().current_scene]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is ExtractionZone:
			found.append(node)
		stack.append_array(node.get_children())
	return found


func _process(delta: float) -> void:
	_message_time -= delta
	_message_label.visible = _message_time > 0.0
	var player := GameManager.get_player() as Player
	if player != null:
		var taser := "PRONTO" if player.taser_cooldown_ratio() <= 0.0 else "%.0f%%" % (100.0 * (1.0 - player.taser_cooldown_ratio()))
		var stone := "PRONTA" if player.throw_cooldown_ratio() <= 0.0 else "%.0f%%" % (100.0 * (1.0 - player.throw_cooldown_ratio()))
		var stance := "agachado" if player.is_sneaking else ("a correr (ruidoso!)" if player.is_running else "a andar")
		_tools_label.text = "Taser [Espaço]: %s   Pedra [Q]: %s   Postura: %s" % [taser, stone, stance]
	var squad_text := ""
	if GameManager.has_world() and "squads" in GameManager.world:
		for squad in GameManager.world.squads:
			squad_text += "   Esquadrão: %s" % squad.get_state_name()
	_ai_label.text = "Dificuldade: %s%s" % [DifficultyManager.describe(), squad_text]


func show_message(text: String, seconds: float = 2.0) -> void:
	_message_label.text = text
	_message_time = seconds


func _on_item_collected(collected: int, required: int) -> void:
	_items_label.text = "Documentos: %d / %d" % [collected, required]
	if collected >= required and collected > 0:
		show_message("Todos os documentos! Vai para a EXTRAÇÃO.", 3.0)


func _on_health_changed(current: float, maximum: float) -> void:
	_health_bar.max_value = maximum
	_health_bar.value = current


func _on_missing_items(missing: int) -> void:
	show_message("Faltam %d documento(s)." % missing, 2.0)


func _on_game_finished(victory: bool) -> void:
	_end_panel.visible = true
	var stats := "Tempo: %.0f s   Deteções: %d   Dano sofrido: %.0f" % [
		GameManager.run_time, DifficultyManager.detections, DifficultyManager.damage_taken]
	if victory:
		_end_label.text = "MISSÃO CUMPRIDA!\n%s\n\n[R] jogar outra vez (a IA vai adaptar-se)   [Esc] menu" % stats
	else:
		_end_label.text = "APANHADO!\n%s\n\n[R] tentar outra vez   [Esc] menu" % stats


# --------------------------------------------------------------------------
# Construção da interface
# --------------------------------------------------------------------------

func _build_ui() -> void:
	var top := VBoxContainer.new()
	top.position = Vector2(12, 10)
	add_child(top)

	_items_label = _make_label(18, Color(1.0, 0.85, 0.2))
	top.add_child(_items_label)

	var health_row := HBoxContainer.new()
	var health_title := _make_label(14, Color.WHITE)
	health_title.text = "Vida "
	health_row.add_child(health_title)
	_health_bar = ProgressBar.new()
	_health_bar.custom_minimum_size = Vector2(200, 16)
	_health_bar.show_percentage = false
	_health_bar.value = 100
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.25, 0.85, 0.4)
	var background := StyleBoxFlat.new()
	background.bg_color = Color(0.35, 0.08, 0.08)
	_health_bar.add_theme_stylebox_override("fill", fill)
	_health_bar.add_theme_stylebox_override("background", background)
	health_row.add_child(_health_bar)
	top.add_child(health_row)

	_tools_label = _make_label(13, Color(0.8, 0.9, 1.0))
	top.add_child(_tools_label)
	_ai_label = _make_label(12, Color(0.75, 0.75, 0.8))
	top.add_child(_ai_label)

	var help := _make_label(12, Color(0.7, 0.7, 0.75))
	help.text = "WASD mover · Shift correr · Ctrl agachar · Espaço taser · Q/botão dir. pedra · Tab câmara · R recomeçar · Esc menu\nDebug: F1 perceção · F2 caminhos · F3 steering · F4 estados · F5 grelha"
	help.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	help.position = Vector2(12, -48)
	help.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var help_root := Control.new()
	help_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	help_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(help_root)
	help_root.add_child(help)

	_message_label = _make_label(22, Color(1, 0.4, 0.4))
	_message_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message_label.position = Vector2(-300, 112)
	_message_label.size = Vector2(600, 30)
	help_root.add_child(_message_label)

	_end_panel = PanelContainer.new()
	_end_panel.set_anchors_preset(Control.PRESET_CENTER)
	_end_panel.position = Vector2(-280, -90)
	_end_panel.custom_minimum_size = Vector2(560, 180)
	_end_panel.visible = false
	_end_label = _make_label(20, Color.WHITE)
	_end_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_end_panel.add_child(_end_label)
	help_root.add_child(_end_panel)


func _make_label(font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 4)
	return label
