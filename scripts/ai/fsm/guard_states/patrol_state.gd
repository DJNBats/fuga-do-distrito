extends GuardState
## PATROL — percorre a rota de patrulha (A* entre waypoints consecutivos +
## Path Following). Pára um momento em cada waypoint a olhar à volta.
## Sem rota: fica no posto a vigiar (rodando a cabeça).

const WAIT_AT_WAYPOINT := 1.2

var _index: int = 0
var _wait: float = 0.0


func enter(_msg: Dictionary = {}) -> void:
	guard.state_text = "PATROL"
	guard.speed_multiplier = 1.0
	guard.clear_movement()
	_wait = 0.0
	if guard.patrol_points.size() > 0:
		_index = _closest_waypoint()
		guard.move_to(guard.patrol_points[_index], true)


func physics_update(delta: float) -> void:
	if check_threats() or check_suspicion() or check_hearing():
		return
	if guard.patrol_points.is_empty():
		look_around(delta, 0.8)
		return
	if guard.has_arrived(18.0):
		_wait += delta
		guard.clear_movement()
		look_around(delta)
		if _wait >= WAIT_AT_WAYPOINT:
			_wait = 0.0
			_index = (_index + 1) % guard.patrol_points.size()
			guard.move_to(guard.patrol_points[_index], true)


func _closest_waypoint() -> int:
	var best := 0
	var best_distance := INF
	for i in guard.patrol_points.size():
		var d := guard.global_position.distance_to(guard.patrol_points[i])
		if d < best_distance:
			best_distance = d
			best = i
	return best
