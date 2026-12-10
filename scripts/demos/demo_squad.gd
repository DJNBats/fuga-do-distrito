extends DemoWorld
## DEMO 5 — ESQUADRÃO: Leader Following, Offset Pursuit, Flocking, perceção partilhada
##
## Clique esquerdo num ponto do mapa = pedido de reforços para esse ponto.
## O líder (losango amarelo) usa A*; os seguidores mantêm a formação em V
## (Offset Pursuit). Ao chegar fazem uma busca em grupo (Flocking) e, se algum
## membro vir o jogador, TODOS passam a ENGAGE (perceção partilhada).

var squad: Squad
var info: Label


func get_layout() -> PackedStringArray:
	return PackedStringArray([
		"############################",
		"#..........................#",
		"#..........................#",
		"#.....#######......O.......#",
		"#.....#.....#..............#",
		"#.....#.....#.......####...#",
		"#.....##.####.......#......#",
		"#...................#......#",
		"#.......O...........#......#",
		"#..........................#",
		"#..............P...........#",
		"#####.......#######........#",
		"#...........#..............#",
		"#...........#.......O......#",
		"#...........#..............#",
		"#..S........#..............#",
		"#...........####.....#######",
		"#..........................#",
		"#.........O................#",
		"#..........................#",
		"#..........................#",
		"############################",
	])


func _build_panel() -> void:
	squad = squads[0]
	panel.add_title("Demo 5 — Esquadrão")
	panel.add_text("Clique esquerdo no mapa: pedir reforços para esse ponto. O jogador (WASD) pode ser visto pelo esquadrão. Esc menu.", 12)
	info = panel.add_text("", 12, Color(0.6, 1.0, 0.7))
	panel.add_separator()
	panel.add_button("Reforços para a posição do jogador", func() -> void:
		squad.deploy_to(player.global_position))
	panel.add_button("Ferir o líder (-80 HP)", func() -> void: squad.leader.take_damage(80.0, 0.3))
	panel.add_check("Jogador visível (desliga para testar a formação)", true, func(on: bool) -> void:
		player.visibility_override = -1.0 if on else 0.0)
	panel.add_slider("Duração da busca (s)", 3, 30, 1, squad.search_duration, func(v: float) -> void:
		squad.search_duration = v)
	panel.add_slider("Raio da busca", 50, 400, 10, squad.search_radius, func(v: float) -> void:
		squad.search_radius = v)




func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var target := get_global_mouse_position()
		if pathfinder.is_world_point_walkable(target):
			squad.deploy_to(target)


func _process(_delta: float) -> void:
	if squad == null or info == null:
		return
	var lines: PackedStringArray = ["ESTADO DO GRUPO: %s" % squad.get_state_name(), ""]
	for member in squad.members:
		var role := "Líder" if member.is_leader else "Seguidor"
		var member_state: String = "FLEE" if member.get_meta("fleeing", false) else squad.get_state_name()
		lines.append("%s: %s · vida %.0f" % [role, member_state, member.health])
	if squad.shared_last_known != Vector2.INF:
		lines.append("\nÚltima posição partilhada: (%.0f, %.0f)" % [squad.shared_last_known.x, squad.shared_last_known.y])
	info.text = "\n".join(lines)
