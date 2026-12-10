extends Node
## DebugSettings (autoload) — controla o que é desenhado para fins académicos.
##
## Teclas (funcionam em qualquer cena):
##   F1 — cones de visão e raio de audição
##   F2 — caminhos A* e waypoints
##   F3 — vetores de steering (velocidade, força, feelers)
##   F4 — etiquetas de estado (FSM / Behavior Tree)
##   F5 — grelha de pathfinding

var show_perception: bool = true
var show_paths: bool = true
var show_steering: bool = false
var show_state_labels: bool = true
var show_grid: bool = false


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match event.keycode:
		KEY_F1:
			show_perception = not show_perception
		KEY_F2:
			show_paths = not show_paths
		KEY_F3:
			show_steering = not show_steering
		KEY_F4:
			show_state_labels = not show_state_labels
		KEY_F5:
			show_grid = not show_grid
		_:
			return
	EventBus.debug_settings_changed.emit()
