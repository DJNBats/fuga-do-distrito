class_name AStarCustom
extends RefCounted
## Implementação didática do algoritmo A* em GDScript (sem AStarGrid2D).
##
##   f(n) = g(n) + w * h(n)
##   g(n) = custo real desde o início
##   h(n) = heurística (estimativa até ao objetivo)
##   w    = peso da heurística (1 = A* clássico; 0 = Dijkstra; >1 = mais "guloso")
##
## Devolve também a lista de nós explorados, para visualizar na cena de demo
## a diferença entre heurísticas (Manhattan, Euclidiana, Octile, Dijkstra).
##
## Nota: a lista aberta usa procura linear (simples de entender). Num jogo
## maior deve usar-se uma fila de prioridade (heap) -> O(log n) por operação.

enum Heuristic { MANHATTAN, EUCLIDEAN, OCTILE, DIJKSTRA }

const SQRT_2 := 1.4142136

const HEURISTIC_NAMES := {
	Heuristic.MANHATTAN: "Manhattan",
	Heuristic.EUCLIDEAN: "Euclidiana",
	Heuristic.OCTILE: "Octile",
	Heuristic.DIJKSTRA: "Dijkstra (h=0)",
}

const DIRECTIONS := [
	Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1),
]

var heuristic: Heuristic = Heuristic.OCTILE
var heuristic_weight: float = 1.0
var allow_diagonal: bool = true


## is_walkable: Callable(Vector2i) -> bool
## Devolve { "path": Array[Vector2i], "visited": Array[Vector2i], "cost": float }
func find_path(start: Vector2i, goal: Vector2i, is_walkable: Callable) -> Dictionary:
	var open_list: Array[Vector2i] = [start]
	var came_from: Dictionary = {}
	var g_score: Dictionary = {start: 0.0}
	var f_score: Dictionary = {start: estimate(start, goal)}
	var closed: Dictionary = {}
	var visited: Array[Vector2i] = []

	while not open_list.is_empty():
		# 1. Escolher o nó da lista aberta com menor f.
		var best_index := 0
		for i in range(1, open_list.size()):
			if f_score[open_list[i]] < f_score[open_list[best_index]]:
				best_index = i
		var current: Vector2i = open_list[best_index]
		open_list.remove_at(best_index)

		# 2. Objetivo atingido -> reconstruir o caminho.
		if current == goal:
			return {"path": _reconstruct(came_from, current), "visited": visited, "cost": g_score[current]}

		closed[current] = true
		visited.append(current)

		# 3. Expandir vizinhos.
		for direction in DIRECTIONS:
			var is_diagonal: bool = direction.x != 0 and direction.y != 0
			if is_diagonal and not allow_diagonal:
				continue
			var neighbor: Vector2i = current + direction
			if closed.has(neighbor) or not is_walkable.call(neighbor):
				continue
			# Não cortar cantos: as duas células ortogonais têm de estar livres.
			if is_diagonal and (not is_walkable.call(current + Vector2i(direction.x, 0))
					or not is_walkable.call(current + Vector2i(0, direction.y))):
				continue
			var step_cost := SQRT_2 if is_diagonal else 1.0
			var tentative_g: float = g_score[current] + step_cost
			if tentative_g < g_score.get(neighbor, INF):
				came_from[neighbor] = current
				g_score[neighbor] = tentative_g
				f_score[neighbor] = tentative_g + heuristic_weight * estimate(neighbor, goal)
				if not open_list.has(neighbor):
					open_list.append(neighbor)

	var no_path: Array[Vector2i] = []
	return {"path": no_path, "visited": visited, "cost": INF}


func estimate(a: Vector2i, b: Vector2i) -> float:
	var dx := absf(a.x - b.x)
	var dy := absf(a.y - b.y)
	match heuristic:
		Heuristic.MANHATTAN:
			return dx + dy
		Heuristic.EUCLIDEAN:
			return sqrt(dx * dx + dy * dy)
		Heuristic.OCTILE:
			return (dx + dy) + (SQRT_2 - 2.0) * minf(dx, dy)
	return 0.0  # DIJKSTRA


func _reconstruct(came_from: Dictionary, current: Vector2i) -> Array[Vector2i]:
	var path: Array[Vector2i] = [current]
	while came_from.has(current):
		current = came_from[current]
		path.push_front(current)
	return path
