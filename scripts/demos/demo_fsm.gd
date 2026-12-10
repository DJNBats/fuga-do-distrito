extends DemoWorld
## DEMO 3 — MÁQUINA DE ESTADOS FINITA + PERCEÇÃO
##
## Um guarda (FSM) e o jogador (invulnerável). Experimenta:
##  - passar no cone de visão (barra amarela = suspeita; vermelho = detetado);
##  - correr perto dele (ruído) ou atirar pedras (botão direito / Q);
##  - esconder-te atrás de paredes (memória -> SEARCH);
##  - feri-lo com o taser ou com o botão (vida baixa -> FLEE).

var guard: Guard
var info: Label


func get_layout() -> PackedStringArray:
	return PackedStringArray([
		"############################",
		"#a.........#..............b#",
		"#..........#...............#",
		"#....O.....#.......1.......#",
		"#..........#...............#",
		"#..........######.....######",
		"#...............#..........#",
		"#d..............#.........c#",
		"#####..##########....#######",
		"#..........................#",
		"#.....O...........O........#",
		"#..........................#",
		"#..........P...............#",
		"#...######.......######....#",
		"#...#....#.......#....#....#",
		"#...#....#.......#....#....#",
		"#...#....#.......#....#....#",
		"#...##.###.......###.##....#",
		"#..........................#",
		"#..........................#",
		"#..........................#",
		"############################",
	])


func get_patrol_routes() -> Dictionary:
	return {"1": "abcd"}


func _build_panel() -> void:
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy is Guard:
			guard = enemy
			break
	guard.state_machine.log_transitions = true
	panel.add_title("Demo 3 — FSM + Perceção")
	panel.add_text("Move-te com WASD (Shift corre, Ctrl agacha). Botão direito/Q atira pedra. Espaço = taser. As transições aparecem na consola. Esc menu.", 12)
	info = panel.add_text("", 12, Color(0.6, 1.0, 0.7))
	panel.add_separator()
	panel.add_button("Ferir guarda (-30 HP)", func() -> void: guard.take_damage(30.0, 0.3))
	panel.add_button("Pedra junto ao guarda (ruído)", func() -> void:
		NoiseSystem.emit_noise(self, guard.global_position + Vector2(90, 60), 200.0))
	panel.add_button("Alarme de outro guarda", func() -> void:
		EventBus.alarm_raised.emit(player.global_position, null))
	panel.add_button("Teleportar jogador para o centro", func() -> void:
		player.global_position = Vector2(14 * CELL, 11 * CELL))
	panel.add_separator()
	panel.add_check("Parâmetros da dificuldade adaptativa", true, func(on: bool) -> void:
		guard.perception.use_difficulty = on)
	panel.add_slider("Alcance de visão", 80, 500, 10, 260, func(v: float) -> void:
		guard.perception.vision_range = v)
	panel.add_slider("Ângulo de visão (°)", 20, 180, 5, 90, func(v: float) -> void:
		guard.perception.vision_angle_deg = v)
	panel.add_slider("Tempo de reação (s)", 0.05, 2.0, 0.05, 0.5, func(v: float) -> void:
		guard.perception.reaction_time = v)
	panel.add_text("(os sliders só têm efeito com a opção acima desligada)", 11, Color(0.6, 0.6, 0.65))


func _process(_delta: float) -> void:
	if guard == null or info == null:
		return
	var p := guard.perception
	var memory := "nenhuma"
	if p.has_memory:
		memory = "(%.0f, %.0f) há %.1f s" % [p.last_known_position.x, p.last_known_position.y, p.time_since_seen]
	info.text = "ESTADO: %s  (%.1f s)\nHistórico: %s\n\nPERCEÇÃO\n  vê o jogador: %s\n  suspeita: %.0f%%\n  detetado: %s\n  memória: %s\n  ruído pendente: %s\n  visão %.0f px / %.0f° · reação %.2f s\n\nVida: %.0f / %.0f" % [
		guard.state_machine.current_state_name, guard.state_machine.time_in_state,
		" → ".join(guard.state_machine.history),
		"SIM" if p.can_see_target else "não", p.suspicion * 100.0,
		"SIM" if p.is_target_detected else "não", memory,
		"sim" if p.heard_noise else "não",
		p.vision_range, p.vision_angle_deg, p.reaction_time,
		guard.health, guard.max_health]
