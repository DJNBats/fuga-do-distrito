class_name BTNode
extends RefCounted
## Nó base de uma Behavior Tree.
##
## Cada nó, quando "tick"-ado, devolve um de três estados:
##   SUCCESS — terminou com sucesso
##   FAILURE — falhou / condição falsa
##   RUNNING — ainda está a executar (continua no próximo tick)
##
## Tipos de nós implementados:
##   Compostos  : BTSelector (OU, prioridades), BTSequence (E, passos)
##   Decoradores: BTInverter, BTCooldown
##   Folhas     : BTCondition (pergunta), BTAction (faz algo)

enum Status { SUCCESS, FAILURE, RUNNING }

var name: String = "BTNode"
## Último resultado (usado pelo visualizador de debug).
var last_status: int = Status.FAILURE
## Último instante (ms) em que este nó foi avaliado.
var last_tick_msec: int = 0


func tick(actor: Node, blackboard: Dictionary) -> int:
	last_tick_msec = Time.get_ticks_msec()
	last_status = _tick(actor, blackboard)
	return last_status


## Implementado pelas subclasses.
func _tick(_actor: Node, _blackboard: Dictionary) -> int:
	return Status.FAILURE


func get_children() -> Array[BTNode]:
	var none: Array[BTNode] = []
	return none


static func status_name(status: int) -> String:
	match status:
		Status.SUCCESS:
			return "SUCCESS"
		Status.RUNNING:
			return "RUNNING"
	return "FAILURE"
