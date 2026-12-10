class_name Collectible
extends Area2D
## Documento secreto a recolher. Area2D que deteta a entrada do jogador.
## Cria a sua própria forma de colisão (pode ser instanciado só por código).

@export var pickup_radius: float = 14.0

var _time: float = 0.0


func _ready() -> void:
	collision_layer = 8   # camada 4 "pickups"
	collision_mask = 2    # deteta o jogador
	monitorable = false
	var shape := CircleShape2D.new()
	shape.radius = pickup_radius
	var collision := CollisionShape2D.new()
	collision.shape = shape
	add_child(collision)
	body_entered.connect(_on_body_entered)
	add_to_group("collectibles")


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		GameManager.collect_item()
		NoiseSystem.emit_noise(self, global_position, 60.0)
		queue_free()


func _draw() -> void:
	var s := 9.0 + sin(_time * 4.0) * 1.5
	var points := PackedVector2Array([Vector2(0, -s), Vector2(s * 0.75, 0), Vector2(0, s), Vector2(-s * 0.75, 0)])
	draw_colored_polygon(points, Color(1.0, 0.85, 0.2))
	draw_arc(Vector2.ZERO, s + 5.0, 0.0, TAU, 24, Color(1.0, 0.85, 0.2, 0.35), 1.5)
