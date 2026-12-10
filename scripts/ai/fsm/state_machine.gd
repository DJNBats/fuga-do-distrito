class_name StateMachine
extends Node
## Máquina de Estados Finita genérica baseada em nós.
##
## Estrutura na cena:
##   Guard (EnemyBase)
##   └── StateMachine          <- este script
##       ├── Patrol            <- script que estende State
##       ├── Chase
##       └── ...
##
## A entidade chama start(self) no seu _ready() e physics_update(delta) no
## seu ciclo de IA. Assim a ordem de execução é explícita e fácil de seguir.

signal state_changed(previous: String, current: String)

@export var initial_state: String = "Patrol"
## Imprime as transições na consola (útil para relatório/apresentação).
@export var log_transitions: bool = false

var states: Dictionary = {}
var current_state: State = null
var current_state_name: String = ""
var time_in_state: float = 0.0
## Últimas transições (para o overlay de debug).
var history: Array[String] = []


func start(entity: Node) -> void:
	for child in get_children():
		if child is State:
			child.machine = self
			child.entity = entity
			states[String(child.name)] = child
	transition_to(initial_state)


func physics_update(delta: float) -> void:
	if current_state == null:
		return
	time_in_state += delta
	current_state.physics_update(delta)


func transition_to(state_name: String, msg: Dictionary = {}) -> void:
	if not states.has(state_name):
		push_warning("StateMachine: estado '%s' não existe." % state_name)
		return
	var previous := current_state_name
	if current_state != null:
		current_state.exit()
	current_state = states[state_name]
	current_state_name = state_name
	time_in_state = 0.0
	history.append(state_name)
	if history.size() > 6:
		history.pop_front()
	if log_transitions:
		print("[FSM] %s: %s -> %s" % [get_parent().name, previous, state_name])
	current_state.enter(msg)
	state_changed.emit(previous, state_name)


func is_in(state_name: String) -> bool:
	return current_state_name == state_name
