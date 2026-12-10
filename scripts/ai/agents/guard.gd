class_name Guard
extends EnemyBase
## Guarda comum — decisão por MÁQUINA DE ESTADOS FINITA.
##
## Estados (nós filhos de StateMachine na cena guard.tscn):
##   Patrol -> Investigate -> Chase -> Attack
##                 ^           |  \-> Search -> ReturnToPost -> Patrol
##                 |           \-> CallReinforcements -> Chase
##   (qualquer)    \-- ruído      (vida baixa) -> Flee -> ReturnToPost
##
## Diagrama completo em documentation/02_ARQUITETURA_IA.md.

@onready var state_machine: StateMachine = $StateMachine


func _ready() -> void:
	super._ready()
	state_machine.start(self)


## Ciclo de IA: a FSM decide, o SteeringAgent move.
func _update_ai(delta: float) -> void:
	state_machine.physics_update(delta)


func is_engaging_player() -> bool:
	return state_machine.current_state_name in ["Chase", "Attack"]
