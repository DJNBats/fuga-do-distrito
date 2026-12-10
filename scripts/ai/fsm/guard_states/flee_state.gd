extends GuardState
## FLEE — com pouca vida o guarda foge: escolhe um ponto seguro longe do
## jogador (A*) e liga Evasion. Pede reforços ao começar a fugir.
## Longe do perigo recupera vida; recuperado, regressa ao posto.

const SAFE_DISTANCE := 230.0
const HEAL_PER_SECOND := 7.0
const RECOVERED_RATIO := 0.7

var _replan_timer: float = 0.0


func enter(_msg: Dictionary = {}) -> void:
	guard.state_text = "FLEE"
	guard.speed_multiplier = 1.3
	guard.clear_movement()
	guard.flee_from(guard.get_player())
	_replan_timer = 1.5
	if guard.reinforcements_cooldown <= 0.0:
		guard.call_reinforcements(guard.global_position)


func physics_update(delta: float) -> void:
	_replan_timer -= delta
	var player := guard.get_player()
	var distance: float = INF
	if player != null:
		distance = guard.global_position.distance_to(player.global_position)

	if distance > SAFE_DISTANCE:
		guard.heal(HEAL_PER_SECOND * delta)
	if guard.health_ratio() >= RECOVERED_RATIO:
		transition_to("ReturnToPost")
		return
	# Replaneia se chegou ao destino ou se o jogador está a aproximar-se.
	if _replan_timer <= 0.0 and (guard.has_arrived(20.0) or distance < 140.0):
		_replan_timer = 1.5
		if distance < SAFE_DISTANCE:
			guard.flee_from(player)
		else:
			guard.clear_movement()
