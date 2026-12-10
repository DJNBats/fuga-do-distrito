class_name BTCondition
extends BTNode
## Folha CONDIÇÃO — faz uma pergunta. SUCCESS se verdadeiro, FAILURE se falso.
## A pergunta é um Callable que devolve bool, ex.: actor.is_badly_hurt

var predicate: Callable


func _init(node_name: String, predicate_callable: Callable) -> void:
	name = node_name
	predicate = predicate_callable


func _tick(_actor: Node, _blackboard: Dictionary) -> int:
	return Status.SUCCESS if predicate.call() else Status.FAILURE
