extends GuardState
## INVESTIGATE — vai (A*) até à posição de um ruído/alarme/vislumbre, olha à
## volta durante uns segundos e regressa ao posto. Novos ruídos atualizam o
## destino (recálculo de rota quando o alvo muda).

const LOOK_TIME := 2.5
const TIMEOUT := 15.0

var _target: Vector2
var _look_timer: float = 0.0


func enter(msg: Dictionary = {}) -> void:
	_target = msg.get("position", guard.global_position)
	guard.state_text = "INVESTIGATE (alarme)" if msg.get("alarm", false) else "INVESTIGATE"
	guard.speed_multiplier = 1.15
	guard.clear_movement()
	guard.move_to(_target, true)
	_look_timer = 0.0


func physics_update(delta: float) -> void:
	if check_threats():
		return
	var p := guard.perception
	if p.heard_noise:
		_target = p.noise_position
		p.consume_noise()
		_look_timer = 0.0
		guard.move_to(_target, true)
	# Se está a ver algo suspeito, olha para lá.
	if p.can_see_target and p.get_target() != null:
		guard.face_towards(p.get_target().global_position, delta)

	if guard.has_arrived(22.0):
		guard.clear_movement()
		look_around(delta)
		_look_timer += delta
		if _look_timer >= LOOK_TIME:
			transition_to("ReturnToPost")
	elif machine.time_in_state > TIMEOUT:
		transition_to("ReturnToPost")
