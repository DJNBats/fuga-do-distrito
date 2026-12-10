class_name NoiseSystem
extends Node2D
## Sistema de ruído: emite o evento global e desenha uma onda visual.
##
## Uso (de qualquer script):
##     NoiseSystem.emit_noise(self, global_position, 180.0)
##
## Os NPCs com Perception ouvem o evento via EventBus.noise_emitted e decidem
## se estão dentro do raio (a audição é atenuada por paredes).

var radius: float = 100.0
var _age: float = 0.0
const DURATION := 0.6


static func emit_noise(source: Node, world_position: Vector2, noise_radius: float) -> void:
	EventBus.noise_emitted.emit(world_position, noise_radius, source)
	# Onda visual (só para feedback ao jogador / apresentação).
	if source != null and source.is_inside_tree():
		var ripple := NoiseSystem.new()
		ripple.radius = noise_radius
		ripple.global_position = world_position
		ripple.z_index = 5
		source.get_tree().current_scene.add_child(ripple)


func _process(delta: float) -> void:
	_age += delta
	if _age >= DURATION:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var t := _age / DURATION
	draw_arc(Vector2.ZERO, radius * t, 0.0, TAU, 48, Color(1.0, 1.0, 1.0, 0.5 * (1.0 - t)), 2.0)
