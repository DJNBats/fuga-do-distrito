class_name Stone
extends Node2D
## Pedra atirada pelo jogador: voa em arco até ao alvo e, ao cair, gera um
## ruído (NoiseSystem). Ferramenta de distração -> guardas passam a INVESTIGATE.

var start: Vector2
var target: Vector2
var noise_radius: float = 240.0
var flight_time: float = 0.55
var _t: float = 0.0


func _ready() -> void:
	global_position = start
	z_index = 6


func _process(delta: float) -> void:
	_t += delta / flight_time
	if _t >= 1.0:
		NoiseSystem.emit_noise(self, target, noise_radius)
		queue_free()
		return
	# Interpolação linear + "altura" parabólica (visual).
	var ground := start.lerp(target, _t)
	var height := sin(_t * PI) * 40.0
	global_position = ground + Vector2(0, -height)
	queue_redraw()


func _draw() -> void:
	draw_circle(Vector2.ZERO, 4.0, Color(0.8, 0.8, 0.75))
