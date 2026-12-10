extends DemoWorld
## DEMO 6 — BEHAVIOR TREE (Guarda Elite)
##
## O painel mostra a árvore em tempo real:
##   ▶ RUNNING   ✔ SUCCESS   ✘ FAILURE   · não avaliado neste tick
## Experimenta: deixa-te ver (Combater), foge com um aliado a perseguir-te
## (o Elite FLANQUEIA), esconde-te (Caçar pela memória), fere-o (Sobreviver).

var elite: EliteGuard
var tree_label: Label
var _refresh: float = 0.0


func get_layout() -> PackedStringArray:
	return PackedStringArray([
		"############################",
		"#a...........#............b#",
		"#............#.............#",
		"#.....O......#......E......#",
		"#............#.............#",
		"#......#######.....#########",
		"#..........................#",
		"#..........................#",
		"#....######.......O........#",
		"#....#....#................#",
		"#....#....#......P.........#",
		"#....##..##................#",
		"#d.........................#",
		"#.................######..c#",
		"######......1.....#........#",
		"#.................#........#",
		"#.....O...........#..O.....#",
		"#e................#.......f#",
		"#..........................#",
		"#..........................#",
		"#..........................#",
		"############################",
	])


func get_patrol_routes() -> Dictionary:
	return {"E": "abcd", "1": "ef"}


func _build_panel() -> void:
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy is EliteGuard:
			elite = enemy
			break
	panel.add_title("Demo 6 — Behavior Tree")
	panel.add_text("Elite (roxo, coroa) decide com uma Behavior Tree; o guarda vermelho é um aliado com FSM. Esc menu.", 12)
	panel.add_button("Ferir o Elite (-70 HP) → Sobreviver", func() -> void: elite.take_damage(70.0, 0.3))
	panel.add_button("Ruído perto do Elite → Investigar", func() -> void:
		NoiseSystem.emit_noise(self, elite.global_position + Vector2(-120, 80), 220.0))
	panel.add_button("Esquecer o jogador", func() -> void: elite.perception.forget())
	panel.add_separator()
	tree_label = panel.add_text("", 12, Color(0.85, 0.95, 1.0))


func _process(delta: float) -> void:
	_refresh -= delta
	if elite == null or tree_label == null or _refresh > 0.0:
		return
	_refresh = 0.1
	tree_label.text = "Vida: %.0f / %.0f\nAção ativa: %s\n\n%s" % [
		elite.health, elite.max_health, elite.tree.blackboard.get("current_action", ""), elite.tree.describe()]
