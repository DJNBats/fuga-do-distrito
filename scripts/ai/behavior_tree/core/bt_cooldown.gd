class_name BTCooldown
extends BTNode
## Decorador COOLDOWN — depois de o filho terminar com SUCCESS, devolve FAILURE
## durante 'cooldown' segundos (impede repetir uma ação, ex.: pedir reforços).

var child: BTNode
var cooldown: float = 10.0
var _ready_at_msec: int = 0


func _init(seconds: float, child_node: BTNode) -> void:
	cooldown = seconds
	child = child_node
	name = "Cooldown %.0fs" % seconds


func _tick(actor: Node, blackboard: Dictionary) -> int:
	if Time.get_ticks_msec() < _ready_at_msec:
		return Status.FAILURE
	var status := child.tick(actor, blackboard)
	if status == Status.SUCCESS:
		_ready_at_msec = Time.get_ticks_msec() + int(cooldown * 1000.0)
	return status


func remaining() -> float:
	return maxf(0.0, (_ready_at_msec - Time.get_ticks_msec()) / 1000.0)


func get_children() -> Array[BTNode]:
	var result: Array[BTNode] = [child]
	return result
