class_name BTSelector
extends BTNode
## SELECTOR (ou "Fallback", símbolo "?") — avalia os filhos por ordem e devolve
## o resultado do primeiro que NÃO falhar. Representa PRIORIDADES:
## o primeiro filho é o mais importante.
##
## É "reativo": volta a avaliar desde o primeiro filho em cada tick, por isso um
## comportamento mais prioritário (ex.: fugir) interrompe um menos prioritário.

var children: Array[BTNode] = []


func _init(node_name: String, child_nodes: Array) -> void:
	name = node_name
	children.assign(child_nodes)


func _tick(actor: Node, blackboard: Dictionary) -> int:
	for child in children:
		var status := child.tick(actor, blackboard)
		if status != Status.FAILURE:
			return status
	return Status.FAILURE


func get_children() -> Array[BTNode]:
	return children
