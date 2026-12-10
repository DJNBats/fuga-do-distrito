class_name Crate
extends StaticBody2D
## Caixote: obstáculo circular. Está no grupo "obstacles" (lido pelo
## comportamento Obstacle Avoidance) e na camada "world" (bloqueia a física,
## a linha de visão e é sólido na grelha do A*).

@export var radius: float = 13.0


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	add_to_group("obstacles")
	var shape := CircleShape2D.new()
	shape.radius = radius
	var collision := CollisionShape2D.new()
	collision.shape = shape
	add_child(collision)


func _draw() -> void:
	draw_circle(Vector2.ZERO, radius, Color(0.55, 0.38, 0.2))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 20, Color(0.3, 0.2, 0.1), 2.0)
	draw_line(Vector2(-radius * 0.6, -radius * 0.6), Vector2(radius * 0.6, radius * 0.6), Color(0.3, 0.2, 0.1), 2.0)
	draw_line(Vector2(-radius * 0.6, radius * 0.6), Vector2(radius * 0.6, -radius * 0.6), Color(0.3, 0.2, 0.1), 2.0)
