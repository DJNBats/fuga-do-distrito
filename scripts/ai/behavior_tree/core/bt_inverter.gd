class_name BTInverter
extends BTNode
## Decorador INVERTER — troca SUCCESS por FAILURE (RUNNING mantém-se).
## Ex.: BTInverter.new(BTCondition.new("Vê jogador?", ...)) = "não vê o jogador".

var child: BTNode


func _init(child_node: BTNode) -> void:
	child = child_node
	name = "NOT " + child_node.name


func _tick(actor: Node, blackboard: Dictionary) -> int:
	var status := child.tick(actor, blackboard)
	match status:
		Status.SUCCESS:
			return Status.FAILURE
		Status.FAILURE:
			return Status.SUCCESS
	return status


func get_children() -> Array[BTNode]:
	var result: Array[BTNode] = [child]
	return result
