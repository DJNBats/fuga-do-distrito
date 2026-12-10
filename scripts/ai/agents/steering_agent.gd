class_name SteeringAgent
extends CharacterBody2D
## Agente base movido por Steering Behaviors.
##
## Separação de responsabilidades:
##   - DECISÃO (FSM / Behavior Tree / Squad) -> escolhe QUE comportamentos ligar;
##   - STEERING (SteeringBehaviors)          -> calcula a força;
##   - LOCOMOÇÃO (este script)               -> integra a física e move o corpo.
##
## As subclasses implementam _update_ai(delta) para tomar decisões.
## O nó raiz NÃO roda: a orientação é guardada em 'heading' e o desenho é
## feito em _draw(), para que etiquetas e overlays não rodem com o agente.

@export var max_speed: float = 120.0
@export var max_force: float = 420.0
@export var mass: float = 1.0
@export var radius: float = 12.0
## Rapidez com que a orientação acompanha a velocidade (suavização visual).
@export var turn_rate: float = 10.0
@export var body_color: Color = Color(0.85, 0.3, 0.3)

## Direção para onde o agente está virado (vetor unitário).
var heading: Vector2 = Vector2.RIGHT
## Multiplicador aplicado a max_speed (ex.: correr na perseguição, dificuldade).
var speed_multiplier: float = 1.0
## Quando verdadeiro, sem comportamentos ativos o agente trava suavemente.
var brake_when_idle: bool = true

var steering: SteeringBehaviors
var last_steering_force: Vector2 = Vector2.ZERO


func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	steering = SteeringBehaviors.new(self)
	add_to_group("agents")
	_setup_collision_shape()


func _physics_process(delta: float) -> void:
	_update_ai(delta)
	_apply_steering(delta)
	queue_redraw()


## Decisão — substituído pelas subclasses (FSM, BT, etc.).
func _update_ai(_delta: float) -> void:
	pass


func get_max_speed() -> float:
	return max_speed * speed_multiplier


## Integração de Euler: força -> aceleração -> velocidade -> posição.
func _apply_steering(delta: float) -> void:
	last_steering_force = steering.calculate(delta)
	if brake_when_idle and steering.is_idle():
		velocity = velocity.move_toward(Vector2.ZERO, max_force * delta)
	else:
		var acceleration := last_steering_force / mass
		velocity += acceleration * delta
		velocity = velocity.limit_length(get_max_speed())
	move_and_slide()
	if velocity.length_squared() > 9.0:
		var t := clampf(turn_rate * delta, 0.0, 1.0)
		heading = heading.slerp(velocity.normalized(), t).normalized()


## Roda a orientação para um ponto (usado quando o agente está parado a olhar).
func face_towards(point: Vector2, delta: float, rate: float = 6.0) -> void:
	var direction := (point - global_position).normalized()
	if direction != Vector2.ZERO:
		heading = heading.slerp(direction, clampf(rate * delta, 0.0, 1.0)).normalized()


## Cria um CollisionShape2D circular se a cena não tiver um.
func _setup_collision_shape() -> void:
	for child in get_children():
		if child is CollisionShape2D:
			return
	var shape := CircleShape2D.new()
	shape.radius = radius
	var collision := CollisionShape2D.new()
	collision.shape = shape
	add_child(collision)


# --------------------------------------------------------------------------
# Desenho (formas geométricas simples — sem assets externos)
# --------------------------------------------------------------------------

func _draw() -> void:
	_draw_debug_below()
	_draw_body()
	_draw_debug_above()


func _draw_body() -> void:
	draw_circle(Vector2.ZERO, radius, body_color)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 24, body_color.darkened(0.4), 2.0)
	var tip := heading * radius * 1.5
	var left := heading.rotated(2.4) * radius * 0.7
	var right := heading.rotated(-2.4) * radius * 0.7
	draw_colored_polygon(PackedVector2Array([tip, left, right]), Color.WHITE)


## Overlays por baixo do corpo (cones de visão, caminhos...). Subclasses estendem.
func _draw_debug_below() -> void:
	if DebugSettings.show_paths and steering != null \
			and steering.is_on(SteeringBehaviors.Behavior.FOLLOW_PATH) and not steering.path.is_empty():
		var points := PackedVector2Array([Vector2.ZERO])
		for p in steering.path.remaining_points():
			points.append(to_local(p))
		if points.size() >= 2:
			draw_polyline(points, Color(0.3, 0.8, 1.0, 0.6), 2.0)
		for p in steering.path.points:
			draw_circle(to_local(p), 3.0, Color(0.3, 0.8, 1.0, 0.8))


## Overlays por cima do corpo (vetores de steering).
func _draw_debug_above() -> void:
	if not DebugSettings.show_steering or steering == null:
		return
	draw_line(Vector2.ZERO, velocity * 0.4, Color.GREEN, 2.0)
	draw_line(Vector2.ZERO, last_steering_force * 0.15, Color.RED, 2.0)
	if steering.is_on(SteeringBehaviors.Behavior.WALL_AVOIDANCE):
		for f in steering.feelers:
			draw_line(Vector2.ZERO, to_local(f), Color(1, 1, 1, 0.35), 1.0)
	if steering.is_on(SteeringBehaviors.Behavior.WANDER):
		var circle_center := heading * steering.wander_distance
		draw_arc(circle_center, steering.wander_radius, 0.0, TAU, 24, Color(1, 1, 0, 0.4), 1.0)
		draw_circle(to_local(steering.wander_target_world), 3.0, Color.YELLOW)
	if steering.is_on(SteeringBehaviors.Behavior.OBSTACLE_AVOIDANCE):
		var side := heading.orthogonal() * radius
		var front := heading * steering.detection_box_length
		draw_polyline(PackedVector2Array([side, side + front, -side + front, -side, side]),
			Color(1, 0.5, 0, 0.4), 1.0)
