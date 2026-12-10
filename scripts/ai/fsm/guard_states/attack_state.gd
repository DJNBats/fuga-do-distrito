extends GuardState
## ATTACK — parado, virado para o jogador, causa dano por segundo enquanto
## estiver em alcance. Se o jogador se afastar volta a CHASE.


func enter(_msg: Dictionary = {}) -> void:
	guard.state_text = "ATTACK"
	guard.speed_multiplier = 1.0
	guard.clear_movement()


func physics_update(delta: float) -> void:
	if guard.is_badly_hurt():
		transition_to("Flee")
		return
	var player := guard.get_player()
	if player == null:
		transition_to("ReturnToPost")
		return
	guard.face_towards(player.global_position, delta, 12.0)
	if not guard.can_attack(player):
		transition_to("Chase")
		return
	guard.attack_player(player, delta)
