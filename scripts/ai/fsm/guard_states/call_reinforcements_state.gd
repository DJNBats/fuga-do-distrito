extends GuardState
## CALL_REINFORCEMENTS — o guarda pára por instantes a "falar ao rádio":
## emite o pedido de reforços (ativa o Esquadrão) e o alarme (guardas
## próximos investigam). Depois passa a CHASE.

const RADIO_TIME := 0.8


func enter(_msg: Dictionary = {}) -> void:
	guard.state_text = "CALL REINFORCEMENTS"
	guard.speed_multiplier = 1.0
	guard.clear_movement()
	var position := guard.perception.last_known_position
	guard.call_reinforcements(position)
	guard.raise_alarm(position)


func physics_update(delta: float) -> void:
	if guard.is_badly_hurt():
		transition_to("Flee")
		return
	var player := guard.get_player()
	if player != null:
		guard.face_towards(player.global_position, delta, 10.0)
	if machine.time_in_state >= RADIO_TIME:
		transition_to("Chase")
