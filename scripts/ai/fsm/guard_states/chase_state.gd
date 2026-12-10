extends GuardState
## CHASE — persegue o jogador mais rápido.
##   - Vê o jogador: Pursuit (prevê a posição futura).
##   - Perdeu de vista: A* até à última posição conhecida (memória).
##   - Chegou lá e não o vê: passa a SEARCH, prevendo para onde ele foi.


func enter(_msg: Dictionary = {}) -> void:
	guard.state_text = "CHASE"
	guard.speed_multiplier = guard.chase_speed_multiplier
	guard.clear_movement()


func physics_update(_delta: float) -> void:
	if guard.is_badly_hurt():
		transition_to("Flee")
		return
	var player := guard.get_player()
	var p := guard.perception
	if player == null:
		transition_to("ReturnToPost")
		return

	if p.is_target_detected:
		guard.chase(player)
		if guard.can_attack(player):
			transition_to("Attack")
		return

	# Perdeu o contacto visual -> usar memória.
	guard.move_to(p.last_known_position)
	if p.time_since_seen > 0.6 and (guard.has_arrived(26.0) or p.time_since_seen > 5.0):
		var predicted := p.last_known_position + p.last_known_velocity * 0.8
		transition_to("Search", {"position": predicted})
