class_name GridPathfinder
extends RefCounted
## Pathfinding em grelha usando o AStarGrid2D nativo do Godot 4 (rápido, em C++).
##
## Fluxo: pathfinding encontra O CAMINHO  ->  steering (Path Following) SEGUE-O.
##
##  1. A grelha é construída a partir do mapa ASCII (células '#' e 'O' sólidas).
##  2. find_path() devolve pontos no mundo (centros das células).
##  3. smooth_path() remove pontos desnecessários com testes de linha de visão
##     ("string pulling"), para o movimento não parecer em escada.
##
## Para fins académicos existe também AStarCustom (A* escrito em GDScript),
## usado na cena de demonstração para comparar heurísticas e nós explorados.

const INVALID_CELL := Vector2i(-1, -1)

var astar: AStarGrid2D = AStarGrid2D.new()
var cell_size: int = 32
var grid_size: Vector2i = Vector2i.ZERO
## Distância mínima às paredes ao suavizar o caminho (≈ raio do agente).
var clearance: float = 11.0


func setup(size: Vector2i, cell: int, solid_cells: Array[Vector2i], allow_diagonal: bool = true) -> void:
	grid_size = size
	cell_size = cell
	astar.region = Rect2i(Vector2i.ZERO, size)
	astar.cell_size = Vector2(cell, cell)
	astar.offset = Vector2(cell, cell) * 0.5   # get_point_path devolve centros
	# Diagonais só se não "cortarem" cantos de paredes.
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES if allow_diagonal \
		else AStarGrid2D.DIAGONAL_MODE_NEVER
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.update()
	for cell_pos in solid_cells:
		astar.set_point_solid(cell_pos, true)


# --------------------------------------------------------------------------
# Conversões célula <-> mundo
# --------------------------------------------------------------------------

func world_to_cell(world_pos: Vector2) -> Vector2i:
	return Vector2i(floori(world_pos.x / cell_size), floori(world_pos.y / cell_size))


func cell_to_world(cell_pos: Vector2i) -> Vector2:
	return Vector2(cell_pos) * cell_size + Vector2(cell_size, cell_size) * 0.5


func is_walkable(cell_pos: Vector2i) -> bool:
	return astar.is_in_boundsv(cell_pos) and not astar.is_point_solid(cell_pos)


func is_world_point_walkable(world_pos: Vector2) -> bool:
	return is_walkable(world_to_cell(world_pos))


## Procura a célula caminhável mais próxima (anéis crescentes à volta da célula).
func nearest_walkable(cell_pos: Vector2i, max_radius: int = 5) -> Vector2i:
	if is_walkable(cell_pos):
		return cell_pos
	for r in range(1, max_radius + 1):
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var candidate := cell_pos + Vector2i(dx, dy)
				if is_walkable(candidate):
					return candidate
	return INVALID_CELL


# --------------------------------------------------------------------------
# Procura de caminhos
# --------------------------------------------------------------------------

## Caminho entre dois pontos do mundo. Devolve vazio se não existir.
func find_path(from: Vector2, to: Vector2, smooth: bool = true) -> PackedVector2Array:
	var start := nearest_walkable(world_to_cell(from))
	var goal := nearest_walkable(world_to_cell(to))
	if start == INVALID_CELL or goal == INVALID_CELL:
		return PackedVector2Array()
	var points: PackedVector2Array = astar.get_point_path(start, goal)
	if points.is_empty():
		return points
	# Termina exatamente no destino, se for caminhável.
	if is_world_point_walkable(to):
		points[points.size() - 1] = to
	if smooth:
		points = smooth_path(points)
	return points


## "String pulling": a partir de um ponto âncora, salta todos os pontos
## intermédios enquanto houver linha de visão livre.
func smooth_path(points: PackedVector2Array) -> PackedVector2Array:
	if points.size() <= 2:
		return points
	var result := PackedVector2Array([points[0]])
	var anchor := 0
	for i in range(2, points.size()):
		if not has_line_of_sight(points[anchor], points[i]):
			result.append(points[i - 1])
			anchor = i - 1
	result.append(points[points.size() - 1])
	return result


## Testa se o segmento a->b (com largura 2*clearance) atravessa só células livres.
func has_line_of_sight(a: Vector2, b: Vector2) -> bool:
	var direction := b - a
	var length := direction.length()
	if length < 1.0:
		return true
	var normal := direction / length
	var side := normal.orthogonal() * clearance
	var steps := int(length / (cell_size * 0.25)) + 1
	for s in range(steps + 1):
		var p := a + normal * (length * float(s) / steps)
		if not is_world_point_walkable(p) \
				or not is_world_point_walkable(p + side) \
				or not is_world_point_walkable(p - side):
			return false
	return true


## Ponto caminhável aleatório perto de 'center' (usado no estado SEARCH).
func random_walkable_point_near(center: Vector2, max_distance: float, attempts: int = 20) -> Vector2:
	for i in attempts:
		var candidate := center + Vector2(randf_range(-1, 1), randf_range(-1, 1)) * max_distance
		var cell_pos := world_to_cell(candidate)
		if is_walkable(cell_pos):
			return cell_to_world(cell_pos)
	return center


## Lista de todas as células caminháveis (útil para demos e spawns).
func walkable_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for x in grid_size.x:
		for y in grid_size.y:
			if is_walkable(Vector2i(x, y)):
				cells.append(Vector2i(x, y))
	return cells
