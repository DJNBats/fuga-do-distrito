class_name DemoArena
extends Node2D
## Arena retangular simples para demos sem grelha: chão, paredes de contorno
## (StaticBody2D) e paredes interiores opcionais. Usada pelas demos de steering
## e de flocking.

var arena_rect: Rect2 = Rect2(20, 20, 900, 680)
var inner_walls: Array[Rect2] = []

const WALL := 16.0


func build() -> void:
	var r := arena_rect
	_add_wall(Rect2(r.position.x - WALL, r.position.y - WALL, r.size.x + WALL * 2, WALL))
	_add_wall(Rect2(r.position.x - WALL, r.end.y, r.size.x + WALL * 2, WALL))
	_add_wall(Rect2(r.position.x - WALL, r.position.y, WALL, r.size.y))
	_add_wall(Rect2(r.end.x, r.position.y, WALL, r.size.y))
	for wall in inner_walls:
		_add_wall(wall)
	queue_redraw()


func _add_wall(rect: Rect2) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = rect.get_center()
	var shape := RectangleShape2D.new()
	shape.size = rect.size
	var collision := CollisionShape2D.new()
	collision.shape = shape
	body.add_child(collision)
	add_child(body)
	body.set_meta("rect", rect)


func _draw() -> void:
	draw_rect(arena_rect, Color(0.14, 0.15, 0.18))
	for child in get_children():
		if child.has_meta("rect"):
			draw_rect(child.get_meta("rect"), Color(0.33, 0.35, 0.41))
