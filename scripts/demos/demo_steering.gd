extends Node2D
## DEMO 1 — STEERING BEHAVIORS
##
## Agente vermelho = agente configurável. Verde = "wanderer" (alvo de Pursuit,
## perseguidor em Evasion, líder em Offset Pursuit). Rato = alvo de Seek/Flee/Arrive.
## Cada comportamento pode ser ligado/desligado nas checkboxes e os parâmetros
## ajustados nos sliders. F3 mostra/esconde vetores (verde = velocidade,
## vermelho = força de steering, branco = feelers, laranja = caixa de deteção).

const PRESETS := [
	"Seek (rato)", "Flee (rato)", "Arrive (rato)", "Pursuit (persegue o verde)",
	"Evasion (foge do verde)", "Wander", "Obstacle Avoidance (caixotes)",
	"Wall Avoidance (empurra contra paredes)", "Path Following (circuito)",
	"Offset Pursuit (formação em V)", "Flocking (Separation + Alignment + Cohesion)",
]

var arena: DemoArena
var agent: SteeringAgent
var wanderer: SteeringAgent
var mouse: MouseTarget
var followers: Array[SteeringAgent] = []
var flock: Array[SteeringAgent] = []
var loop_path: PackedVector2Array
var checks: Dictionary = {}
var info: Label
var panel: DemoPanel


func _ready() -> void:
	DebugSettings.show_steering = true
	DebugSettings.show_paths = true
	arena = DemoArena.new()
	arena.inner_walls = [Rect2(300, 190, 16, 220), Rect2(580, 420, 220, 16)]
	add_child(arena)
	arena.build()
	for p in [Vector2(470, 250), Vector2(520, 330), Vector2(430, 420), Vector2(700, 280), Vector2(200, 560), Vector2(760, 600)]:
		var crate := Crate.new()
		crate.position = p
		crate.radius = 16.0
		add_child(crate)

	mouse = MouseTarget.new()
	add_child(mouse)

	wanderer = _make_agent(Color(0.3, 0.85, 0.4), 90.0, Vector2(720, 180))
	agent = _make_agent(Color(0.9, 0.3, 0.3), 150.0, Vector2(450, 560))
	for i in 2:
		var follower := _make_agent(Color(0.95, 0.6, 0.2), 150.0, Vector2(100 + i * 40, 100))
		followers.append(follower)
	for i in 16:
		var boid := _make_agent(Color(0.7, 0.75, 0.85), 110.0,
			Vector2(randf_range(100, 850), randf_range(80, 650)), 7.0)
		boid.add_to_group("demo_flock")
		boid.steering.flocking_on(&"demo_flock")
		boid.steering.neighbor_radius = 70.0
		boid.steering.separation_strength = 900.0
		boid.steering.set_on(SteeringBehaviors.Behavior.WANDER)
		boid.steering.set_on(SteeringBehaviors.Behavior.WALL_AVOIDANCE)
		boid.steering.weights[SteeringBehaviors.Behavior.WANDER] = 0.4
		flock.append(boid)

	loop_path = PackedVector2Array([
		Vector2(90, 90), Vector2(250, 120), Vector2(260, 470), Vector2(520, 640),
		Vector2(860, 640), Vector2(860, 90), Vector2(400, 110)])

	# Alvos por omissão: assim qualquer checkbox funciona logo.
	var s := agent.steering
	s.pursuit_target = wanderer
	s.evade_target = wanderer
	s.leader = wanderer
	s.path.set_points(loop_path, true)
	s.flock_group = &"demo_flock"
	s.neighbor_radius = 70.0

	_build_panel()
	_apply_preset(0)


func _make_agent(color: Color, speed: float, pos: Vector2, r: float = 12.0) -> SteeringAgent:
	var a := SteeringAgent.new()
	a.body_color = color
	a.max_speed = speed
	a.radius = r
	a.position = pos
	a.collision_layer = 4
	a.collision_mask = 1
	add_child(a)
	return a


func _physics_process(_delta: float) -> void:
	agent.steering.target_position = mouse.global_position
	agent.steering.flee_position = mouse.global_position


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		agent.global_position = get_global_mouse_position()
		agent.velocity = Vector2.ZERO


func _process(_delta: float) -> void:
	var active: PackedStringArray = []
	for b in SteeringBehaviors.PRIORITY:
		if agent.steering.is_on(b):
			active.append("%s (%.0f)" % [SteeringBehaviors.BEHAVIOR_NAMES[b], agent.steering.debug_forces[b].length()])
	info.text = "Velocidade: %.0f / %.0f px/s\nForça total: %.0f / %.0f\nAtivos (força):\n  %s" % [
		agent.velocity.length(), agent.get_max_speed(), agent.last_steering_force.length(),
		agent.max_force, "\n  ".join(active)]


func _apply_preset(index: int) -> void:
	var s := agent.steering
	s.all_off()
	_set_active(followers, false)
	_set_active(flock, false)
	if agent.is_in_group("demo_flock"):
		agent.remove_from_group("demo_flock")
	wanderer.max_speed = 90.0
	wanderer.steering.all_off()
	wanderer.steering.set_on(SteeringBehaviors.Behavior.WANDER)
	wanderer.steering.set_on(SteeringBehaviors.Behavior.WALL_AVOIDANCE)
	wanderer.steering.set_on(SteeringBehaviors.Behavior.OBSTACLE_AVOIDANCE)

	s.set_on(SteeringBehaviors.Behavior.WALL_AVOIDANCE)
	match index:
		0:
			s.set_on(SteeringBehaviors.Behavior.SEEK)
		1:
			s.set_on(SteeringBehaviors.Behavior.FLEE)
		2:
			s.set_on(SteeringBehaviors.Behavior.ARRIVE)
		3:
			s.set_on(SteeringBehaviors.Behavior.PURSUIT)
		4:
			s.set_on(SteeringBehaviors.Behavior.EVADE)
			wanderer.max_speed = 120.0
			wanderer.steering.all_off()
			wanderer.steering.pursuit_on(agent)
			wanderer.steering.set_on(SteeringBehaviors.Behavior.WALL_AVOIDANCE)
		5:
			s.set_on(SteeringBehaviors.Behavior.WANDER)
		6:
			s.set_on(SteeringBehaviors.Behavior.WANDER)
			s.set_on(SteeringBehaviors.Behavior.OBSTACLE_AVOIDANCE)
		7:
			s.set_on(SteeringBehaviors.Behavior.SEEK)
		8:
			s.follow_path_on(loop_path, true)
		9:
			s.offset_pursuit_on(wanderer, Vector2(-40, -35))
			_set_active(followers, true)
			followers[0].steering.offset_pursuit_on(wanderer, Vector2(-40, 35))
			followers[1].steering.offset_pursuit_on(wanderer, Vector2(-80, 0))
		10:
			_set_active(flock, true)
			agent.add_to_group("demo_flock")
			s.flocking_on(&"demo_flock")
			s.set_on(SteeringBehaviors.Behavior.WANDER)
	for b in checks.keys():
		checks[b].set_pressed_no_signal(s.is_on(b))


func _set_active(agents: Array[SteeringAgent], active: bool) -> void:
	for a in agents:
		a.visible = active
		a.process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED
		if active and a not in flock:
			a.steering.set_on(SteeringBehaviors.Behavior.WALL_AVOIDANCE)


func _set_weight(behavior: int, value: float) -> void:
	agent.steering.weights[behavior] = value
	for boid in flock:
		boid.steering.weights[behavior] = value


func _build_panel() -> void:
	panel = DemoPanel.new()
	add_child(panel)
	panel.add_title("Demo 1 — Steering Behaviors")
	panel.add_text("Escolhe um cenário ou liga/desliga comportamentos à mão. Clique esquerdo teletransporta o agente vermelho. F3 vetores · Esc menu.", 12)
	panel.add_option("Cenário:", PRESETS, _apply_preset)
	panel.add_separator()
	info = panel.add_text("", 12, Color(0.6, 1.0, 0.7))
	panel.add_separator()
	panel.add_text("Comportamentos do agente vermelho:", 13)
	for b in SteeringBehaviors.Behavior.values():
		var behavior: int = b
		checks[behavior] = panel.add_check(SteeringBehaviors.BEHAVIOR_NAMES[behavior], false,
			func(on: bool) -> void: agent.steering.set_on(behavior, on))
	panel.add_separator()
	panel.add_text("Parâmetros:", 13)
	panel.add_slider("Velocidade máxima", 30, 320, 5, agent.max_speed, func(v): agent.max_speed = v)
	panel.add_slider("Força máxima", 50, 1200, 10, agent.max_force, func(v): agent.max_force = v)
	panel.add_slider("Massa", 0.2, 5.0, 0.1, agent.mass, func(v): agent.mass = v)
	panel.add_slider("Arrive: raio de travagem", 10, 300, 5, agent.steering.arrive_slowing_radius,
		func(v): agent.steering.arrive_slowing_radius = v)
	panel.add_slider("Flee: distância de pânico", 50, 600, 10, agent.steering.panic_distance,
		func(v): agent.steering.panic_distance = v)
	panel.add_slider("Wander: jitter", 0, 1000, 10, agent.steering.wander_jitter,
		func(v): agent.steering.wander_jitter = v)
	panel.add_slider("Wander: raio do círculo", 5, 100, 1, agent.steering.wander_radius,
		func(v): agent.steering.wander_radius = v)
	panel.add_slider("Peso Separation", 0, 5, 0.1, 1.5, func(v): _set_weight(SteeringBehaviors.Behavior.SEPARATION, v))
	panel.add_slider("Peso Alignment", 0, 5, 0.1, 0.6, func(v): _set_weight(SteeringBehaviors.Behavior.ALIGNMENT, v))
	panel.add_slider("Peso Cohesion", 0, 5, 0.1, 0.5, func(v): _set_weight(SteeringBehaviors.Behavior.COHESION, v))
	panel.add_slider("Peso Wall Avoidance", 0, 10, 0.1, 4.0, func(v): _set_weight(SteeringBehaviors.Behavior.WALL_AVOIDANCE, v))
	panel.add_slider("Peso Obstacle Avoidance", 0, 10, 0.1, 3.0, func(v): _set_weight(SteeringBehaviors.Behavior.OBSTACLE_AVOIDANCE, v))
