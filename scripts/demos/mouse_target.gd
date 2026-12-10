class_name MouseTarget
extends Node2D
## Alvo controlado pelo rato (cenas de demonstração). Expõe 'velocity' e
## 'heading' como um agente, para servir de alvo a Seek, Flee, Arrive,
## Pursuit e Evasion, e 'is_running' para assustar os pombos.

var velocity: Vector2 = Vector2.ZERO
var heading: Vector2 = Vector2.RIGHT
var is_running: bool = false
var follow_mouse: bool = true
var color: Color = Color(1.0, 0.85, 0.2)


func _physics_process(delta: float) -> void:
	var previous := global_position
	if follow_mouse:
		global_position = get_global_mouse_position()
	var instant := (global_position - previous) / maxf(delta, 0.0001)
	velocity = velocity.lerp(instant, 0.2)
	if velocity.length() > 5.0:
		heading = velocity.normalized()
	is_running = velocity.length() > 160.0
	queue_redraw()


func _draw() -> void:
	draw_arc(Vector2.ZERO, 10.0, 0.0, TAU, 24, color, 2.0)
	draw_line(Vector2(-14, 0), Vector2(14, 0), color, 1.0)
	draw_line(Vector2(0, -14), Vector2(0, 14), color, 1.0)
