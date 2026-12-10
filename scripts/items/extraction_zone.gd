class_name ExtractionZone
extends Area2D
## Zona de extração: vitória quando o jogador entra com todos os documentos.

signal player_entered_without_items(missing: int)

var size: Vector2 = Vector2(64, 64)
var _time: float = 0.0


func _ready() -> void:
	collision_layer = 8
	collision_mask = 2
	monitorable = false
	var shape := RectangleShape2D.new()
	shape.size = size
	var collision := CollisionShape2D.new()
	collision.shape = shape
	add_child(collision)
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _on_body_entered(body: Node2D) -> void:
	if not (body is Player):
		return
	if GameManager.can_extract():
		GameManager.finish_game(true)
	else:
		player_entered_without_items.emit(GameManager.items_required - GameManager.items_collected)


func _draw() -> void:
	var rect := Rect2(-size * 0.5, size)
	var unlocked := GameManager.can_extract()
	var color := Color(0.2, 0.9, 0.4) if unlocked else Color(0.5, 0.5, 0.5)
	draw_rect(rect, Color(color, 0.12 + 0.06 * sin(_time * 3.0)))
	draw_rect(rect, color, false, 2.0)
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(-size.x * 0.5, -size.y * 0.5 - 6), "EXTRAÇÃO",
		HORIZONTAL_ALIGNMENT_CENTER, size.x, 12, color)
