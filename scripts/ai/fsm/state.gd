class_name State
extends Node
## Estado base de uma Máquina de Estados Finita (FSM).
##
## Cada estado é um nó filho do StateMachine. O nome do nó é o nome do estado
## (ex.: "Patrol", "Chase"). As subclasses implementam:
##   enter(msg)            -> ao entrar (msg = dados opcionais, ex.: posição do ruído)
##   exit()                -> ao sair
##   physics_update(delta) -> todos os frames de física enquanto ativo
## e chamam transition_to("OutroEstado") para mudar de estado.

## Máquina a que este estado pertence (definida pelo StateMachine).
var machine: StateMachine
## Entidade controlada (o pai do StateMachine, normalmente um EnemyBase).
var entity: Node


func enter(_msg: Dictionary = {}) -> void:
	pass


func exit() -> void:
	pass


func physics_update(_delta: float) -> void:
	pass


func transition_to(state_name: String, msg: Dictionary = {}) -> void:
	machine.transition_to(state_name, msg)
