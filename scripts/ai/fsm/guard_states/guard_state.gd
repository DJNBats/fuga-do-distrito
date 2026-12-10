class_name GuardState
extends State
## Base dos estados do Guarda. Contém as verificações de transição partilhadas
## por vários estados (evita repetir código em cada estado).
##
## Prioridade das transições (da mais à menos importante):
##   1. Vida baixa                 -> Flee
##   2. Jogador detetado           -> CallReinforcements (se disponível) ou Chase
##   3. Vislumbre do jogador       -> Investigate (posição vista)
##   4. Ruído ouvido / alarme      -> Investigate (posição do som)

## Atalho tipado para a entidade.
var guard: EnemyBase:
	get:
		return entity as EnemyBase


func check_threats() -> bool:
	if guard.is_badly_hurt():
		transition_to("Flee")
		return true
	if guard.perception.is_target_detected:
		if guard.reinforcements_cooldown <= 0.0:
			transition_to("CallReinforcements")
		else:
			transition_to("Chase")
		return true
	return false


func check_suspicion() -> bool:
	var p := guard.perception
	if p.can_see_target and p.suspicion > 0.5:
		var target := p.get_target()
		if target != null:
			transition_to("Investigate", {"position": target.global_position})
			return true
	return false


func check_hearing() -> bool:
	var p := guard.perception
	if p.heard_noise:
		var noise_pos := p.noise_position
		p.consume_noise()
		transition_to("Investigate", {"position": noise_pos})
		return true
	if p.alarm_active:
		var alarm_pos := p.alarm_position
		p.consume_alarm()
		transition_to("Investigate", {"position": alarm_pos, "alarm": true})
		return true
	return false


## Roda lentamente a cabeça (olhar à volta) enquanto está parado.
func look_around(delta: float, speed: float = 1.8) -> void:
	var swing := sin(machine.time_in_state * speed) * 2.2
	guard.heading = guard.heading.rotated(swing * delta).normalized()
