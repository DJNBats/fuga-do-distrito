class_name Perception
extends Node2D
## Perceção artificial de um NPC: VISÃO + AUDIÇÃO + MEMÓRIA + ALARMES.
##
## Deve ser filho de um SteeringAgent (usa 'heading' do pai como direção do olhar).
##
##  VISÃO  : o alvo é visto se (1) está dentro do alcance, (2) dentro do cone
##           (ângulo com 'heading' < metade do ângulo de visão) e (3) não há
##           paredes no meio (teste com RayCast2D).
##           Visto -> 'suspicion' sobe à taxa 1/tempo_de_reação. Ao chegar a 1 o
##           jogador fica DETETADO (dá ao jogador tempo para se esconder).
##  AUDIÇÃO: recebe EventBus.noise_emitted; ouve se a distância < raio do ruído
##           (raio reduzido a 50% se houver paredes no meio).
##  MEMÓRIA: guarda a última posição/velocidade conhecida e há quanto tempo.
##  ALARME : recebe EventBus.alarm_raised (eventos partilhados entre NPCs).

signal player_detected(position: Vector2)
signal player_lost(last_known_position: Vector2)
signal noise_heard(position: Vector2)
signal alarm_heard(position: Vector2)

## Se verdadeiro, alcance/ângulo/reação vêm do DifficultyManager.
@export var use_difficulty: bool = true
@export var vision_range: float = 260.0
@export var vision_angle_deg: float = 90.0
@export var reaction_time: float = 0.5
@export var hearing_multiplier: float = 1.0
@export var close_awareness_radius: float = 36.0  ## deteta mesmo pelas costas
@export var memory_duration: float = 10.0
@export var alarm_radius: float = 650.0
@export var wall_mask: int = 1

## Alvo observado. Se for null, usa o jogador registado no GameManager.
var target: Node2D = null

var can_see_target: bool = false
var suspicion: float = 0.0
var is_target_detected: bool = false
var last_known_position: Vector2 = Vector2.ZERO
var last_known_velocity: Vector2 = Vector2.ZERO
var time_since_seen: float = INF
var has_memory: bool = false

var heard_noise: bool = false
var noise_position: Vector2 = Vector2.ZERO
var alarm_active: bool = false
var alarm_position: Vector2 = Vector2.ZERO

var agent: SteeringAgent
var _ray: RayCast2D
var _cone_points: PackedVector2Array = PackedVector2Array()


func _ready() -> void:
	agent = get_parent() as SteeringAgent
	show_behind_parent = true
	_ray = RayCast2D.new()
	_ray.collision_mask = wall_mask
	_ray.enabled = false   # só é usado com force_raycast_update()
	add_child(_ray)
	EventBus.noise_emitted.connect(_on_noise_emitted)
	EventBus.alarm_raised.connect(_on_alarm_raised)


func _physics_process(delta: float) -> void:
	if agent == null:
		return
	if use_difficulty:
		vision_range = DifficultyManager.vision_range()
		vision_angle_deg = DifficultyManager.vision_angle_deg()
		reaction_time = DifficultyManager.reaction_time()
		hearing_multiplier = DifficultyManager.hearing_multiplier()
	_update_vision(delta)
	if DebugSettings.show_perception:
		_update_cone_points()
	queue_redraw()


func get_target() -> Node2D:
	if target != null and is_instance_valid(target):
		return target
	return GameManager.get_player()


# --------------------------------------------------------------------------
# Visão
# --------------------------------------------------------------------------

func _update_vision(delta: float) -> void:
	var observed := get_target()
	can_see_target = observed != null and can_see_point(observed.global_position, _visibility_of(observed))

	if can_see_target:
		suspicion = minf(1.0, suspicion + delta / maxf(reaction_time, 0.05))
		if suspicion >= 1.0:
			last_known_position = observed.global_position
			last_known_velocity = SteeringBehaviors._velocity_of(observed)
			time_since_seen = 0.0
			has_memory = true
			if not is_target_detected:
				is_target_detected = true
				player_detected.emit(last_known_position)
				EventBus.player_spotted.emit(agent, last_known_position)
	else:
		suspicion = maxf(0.0, suspicion - delta * 0.35)
		time_since_seen += delta
		if is_target_detected:
			is_target_detected = false
			player_lost.emit(last_known_position)
			EventBus.player_lost.emit(agent, last_known_position)
		if time_since_seen > memory_duration:
			has_memory = false


## Teste completo de visão para um ponto do mundo.
func can_see_point(point: Vector2, visibility: float = 1.0) -> bool:
	var to_point := point - agent.global_position
	var distance := to_point.length()
	var effective_range := vision_range * visibility
	if distance > effective_range:
		return false
	if distance > close_awareness_radius:
		var half_angle := deg_to_rad(vision_angle_deg) * 0.5
		if absf(agent.heading.angle_to(to_point)) > half_angle:
			return false
	return has_line_of_sight(point)


## Linha de visão com RayCast2D: verdadeiro se nenhuma parede bloqueia.
func has_line_of_sight(point: Vector2) -> bool:
	_ray.target_position = to_local(point)
	_ray.force_raycast_update()
	return not _ray.is_colliding()


## O jogador agachado é mais difícil de ver (propriedade 'visibility' opcional).
func _visibility_of(node: Node2D) -> float:
	var value = node.get("visibility")
	return value if value != null else 1.0


## Esquece o alvo (ex.: ao regressar ao posto depois de uma busca falhada).
func forget() -> void:
	has_memory = false
	suspicion = 0.0
	time_since_seen = INF


# --------------------------------------------------------------------------
# Audição e alarmes
# --------------------------------------------------------------------------

func _on_noise_emitted(at: Vector2, noise_radius: float, source: Node) -> void:
	if agent == null or source == agent:
		return
	var effective_radius := noise_radius * hearing_multiplier
	if not has_line_of_sight(at):
		effective_radius *= 0.5   # as paredes abafam o som
	if agent.global_position.distance_to(at) <= effective_radius:
		heard_noise = true
		noise_position = at
		noise_heard.emit(at)


func _on_alarm_raised(at: Vector2, source: Node) -> void:
	if agent == null or source == agent:
		return
	# O alarme (rádio) só chega aos NPCs dentro do alcance.
	if agent.global_position.distance_to(at) > alarm_radius:
		return
	alarm_active = true
	alarm_position = at
	alarm_heard.emit(at)


## Marca o ruído como "tratado" (a FSM chama depois de reagir).
func consume_noise() -> void:
	heard_noise = false


func consume_alarm() -> void:
	alarm_active = false


# --------------------------------------------------------------------------
# Desenho do cone de visão (recortado pelas paredes com raycasts)
# --------------------------------------------------------------------------

func _update_cone_points() -> void:
	var space := get_world_2d().direct_space_state
	var segments := 18
	var half := deg_to_rad(vision_angle_deg) * 0.5
	var base_angle := agent.heading.angle()
	_cone_points = PackedVector2Array([Vector2.ZERO])
	for i in range(segments + 1):
		var angle := base_angle - half + (2.0 * half) * float(i) / segments
		var end := agent.global_position + Vector2.from_angle(angle) * vision_range
		var query := PhysicsRayQueryParameters2D.create(agent.global_position, end, wall_mask)
		var hit := space.intersect_ray(query)
		var point: Vector2 = hit.position if not hit.is_empty() else end
		_cone_points.append(to_local(point))


func _draw() -> void:
	if not DebugSettings.show_perception or _cone_points.size() < 3:
		return
	var color := Color(0.3, 1.0, 0.4, 0.12)
	if is_target_detected:
		color = Color(1.0, 0.2, 0.2, 0.22)
	elif suspicion > 0.0:
		color = Color(1.0, 0.85, 0.2, 0.12 + 0.12 * suspicion)
	draw_colored_polygon(_cone_points, color)
	draw_arc(Vector2.ZERO, close_awareness_radius, 0.0, TAU, 24, Color(1, 1, 1, 0.12), 1.0)
	# Indicador de suspeita: barra por cima do NPC.
	if suspicion > 0.0 and not is_target_detected:
		draw_rect(Rect2(Vector2(-14, -30), Vector2(28 * suspicion, 4)), Color(1, 0.85, 0.2))
