extends Node2D
## DEMO 4 — FLOCKING (Boids de Reynolds)
##
## Pombos com Separation + Alignment + Cohesion + Wander. O rato é um
## predador: movê-lo depressa perto do bando assusta-o (Evasion) e o susto
## propaga-se aos vizinhos. O pombo destacado mostra o raio de vizinhança e
## as ligações aos vizinhos considerados.

var arena: DemoArena
var mouse: MouseTarget
var birds: Array[Bird] = []
var info: Label
var overlay: Node2D

var bird_count: int = 32
var weights: Dictionary = {
	SteeringBehaviors.Behavior.SEPARATION: 1.5,
	SteeringBehaviors.Behavior.ALIGNMENT: 0.8,
	SteeringBehaviors.Behavior.COHESION: 1.2,
	SteeringBehaviors.Behavior.WANDER: 0.4,
}
var enabled: Dictionary = {
	SteeringBehaviors.Behavior.SEPARATION: true,
	SteeringBehaviors.Behavior.ALIGNMENT: true,
	SteeringBehaviors.Behavior.COHESION: true,
	SteeringBehaviors.Behavior.WANDER: true,
}
var neighbor_radius: float = 90.0
var max_speed: float = 70.0
var predator_enabled: bool = true


func _ready() -> void:
	DebugSettings.show_steering = false
	arena = DemoArena.new()
	arena.inner_walls = [Rect2(420, 300, 120, 16)]
	add_child(arena)
	arena.build()
	mouse = MouseTarget.new()
	mouse.color = Color(1.0, 0.4, 0.4)
	add_child(mouse)
	_spawn()
	overlay = Node2D.new()
	overlay.z_index = 10
	overlay.draw.connect(_draw_overlay)
	add_child(overlay)
	_build_panel()


func _spawn() -> void:
	for bird in birds:
		bird.queue_free()
	birds.clear()
	var r := arena.arena_rect.grow(-40)
	for i in bird_count:
		var bird := Bird.new()
		bird.position = Vector2(randf_range(r.position.x, r.end.x), randf_range(r.position.y, r.end.y))
		bird.heading = Vector2.from_angle(randf() * TAU)
		bird.threat = mouse
		add_child(bird)
		bird.home_position = arena.arena_rect.get_center()
		bird.home_radius = 300.0
		birds.append(bird)
	_apply_settings()


func _apply_settings() -> void:
	for bird in birds:
		bird.max_speed = max_speed
		bird.steering.neighbor_radius = neighbor_radius
		bird.scare_distance_running = 130.0 if predator_enabled else 0.0
		bird.scare_distance_walking = 45.0 if predator_enabled else 0.0
		for b in weights.keys():
			bird.steering.weights[b] = weights[b]
			if bird.scared_time_left <= 0.0 or b != SteeringBehaviors.Behavior.WANDER:
				bird.steering.set_on(b, enabled[b])


func _process(_delta: float) -> void:
	overlay.queue_redraw()
	if birds.is_empty():
		return
	var average_heading := Vector2.ZERO
	var scared := 0
	for bird in birds:
		average_heading += bird.heading
		if bird.scared_time_left > 0.0:
			scared += 1
	# Polarização: 1 = todos alinhados, 0 = direções aleatórias.
	var polarization := average_heading.length() / birds.size()
	info.text = "Pombos: %d · assustados: %d\nPolarização (alinhamento global): %.2f\nVizinhos do pombo destacado: %d" % [
		birds.size(), scared, polarization, birds[0].steering.neighbors.size()]


func _draw_overlay() -> void:
	if birds.is_empty():
		return
	var focus := birds[0]
	overlay.draw_arc(focus.global_position, neighbor_radius, 0.0, TAU, 40, Color(1, 1, 0, 0.4), 1.0)
	for neighbor in focus.steering.neighbors:
		overlay.draw_line(focus.global_position, neighbor.global_position, Color(1, 1, 0, 0.35), 1.0)
	overlay.draw_circle(focus.global_position, 3.0, Color.YELLOW)


func _build_panel() -> void:
	var panel := DemoPanel.new()
	add_child(panel)
	panel.add_title("Demo 4 — Flocking")
	panel.add_text("Move o rato depressa perto do bando para o assustar. O pombo amarelo mostra os vizinhos. Esc menu.", 12)
	info = panel.add_text("", 12, Color(0.6, 1.0, 0.7))
	panel.add_separator()
	for b in weights.keys():
		var behavior: int = b
		var name_text: String = SteeringBehaviors.BEHAVIOR_NAMES[behavior]
		panel.add_check(name_text, true, func(on: bool) -> void:
			enabled[behavior] = on
			_apply_settings())
		panel.add_slider("Peso " + name_text, 0.0, 5.0, 0.1, weights[behavior], func(v: float) -> void:
			weights[behavior] = v
			_apply_settings())
	panel.add_separator()
	panel.add_slider("Raio de vizinhança", 10, 200, 5, neighbor_radius, func(v: float) -> void:
		neighbor_radius = v
		_apply_settings())
	panel.add_slider("Velocidade máxima", 20, 250, 5, max_speed, func(v: float) -> void:
		max_speed = v
		_apply_settings())
	panel.add_check("Rato é predador (Evasion)", true, func(on: bool) -> void:
		predator_enabled = on
		_apply_settings())
	panel.add_slider("Número de pombos", 2, 120, 1, bird_count, func(v: float) -> void:
		bird_count = int(v))
	panel.add_button("Recriar bando", _spawn)
