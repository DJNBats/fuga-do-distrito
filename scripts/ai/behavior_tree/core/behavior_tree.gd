class_name BehaviorTree
extends RefCounted
## Executor de uma Behavior Tree.
##
## Guarda a raiz e o BLACKBOARD (dicionário partilhado onde os nós escrevem e
## leem dados: alvo atual, índice de patrulha, ação ativa, delta...).
## O NPC chama tick(delta) em cada frame de física.

var root: BTNode
var actor: Node
var blackboard: Dictionary = {}


func _init(tree_actor: Node, root_node: BTNode) -> void:
	actor = tree_actor
	root = root_node


func tick(delta: float) -> int:
	blackboard["delta"] = delta
	blackboard["current_action"] = ""
	return root.tick(actor, blackboard)


## Representação textual da árvore com o último estado de cada nó
## (usada no overlay de debug e na cena de demonstração).
func describe() -> String:
	var lines: PackedStringArray = []
	_describe_node(root, 0, lines, Time.get_ticks_msec())
	return "\n".join(lines)


func _describe_node(node: BTNode, depth: int, lines: PackedStringArray, now: int) -> void:
	var evaluated := now - node.last_tick_msec < 150
	var mark := "  ·"
	if evaluated:
		match node.last_status:
			BTNode.Status.SUCCESS:
				mark = "  ✔"
			BTNode.Status.RUNNING:
				mark = "  ▶"
			_:
				mark = "  ✘"
	lines.append("%s%s %s" % ["    ".repeat(depth), mark, node.name])
	for child in node.get_children():
		_describe_node(child, depth + 1, lines, now)
