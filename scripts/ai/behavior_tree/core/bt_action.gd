class_name BTAction
extends BTNode
## Folha AÇÃO — executa algo no mundo. O Callable recebe (delta) e devolve um
## BTNode.Status (normalmente RUNNING enquanto decorre e SUCCESS quando acaba).
## Regista no blackboard o nome da ação ativa (mostrado por cima do NPC).

var action: Callable


func _init(node_name: String, action_callable: Callable) -> void:
	name = node_name
	action = action_callable


func _tick(_actor: Node, blackboard: Dictionary) -> int:
	var status: int = action.call(blackboard.get("delta", 0.016))
	if status != Status.FAILURE:
		blackboard["current_action"] = name
	return status
