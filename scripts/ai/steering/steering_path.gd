class_name SteeringPath
extends RefCounted
## Caminho (lista de waypoints) usado pelo comportamento Path Following.
##
## Pode vir de:
##  - uma rota de patrulha fixa (waypoints do mapa, normalmente em loop);
##  - um caminho calculado pelo A* (GridPathfinder), sem loop.

var points: PackedVector2Array = PackedVector2Array()
var current_index: int = 0
var looped: bool = false


func _init(new_points: PackedVector2Array = PackedVector2Array(), is_looped: bool = false) -> void:
	set_points(new_points, is_looped)


func set_points(new_points: PackedVector2Array, is_looped: bool = false) -> void:
	points = new_points
	looped = is_looped
	current_index = 0


func clear() -> void:
	points = PackedVector2Array()
	current_index = 0


func is_empty() -> bool:
	return points.is_empty()


func current_waypoint() -> Vector2:
	if points.is_empty():
		return Vector2.ZERO
	return points[current_index]


func final_point() -> Vector2:
	if points.is_empty():
		return Vector2.ZERO
	return points[points.size() - 1]


## Avança para o waypoint seguinte (volta ao início se o caminho for em loop).
func advance() -> void:
	if points.is_empty():
		return
	if current_index < points.size() - 1:
		current_index += 1
	elif looped:
		current_index = 0


## Verdadeiro quando o waypoint atual é o último de um caminho sem loop.
func is_last_waypoint() -> bool:
	return not looped and current_index >= points.size() - 1


## Pontos que ainda faltam percorrer (para desenho de debug).
func remaining_points() -> PackedVector2Array:
	if points.is_empty():
		return points
	return points.slice(current_index)
