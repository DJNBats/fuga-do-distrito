extends Node
## Teste automático (smoke + comportamento) — corre sem janela:
##
##   godot --headless --path . res://tests/smoke_test.tscn --fixed-fps 60
##
## Carrega o nível e todas as demos, simula situações (ruído, deteção, dano,
## pedido de reforços, recolha de itens, vitória) e verifica se a IA reage
## como esperado. Termina com código 0 se tudo passar, 1 caso contrário.
## Útil como teste de regressão antes de cada merge (equipa A).

var passed: int = 0
var failed: int = 0
var _noise_count: int = 0
var _victory: bool = false


func _ready() -> void:
	EventBus.noise_emitted.connect(func(_p, _r, _s): _noise_count += 1)
	EventBus.game_finished.connect(func(v): _victory = v)
	# Guarda a aprendizagem da DDA: o teste "ganha" uma partida e não deve
	# alterar o progresso real do jogador.
	var dda := DifficultyManager
	var saved := [dda.learned_offset, dda.runs_played, dda.runs_won]
	await _run_all()
	dda.learned_offset = saved[0]
	dda.runs_played = saved[1]
	dda.runs_won = saved[2]
	dda.set_preset(dda.preset)   # grava em disco
	print("\n==== RESULTADO: %d passaram, %d falharam ====" % [passed, failed])
	get_tree().quit(0 if failed == 0 else 1)


func check(condition: bool, description: String) -> void:
	if condition:
		passed += 1
		print("  [PASS] ", description)
	else:
		failed += 1
		print("  [FAIL] ", description)


func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func load_scene(path: String) -> Node:
	var scene: Node = load(path).instantiate()
	add_child(scene)
	await frames(5)
	return scene


func unload(scene: Node) -> void:
	get_tree().paused = false
	scene.queue_free()
	await frames(3)


func _run_all() -> void:
	await _test_menu()
	await _test_level()
	await _test_demo_steering()
	await _test_demo_pathfinding()
	await _test_demo_world("res://scenes/demos/demo_fsm.tscn")
	await _test_demo_flocking()
	await _test_demo_squad()
	await _test_demo_world("res://scenes/demos/demo_behavior_tree.tscn")
	await _test_demo_qlearning()


# --------------------------------------------------------------------------

func _test_menu() -> void:
	print("\n# Menu")
	var menu: Node = await load_scene("res://scenes/main/main_menu.tscn")
	check(menu.get_child_count() > 0, "menu construído")
	await unload(menu)


func _guard(level: Node, guard_name: String) -> Guard:
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy.name == guard_name and enemy is Guard:
			return enemy
	return null


func _test_level() -> void:
	print("\n# Nível principal")
	var level: Node = await load_scene("res://scenes/levels/level_district.tscn")
	var player: Player = GameManager.get_player()
	player.invulnerable = true
	check(GameManager.has_world(), "mundo registado no GameManager")
	check(GameManager.items_required == 3, "3 documentos no mapa")
	check(get_tree().get_nodes_in_group("enemies").size() == 10, "10 inimigos (5 guardas + elite + esquadrão de 4)")
	check(get_tree().get_nodes_in_group("birds").size() == 7, "7 pombos")
	var pf := GameManager.get_pathfinder()
	check(pf != null and not pf.find_path(player.global_position, Vector2(36 * 32, 2 * 32)).is_empty(),
		"A*: existe caminho do jogador à extração")

	# Patrulha: o guarda 1 deve mover-se.
	var g1 := _guard(level, "Guard1")
	var start_pos := g1.global_position
	await frames(150)
	check(g1.global_position.distance_to(start_pos) > 20.0, "guarda 1 patrulha (moveu-se %.0f px)" % g1.global_position.distance_to(start_pos))
	check(g1.state_machine.current_state_name == "Patrol", "guarda 1 em PATROL")

	# Ruído -> INVESTIGATE
	NoiseSystem.emit_noise(level, g1.global_position + Vector2(40, 0), 200.0)
	await frames(3)
	check(g1.state_machine.current_state_name == "Investigate", "ruído -> INVESTIGATE (estado: %s)" % g1.state_machine.current_state_name)

	# Deteção -> CALL_REINFORCEMENTS/CHASE/ATTACK; esquadrão sai do quartel
	var g4 := _guard(level, "Guard4")
	var squad: Squad = level.squads[0]
	player.global_position = g4.global_position + g4.heading * 50.0
	var detected_states: Array[String] = []
	for i in 180:
		await frames(1)
		player.global_position = g4.global_position + g4.heading * 50.0
		var s := g4.state_machine.current_state_name
		if s not in detected_states:
			detected_states.append(s)
	check("CallReinforcements" in detected_states, "deteção -> CALL_REINFORCEMENTS (%s)" % " → ".join(detected_states))
	check("Chase" in detected_states or "Attack" in detected_states, "depois CHASE/ATTACK")
	check(squad.state != Squad.SquadState.IDLE, "esquadrão ativado (estado: %s)" % squad.get_state_name())

	# Esconder o jogador longe -> SEARCH -> RETURN_TO_POST
	player.global_position = Vector2(18 * 32 + 16, 20 * 32 + 16)  # beco de partida
	var lost_states: Array[String] = []
	for i in 900:
		await frames(1)
		var s := g4.state_machine.current_state_name
		if s not in lost_states:
			lost_states.append(s)
	check("Search" in lost_states, "perdeu o jogador -> SEARCH (%s)" % " → ".join(lost_states))

	# Vida baixa -> FLEE
	var g3 := _guard(level, "Guard3")
	g3.take_damage(80.0, 0.1)
	await frames(10)
	check(g3.state_machine.current_state_name == "Flee", "vida baixa -> FLEE (estado: %s)" % g3.state_machine.current_state_name)

	# Elite (BT) tem uma ação ativa
	var elite: EliteGuard = null
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is EliteGuard:
			elite = e
	check(elite != null and elite.tree.blackboard.get("current_action", "") != "", "elite BT ativa: '%s'" % elite.tree.blackboard.get("current_action", ""))

	# Pombos: jogador muito perto -> fogem e fazem ruído
	var birds := get_tree().get_nodes_in_group("birds")
	_noise_count = 0
	player.global_position = birds[0].global_position
	await frames(20)
	var scared := 0
	for b in birds:
		if b.scared_time_left > 0.0:
			scared += 1
	check(scared >= 3, "pombos assustados: %d (susto propaga-se)" % scared)
	check(_noise_count > 0, "pombos emitem ruído")

	# Itens + vitória
	for item in get_tree().get_nodes_in_group("collectibles"):
		player.global_position = item.global_position
		await frames(4)
	check(GameManager.items_collected == 3, "3 documentos recolhidos (%d)" % GameManager.items_collected)
	player.global_position = Vector2(36 * 32 + 16, 1 * 32 + 16)
	await frames(4)
	check(GameManager.is_game_over and _victory, "entrar na extração -> vitória")
	await unload(level)


func _test_demo_steering() -> void:
	print("\n# Demo 1 — Steering")
	var demo: Node = await load_scene("res://scenes/demos/demo_steering.tscn")
	for preset in demo.PRESETS.size():
		demo._apply_preset(preset)
		var max_speed_seen := 0.0
		for i in 150:
			await frames(1)
			max_speed_seen = maxf(max_speed_seen, demo.agent.velocity.length())
		# Seek/Flee/Arrive dependem do rato (parado em headless): basta não haver erro.
		var needs_motion: bool = preset >= 3
		check(not needs_motion or max_speed_seen > 10.0, "cenário '%s' (vel. máx. %.0f)" % [demo.PRESETS[preset], max_speed_seen])
	await unload(demo)


func _test_demo_pathfinding() -> void:
	print("\n# Demo 2 — Pathfinding")
	var demo: Node = await load_scene("res://scenes/demos/demo_pathfinding.tscn")
	demo.walls.clear()
	demo._random_walls_border_only()
	demo._rebuild()
	check(not demo.smoothed_path.is_empty(), "caminho encontrado em mapa vazio")
	var visited_by_heuristic := {}
	for h in AStarCustom.Heuristic.values():
		demo.astar_custom.heuristic = h
		demo._recompute()
		visited_by_heuristic[h] = demo.custom_result["visited"].size()
	check(visited_by_heuristic[AStarCustom.Heuristic.DIJKSTRA] > visited_by_heuristic[AStarCustom.Heuristic.OCTILE],
		"Dijkstra explora mais nós que Octile (%d vs %d)" % [visited_by_heuristic[AStarCustom.Heuristic.DIJKSTRA], visited_by_heuristic[AStarCustom.Heuristic.OCTILE]])
	var start: Vector2 = demo.agent.global_position
	await frames(120)
	check(demo.agent.global_position.distance_to(start) > 50.0, "agente segue o caminho")
	await unload(demo)


func _test_demo_world(path: String) -> void:
	print("\n# ", path.get_file())
	var demo: Node = await load_scene(path)
	await frames(240)
	var moved := false
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.velocity.length() > 1.0 or e.global_position.distance_to(e.post_position) > 10.0:
			moved = true
	check(moved, "NPCs ativos")
	await unload(demo)


func _test_demo_flocking() -> void:
	print("\n# Demo 4 — Flocking")
	var demo: Node = await load_scene("res://scenes/demos/demo_flocking.tscn")
	await frames(240)
	var with_neighbors := 0
	for b in demo.birds:
		if b.steering.neighbors.size() > 0:
			with_neighbors += 1
	check(with_neighbors > demo.birds.size() / 2, "bando coeso (%d/%d com vizinhos)" % [with_neighbors, demo.birds.size()])
	await unload(demo)


func _test_demo_squad() -> void:
	print("\n# Demo 5 — Esquadrão")
	var demo: Node = await load_scene("res://scenes/demos/demo_squad.tscn")
	demo.player.visibility_override = 0.0
	var squad: Squad = demo.squad
	squad.deploy_to(Vector2(22 * 32, 3 * 32))
	var start_pos := squad.leader.global_position
	var states: Array[String] = []
	var max_spread := 0.0
	var deploy_frames := 0
	for i in 3600:
		await frames(1)
		var s := squad.get_state_name()
		if s not in states:
			states.append(s)
		if s == "DEPLOY":
			deploy_frames += 1
			for m in squad.members:
				max_spread = maxf(max_spread, m.global_position.distance_to(squad.leader.global_position))
		if s == "IDLE" and states.size() > 1:
			break
	check(" → ".join(states) == "DEPLOY → SEARCH → RETURN → IDLE", "ciclo do grupo: %s" % " → ".join(states))
	check(deploy_frames > 60, "DEPLOY durou %.1f s (viagem real com A*)" % (deploy_frames / 60.0))
	check(max_spread > 20.0 and max_spread < 200.0, "formação mantida durante DEPLOY (afastamento máx. %.0f px)" % max_spread)
	check(squad.leader.global_position.distance_to(start_pos) < 40.0, "esquadrão regressou à base")
	await unload(demo)


func _test_demo_qlearning() -> void:
	print("\n# Demo 7 — Q-Learning")
	var demo: Node = await load_scene("res://scenes/demos/demo_qlearning.tscn")
	demo.paused = true
	demo.train_episodes(1500)
	var wins: int = demo.recent_success.count(true)
	check(wins >= 40, "após 1500 episódios: %d/50 sucessos recentes" % wins)
	await unload(demo)
