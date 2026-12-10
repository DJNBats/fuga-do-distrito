extends GuardState
## SEARCH — o jogador escapou. Vai ao ponto previsto e depois visita alguns
## pontos aleatórios caminháveis à volta, olhando em cada um. Desiste ao fim
## de algum tempo e regressa ao posto (esquecendo o jogador).

const SPOTS := 3
const SEARCH_RADIUS := 170.0
const LOOK_TIME := 1.3
const TIMEOUT := 16.0

var _spots: Array[Vector2] = []
var _look_timer: float = 0.0


func enter(msg: Dictionary = {}) -> void:
	guard.state_text = "SEARCH"
	guard.speed_multiplier = 1.1
	guard.clear_movement()
	var center: Vector2 = msg.get("position", guard.perception.last_known_position)
	_spots.clear()
	_spots.append(center)
	var pathfinder := GameManager.get_pathfinder()
	for i in SPOTS:
		if pathfinder != null:
			_spots.append(pathfinder.random_walkable_point_near(center, SEARCH_RADIUS))
		else:
			_spots.append(center + Vector2(randf_range(-1, 1), randf_range(-1, 1)) * SEARCH_RADIUS)
	_look_timer = 0.0
	guard.move_to(_spots[0], true)


func physics_update(delta: float) -> void:
	if check_threats() or check_suspicion() or check_hearing():
		return
	if machine.time_in_state > TIMEOUT or _spots.is_empty():
		_give_up()
		return
	if guard.has_arrived(20.0):
		guard.clear_movement()
		look_around(delta, 2.5)
		_look_timer += delta
		if _look_timer >= LOOK_TIME:
			_look_timer = 0.0
			_spots.pop_front()
			if _spots.is_empty():
				_give_up()
			else:
				guard.move_to(_spots[0], true)


func _give_up() -> void:
	guard.perception.forget()
	transition_to("ReturnToPost")
