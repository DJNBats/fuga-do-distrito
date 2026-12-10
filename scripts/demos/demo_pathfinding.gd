extends Node2D
## DEMO 2 — PATHFINDING (A* + Path Following)
##
##  - Quadrados coloridos: nós EXPLORADOS pelo A* didático (AStarCustom),
##    do mais antigo (escuro) ao mais recente (claro). Muda a heurística para
##    ver a diferença (Dijkstra explora tudo; Octile vai quase direto).
##  - Linha amarela: caminho do A* custom (centros das células).
##  - Linha azul fina: caminho do AStarGrid2D (nativo); azul grossa: suavizado.
##  - O agente vermelho segue o caminho suavizado com Path Following (steering).
##
## Controlos: clique esq. = destino · clique dir. = mover agente ·
##            Shift + arrastar (ou botão do meio) = desenhar/apagar paredes

const CELL := 32
const GRID := Vector2i(28, 22)

var walls: Dictionary = {}
var goal_cell: Vector2i = Vector2i(24, 18)
var astar_custom: AStarCustom = AStarCustom.new()
var pathfinder: GridPathfinder = GridPathfinder.new()
var custom_result: Dictionary = {}
var raw_path: PackedVector2Array = PackedVector2Array()
var smoothed_path: PackedVector2Array = PackedVector2Array()
var agent: SteeringAgent
var follow_mouse: bool = false
var use_smoothing: bool = true
var wall_density: float = 0.22
var stats: Label

var _bodies_root: Node2D
var _painting: bool = false
var _paint_value: bool = true
var _follow_timer: float = 0.0


func _ready() -> void:
	DebugSettings.show_paths = true
	DebugSettings.show_steering = false
	_bodies_root = Node2D.new()
	add_child(_bodies_root)
	_random_walls()
	agent = SteeringAgent.new()
	agent.body_color = Color(0.9, 0.3, 0.3)
	agent.max_speed = 140.0
	agent.radius = 10.0
	agent.collision_layer = 4
	agent.collision_mask = 1
	agent.position = cell_center(Vector2i(2, 2))
	add_child(agent)
	agent.steering.set_on(SteeringBehaviors.Behavior.WALL_AVOIDANCE)
	agent.steering.weights[SteeringBehaviors.Behavior.WALL_AVOIDANCE] = 1.5
	agent.steering.feeler_length = 30.0
	_build_panel()
	_rebuild()


func cell_center(c: Vector2i) -> Vector2:
	return Vector2(c) * CELL + Vector2(CELL, CELL) * 0.5


func is_walkable(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < GRID.x and c.y < GRID.y and not walls.has(c)


func _random_walls() -> void:
	walls.clear()
	for x in GRID.x:
		for y in GRID.y:
			var border := x == 0 or y == 0 or x == GRID.x - 1 or y == GRID.y - 1
			if border or randf() < wall_density:
				walls[Vector2i(x, y)] = true
	# Garante espaço livre à volta do agente e do destino.
	for c in [Vector2i(2, 2), goal_cell]:
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				var cell: Vector2i = c + Vector2i(dx, dy)
				if cell.x > 0 and cell.y > 0 and cell.x < GRID.x - 1 and cell.y < GRID.y - 1:
					walls.erase(cell)


## Paredes mudaram: refaz corpos físicos e a grelha do AStarGrid2D.
func _rebuild() -> void:
	for child in _bodies_root.get_children():
		child.queue_free()
	for cell in walls.keys():
		var body := StaticBody2D.new()
		body.collision_layer = 1
		body.position = cell_center(cell)
		var shape := RectangleShape2D.new()
		shape.size = Vector2(CELL, CELL)
		var collision := CollisionShape2D.new()
		collision.shape = shape
		body.add_child(collision)
		_bodies_root.add_child(body)
	var solid: Array[Vector2i] = []
	solid.assign(walls.keys())
	pathfinder = GridPathfinder.new()
	pathfinder.clearance = 9.0
	pathfinder.setup(GRID, CELL, solid, astar_custom.allow_diagonal)
	_recompute()


## Recalcula os caminhos a partir da posição ATUAL do agente.
func _recompute() -> void:
	var from_cell := pathfinder.world_to_cell(agent.global_position)
	if not is_walkable(from_cell):
		from_cell = pathfinder.nearest_walkable(from_cell)
	var t0 := Time.get_ticks_usec()
	custom_result = astar_custom.find_path(from_cell, goal_cell, is_walkable)
	var t1 := Time.get_ticks_usec()
	raw_path = pathfinder.find_path(agent.global_position, cell_center(goal_cell), false)
	var t2 := Time.get_ticks_usec()
	smoothed_path = pathfinder.smooth_path(raw_path) if use_smoothing else raw_path
	if smoothed_path.is_empty():
		agent.steering.set_on(SteeringBehaviors.Behavior.FOLLOW_PATH, false)
	else:
		agent.steering.follow_path_on(smoothed_path, false)
	var path_cells: Array = custom_result.get("path", [])
	stats.text = "A* custom — %s (peso %.1f)\n  nós explorados: %d\n  custo: %s\n  tempo: %d µs\nAStarGrid2D (nativo, C++)\n  pontos: %d · tempo: %d µs\nSuavizado (string pulling): %d pontos" % [
		AStarCustom.HEURISTIC_NAMES[astar_custom.heuristic], astar_custom.heuristic_weight,
		custom_result.get("visited", []).size(),
		"sem caminho" if path_cells.is_empty() else "%.2f" % custom_result.get("cost", 0.0),
		t1 - t0, raw_path.size(), t2 - t1, smoothed_path.size()]
	queue_redraw()


func _process(delta: float) -> void:
	if follow_mouse:
		_follow_timer -= delta
		if _follow_timer <= 0.0:
			_follow_timer = 0.3
			var c := pathfinder.world_to_cell(get_global_mouse_position())
			if c != goal_cell and is_walkable(c):
				goal_cell = c
				_recompute()   # recálculo de rota quando o alvo muda
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var cell := pathfinder.world_to_cell(get_global_mouse_position())
		var paint_button: bool = event.button_index == MOUSE_BUTTON_MIDDLE \
			or (event.button_index == MOUSE_BUTTON_LEFT and event.shift_pressed)
		if paint_button:
			if event.pressed:
				_painting = true
				_paint_value = not walls.has(cell)
				_paint(cell)
			else:
				_painting = false
				_rebuild()
		elif event.pressed and event.button_index == MOUSE_BUTTON_LEFT and is_walkable(cell):
			goal_cell = cell
			_recompute()
		elif event.pressed and event.button_index == MOUSE_BUTTON_RIGHT and is_walkable(cell):
			agent.global_position = cell_center(cell)
			agent.velocity = Vector2.ZERO
			_recompute()
	elif event is InputEventMouseMotion and _painting:
		_paint(pathfinder.world_to_cell(get_global_mouse_position()))


func _paint(cell: Vector2i) -> void:
	if cell.x <= 0 or cell.y <= 0 or cell.x >= GRID.x - 1 or cell.y >= GRID.y - 1 or cell == goal_cell:
		return
	if _paint_value:
		walls[cell] = true
	else:
		walls.erase(cell)
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, Vector2(GRID) * CELL), Color(0.14, 0.15, 0.18))
	var visited: Array = custom_result.get("visited", [])
	var n := maxi(visited.size(), 1)
	for i in visited.size():
		var t := float(i) / n
		draw_rect(Rect2(Vector2(visited[i]) * CELL + Vector2(1, 1), Vector2(CELL - 2, CELL - 2)),
			Color(0.25 + 0.5 * t, 0.2, 0.55 - 0.3 * t, 0.45))
	for cell in walls.keys():
		draw_rect(Rect2(Vector2(cell) * CELL, Vector2(CELL, CELL)), Color(0.33, 0.35, 0.41))
	for x in GRID.x + 1:
		draw_line(Vector2(x * CELL, 0), Vector2(x * CELL, GRID.y * CELL), Color(1, 1, 1, 0.05))
	for y in GRID.y + 1:
		draw_line(Vector2(0, y * CELL), Vector2(GRID.x * CELL, y * CELL), Color(1, 1, 1, 0.05))
	var custom_points := PackedVector2Array()
	for c in custom_result.get("path", []):
		custom_points.append(cell_center(c))
	if custom_points.size() >= 2:
		draw_polyline(custom_points, Color(1.0, 0.85, 0.2, 0.8), 2.0)
	if raw_path.size() >= 2:
		draw_polyline(raw_path, Color(0.3, 0.6, 1.0, 0.6), 1.0)
	if smoothed_path.size() >= 2:
		draw_polyline(smoothed_path, Color(0.3, 0.85, 1.0, 0.9), 3.0)
	draw_circle(cell_center(goal_cell), 9.0, Color(0.3, 1.0, 0.4))
	draw_string(ThemeDB.fallback_font, cell_center(goal_cell) + Vector2(-5, 5), "G",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.BLACK)


func _build_panel() -> void:
	var panel := DemoPanel.new()
	add_child(panel)
	panel.add_title("Demo 2 — Pathfinding")
	panel.add_text("Clique esq.: destino · Clique dir.: mover agente · Shift+arrastar ou botão do meio: paredes · Esc menu", 12)
	stats = panel.add_text("", 12, Color(0.6, 1.0, 0.7))
	panel.add_separator()
	var heuristic_option := panel.add_option("Heurística do A* custom:", AStarCustom.HEURISTIC_NAMES.values(), func(i: int) -> void:
		astar_custom.heuristic = i as AStarCustom.Heuristic
		_recompute())
	heuristic_option.select(astar_custom.heuristic)
	panel.add_slider("Peso da heurística (w)", 0.0, 5.0, 0.1, 1.0, func(v: float) -> void:
		astar_custom.heuristic_weight = v
		_recompute())
	panel.add_check("Permitir diagonais", true, func(on: bool) -> void:
		astar_custom.allow_diagonal = on
		_rebuild())
	panel.add_check("Suavizar caminho (string pulling)", true, func(on: bool) -> void:
		use_smoothing = on
		_recompute())
	panel.add_check("Destino segue o rato (recálculo dinâmico)", false, func(on: bool) -> void:
		follow_mouse = on)
	panel.add_slider("Densidade de paredes", 0.0, 0.4, 0.01, wall_density, func(v: float) -> void:
		wall_density = v)
	panel.add_button("Novo mapa aleatório", func() -> void:
		_random_walls()
		agent.global_position = cell_center(Vector2i(2, 2))
		_rebuild())
	panel.add_button("Limpar paredes", func() -> void:
		walls.clear()
		_random_walls_border_only()
		_rebuild())


func _random_walls_border_only() -> void:
	for x in GRID.x:
		for y in GRID.y:
			if x == 0 or y == 0 or x == GRID.x - 1 or y == GRID.y - 1:
				walls[Vector2i(x, y)] = true
