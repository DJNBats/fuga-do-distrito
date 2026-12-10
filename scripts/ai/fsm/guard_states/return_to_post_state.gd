extends GuardState
## RETURN_TO_POST — regressa (A*) ao início da rota de patrulha ou ao posto.
## Continua atento: deteções e ruídos interrompem o regresso.


func enter(_msg: Dictionary = {}) -> void:
	guard.state_text = "RETURN TO POST"
	guard.speed_multiplier = 1.0
	guard.clear_movement()
	guard.move_to(_destination(), true)


func physics_update(_delta: float) -> void:
	if check_threats() or check_suspicion() or check_hearing():
		return
	if guard.has_arrived(20.0):
		transition_to("Patrol")


func _destination() -> Vector2:
	if guard.patrol_points.size() > 0:
		return guard.patrol_points[0]
	return guard.post_position
