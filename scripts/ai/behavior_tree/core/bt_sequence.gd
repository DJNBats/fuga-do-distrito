class_name BTSequence
extends BTNode
## SEQUENCE (símbolo "→") — avalia os filhos por ordem; falha assim que um
## filho falhar. Só tem sucesso se TODOS tiverem sucesso.
## Padrão comum: [Condição, Condição, Ação] = "se ... e ... então faz ...".

var children: Array[BTNode] = []


func _init(node_name: String, child_nodes: Array) -> void:
	name = node_name
	children.assign(child_nodes)


func _tick(actor: Node, blackboard: Dictionary) -> int:
	for child in children:
		var status := child.tick(actor, blackboard)
		if status != Status.SUCCESS:
			return status
	return Status.SUCCESS


func get_children() -> Array[BTNode]:
	return children
