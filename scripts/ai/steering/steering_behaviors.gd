class_name SteeringBehaviors
extends RefCounted
## Steering Behaviors (Craig Reynolds, 1999; implementação inspirada em
## Mat Buckland, "Programming Game AI by Example").
##
## Cada comportamento devolve uma FORÇA (Vector2). O agente soma as forças dos
## comportamentos ativos e integra:   aceleração = força / massa
##                                    velocidade += aceleração * dt
##
## Combinação: "soma ponderada truncada com prioridades" — os comportamentos
## são avaliados por ordem de prioridade (evitar paredes primeiro, vaguear por
## último) e somados até se esgotar a força máxima do agente. Assim um agente
## nunca "atravessa" uma parede só porque o Seek é forte.
##
## Uso típico (numa FSM ou Behavior Tree):
##     steering.seek_on(destino)
##     steering.set_on(SteeringBehaviors.Behavior.WALL_AVOIDANCE)
##     steering.weights[SteeringBehaviors.Behavior.SEPARATION] = 2.0
##     steering.all_off()

enum Behavior {
	SEEK,
	FLEE,
	ARRIVE,
	PURSUIT,
	EVADE,
	WANDER,
	OBSTACLE_AVOIDANCE,
	WALL_AVOIDANCE,
	FOLLOW_PATH,
	OFFSET_PURSUIT,
	SEPARATION,
	ALIGNMENT,
	COHESION,
}

## Nomes legíveis (para UI das cenas de demonstração e etiquetas de debug).
const BEHAVIOR_NAMES := {
	Behavior.SEEK: "Seek",
	Behavior.FLEE: "Flee",
	Behavior.ARRIVE: "Arrive",
	Behavior.PURSUIT: "Pursuit",
	Behavior.EVADE: "Evasion",
	Behavior.WANDER: "Wander",
	Behavior.OBSTACLE_AVOIDANCE: "Obstacle Avoidance",
	Behavior.WALL_AVOIDANCE: "Wall Avoidance",
	Behavior.FOLLOW_PATH: "Path Following",
	Behavior.OFFSET_PURSUIT: "Offset Pursuit",
	Behavior.SEPARATION: "Separation",
	Behavior.ALIGNMENT: "Alignment",
	Behavior.COHESION: "Cohesion",
}

## Ordem de prioridade usada em calculate().
const PRIORITY := [
	Behavior.WALL_AVOIDANCE,
	Behavior.OBSTACLE_AVOIDANCE,
	Behavior.EVADE,
	Behavior.FLEE,
	Behavior.SEPARATION,
	Behavior.ALIGNMENT,
	Behavior.COHESION,
	Behavior.SEEK,
	Behavior.ARRIVE,
	Behavior.PURSUIT,
	Behavior.OFFSET_PURSUIT,
	Behavior.FOLLOW_PATH,
	Behavior.WANDER,
]

# --------------------------------------------------------------------------
# Estado / parâmetros (todos ajustáveis em runtime)
# --------------------------------------------------------------------------

var agent: SteeringAgent

## Comportamentos ativos (Behavior -> bool) e respetivos pesos (Behavior -> float).
var enabled: Dictionary = {}
var weights: Dictionary = {
	Behavior.SEEK: 1.0,
	Behavior.FLEE: 1.0,
	Behavior.ARRIVE: 1.0,
	Behavior.PURSUIT: 1.0,
	Behavior.EVADE: 1.0,
	Behavior.WANDER: 1.0,
	Behavior.OBSTACLE_AVOIDANCE: 3.0,
	Behavior.WALL_AVOIDANCE: 4.0,
	Behavior.FOLLOW_PATH: 1.0,
	Behavior.OFFSET_PURSUIT: 1.0,
	Behavior.SEPARATION: 1.5,
	Behavior.ALIGNMENT: 0.6,
	Behavior.COHESION: 0.5,
}

## Última força calculada por cada comportamento (para debug / UI).
var debug_forces: Dictionary = {}

# Alvos
var target_position: Vector2 = Vector2.ZERO   ## Seek / Arrive
var flee_position: Vector2 = Vector2.ZERO     ## Flee
var pursuit_target: Node2D = null             ## Pursuit
var evade_target: Node2D = null               ## Evasion
var leader: Node2D = null                     ## Offset Pursuit
var leader_offset: Vector2 = Vector2(-40, 0)  ## no espaço local do líder (x = frente)
var path: SteeringPath = SteeringPath.new()   ## Path Following

# Parâmetros
var panic_distance: float = 220.0         ## Flee só atua dentro desta distância
var evade_threat_range: float = 260.0     ## Evasion só atua dentro desta distância
var arrive_slowing_radius: float = 90.0   ## Arrive começa a travar dentro deste raio
var waypoint_seek_distance: float = 18.0  ## distância para considerar waypoint atingido

var wander_radius: float = 30.0
var wander_distance: float = 60.0
var wander_jitter: float = 320.0          ## deslocamento aleatório por segundo

var min_detection_box_length: float = 50.0  ## Obstacle Avoidance
var obstacle_group: StringName = &"obstacles"
var braking_weight: float = 0.2

var feeler_length: float = 55.0           ## Wall Avoidance
var wall_collision_mask: int = 1

var flock_group: StringName = &"agents"   ## grupo onde procurar vizinhos
var neighbor_radius: float = 90.0
var separation_strength: float = 1500.0
var neighbors: Array[Node2D] = []

# Dados internos de debug
var wander_target_world: Vector2 = Vector2.ZERO
var feelers: PackedVector2Array = PackedVector2Array()
var detection_box_length: float = 0.0

var _wander_target: Vector2 = Vector2.ZERO
var _steering_force: Vector2 = Vector2.ZERO


func _init(owner_agent: SteeringAgent) -> void:
	agent = owner_agent
	for behavior in Behavior.values():
		enabled[behavior] = false
		debug_forces[behavior] = Vector2.ZERO
	var angle := randf() * TAU
	_wander_target = Vector2(cos(angle), sin(angle)) * wander_radius


# --------------------------------------------------------------------------
# Ativar / desativar
# --------------------------------------------------------------------------

func set_on(behavior: int, on: bool = true) -> void:
	enabled[behavior] = on


func is_on(behavior: int) -> bool:
	return enabled.get(behavior, false)


func all_off() -> void:
	for behavior in enabled.keys():
		enabled[behavior] = false


func is_idle() -> bool:
	for behavior in enabled.keys():
		if enabled[behavior]:
			return false
	return true


func seek_on(target: Vector2) -> void:
	target_position = target
	set_on(Behavior.SEEK)


func arrive_on(target: Vector2) -> void:
	target_position = target
	set_on(Behavior.ARRIVE)


func flee_on(from: Vector2) -> void:
	flee_position = from
	set_on(Behavior.FLEE)


func pursuit_on(target: Node2D) -> void:
	pursuit_target = target
	set_on(Behavior.PURSUIT)


func evade_on(threat: Node2D) -> void:
	evade_target = threat
	set_on(Behavior.EVADE)


func offset_pursuit_on(new_leader: Node2D, offset: Vector2) -> void:
	leader = new_leader
	leader_offset = offset
	set_on(Behavior.OFFSET_PURSUIT)


func follow_path_on(points: PackedVector2Array, looped: bool = false) -> void:
	path.set_points(points, looped)
	set_on(Behavior.FOLLOW_PATH)


func flocking_on(group: StringName) -> void:
	flock_group = group
	set_on(Behavior.SEPARATION)
	set_on(Behavior.ALIGNMENT)
	set_on(Behavior.COHESION)


# --------------------------------------------------------------------------
# Combinação de forças
# --------------------------------------------------------------------------

func calculate(delta: float) -> Vector2:
	_steering_force = Vector2.ZERO
	if is_on(Behavior.SEPARATION) or is_on(Behavior.ALIGNMENT) or is_on(Behavior.COHESION):
		_update_neighbors()

	for behavior in PRIORITY:
		if not is_on(behavior):
			debug_forces[behavior] = Vector2.ZERO
			continue
		var force: Vector2 = _compute(behavior, delta) * float(weights[behavior])
		debug_forces[behavior] = force
		if not _accumulate(force):
			break
	return _steering_force


## Soma 'force' à força total sem ultrapassar agent.max_force.
## Devolve false quando já não há "orçamento" de força.
func _accumulate(force: Vector2) -> bool:
	var remaining := agent.max_force - _steering_force.length()
	if remaining <= 0.0:
		return false
	if force.length() < remaining:
		_steering_force += force
	else:
		_steering_force += force.normalized() * remaining
	return true


func _compute(behavior: int, delta: float) -> Vector2:
	match behavior:
		Behavior.SEEK:
			return seek(target_position)
		Behavior.FLEE:
			return flee(flee_position)
		Behavior.ARRIVE:
			return arrive(target_position)
		Behavior.PURSUIT:
			return pursuit(pursuit_target) if _valid(pursuit_target) else Vector2.ZERO
		Behavior.EVADE:
			return evade(evade_target) if _valid(evade_target) else Vector2.ZERO
		Behavior.WANDER:
			return wander(delta)
		Behavior.OBSTACLE_AVOIDANCE:
			return obstacle_avoidance()
		Behavior.WALL_AVOIDANCE:
			return wall_avoidance()
		Behavior.FOLLOW_PATH:
			return follow_path()
		Behavior.OFFSET_PURSUIT:
			return offset_pursuit(leader, leader_offset) if _valid(leader) else Vector2.ZERO
		Behavior.SEPARATION:
			return separation()
		Behavior.ALIGNMENT:
			return alignment()
		Behavior.COHESION:
			return cohesion()
	return Vector2.ZERO


# --------------------------------------------------------------------------
# Comportamentos individuais
# --------------------------------------------------------------------------

## SEEK — dirige-se ao alvo à velocidade máxima.
## desejada = normalizar(alvo - posição) * vel_max ; força = desejada - velocidade
func seek(target: Vector2) -> Vector2:
	var desired := (target - agent.global_position).normalized() * agent.get_max_speed()
	return desired - agent.velocity


## FLEE — afasta-se do ponto, mas só se estiver dentro da "distância de pânico".
func flee(from: Vector2) -> Vector2:
	if agent.global_position.distance_squared_to(from) > panic_distance * panic_distance:
		return Vector2.ZERO
	return _flee_raw(from)


func _flee_raw(from: Vector2) -> Vector2:
	var desired := (agent.global_position - from).normalized() * agent.get_max_speed()
	return desired - agent.velocity


## ARRIVE — como Seek, mas desacelera dentro de arrive_slowing_radius e pára no alvo.
func arrive(target: Vector2) -> Vector2:
	var to_target := target - agent.global_position
	var distance := to_target.length()
	if distance < 2.0:
		return -agent.velocity / maxf(agent.get_physics_process_delta_time(), 0.001) * 0.1
	var speed := agent.get_max_speed()
	if distance < arrive_slowing_radius:
		speed *= distance / arrive_slowing_radius
	var desired := to_target / distance * speed
	return desired - agent.velocity


## PURSUIT — prevê a posição futura do alvo e faz Seek para lá.
## tempo_previsão = distância / (vel_max + velocidade_do_alvo)
func pursuit(evader: Node2D) -> Vector2:
	var to_evader := evader.global_position - agent.global_position
	var evader_velocity := _velocity_of(evader)
	# Se o alvo está à frente e vem na nossa direção, basta ir direto a ele.
	var relative_heading := agent.heading.dot(evader_velocity.normalized())
	if to_evader.dot(agent.heading) > 0.0 and relative_heading < -0.95:
		return seek(evader.global_position)
	var look_ahead := to_evader.length() / (agent.get_max_speed() + evader_velocity.length())
	return seek(evader.global_position + evader_velocity * look_ahead)


## EVASION — prevê a posição futura do perseguidor e foge dela.
func evade(pursuer: Node2D) -> Vector2:
	var to_pursuer := pursuer.global_position - agent.global_position
	if to_pursuer.length_squared() > evade_threat_range * evade_threat_range:
		return Vector2.ZERO
	var pursuer_velocity := _velocity_of(pursuer)
	var look_ahead := to_pursuer.length() / (agent.get_max_speed() + pursuer_velocity.length())
	return _flee_raw(pursuer.global_position + pursuer_velocity * look_ahead)


## WANDER — um ponto move-se aleatoriamente sobre um círculo projetado à frente
## do agente; o agente persegue esse ponto. Resultado: passeio suave e natural.
func wander(delta: float) -> Vector2:
	var jitter := wander_jitter * delta
	_wander_target += Vector2(randf_range(-1.0, 1.0) * jitter, randf_range(-1.0, 1.0) * jitter)
	_wander_target = _wander_target.normalized() * wander_radius
	var target_local := _wander_target + Vector2(wander_distance, 0.0)
	wander_target_world = agent.global_position + target_local.rotated(agent.heading.angle())
	return (wander_target_world - agent.global_position).normalized() * agent.max_force * 0.5


## OBSTACLE AVOIDANCE — "caixa de deteção" à frente do agente (comprimento
## proporcional à velocidade). O obstáculo mais próximo que interseta a caixa
## gera uma força lateral (para o lado oposto) e uma força de travagem.
## Obstáculos: nós no grupo "obstacles" com propriedade 'radius'.
func obstacle_avoidance() -> Vector2:
	detection_box_length = min_detection_box_length \
		+ (agent.velocity.length() / agent.get_max_speed()) * min_detection_box_length
	var heading_angle := agent.heading.angle()
	var closest_hit := INF
	var closest_local := Vector2.ZERO
	var closest_radius := 0.0

	for obstacle in agent.get_tree().get_nodes_in_group(obstacle_group):
		if obstacle == agent or not (obstacle is Node2D):
			continue
		var obstacle_radius: float = obstacle.get("radius") if obstacle.get("radius") != null else 16.0
		var to_obstacle: Vector2 = obstacle.global_position - agent.global_position
		if to_obstacle.length() > detection_box_length + obstacle_radius:
			continue
		# Coordenadas locais: x = para a frente, y = para o lado.
		var local := to_obstacle.rotated(-heading_angle)
		if local.x < 0.0:
			continue  # está atrás
		var expanded := obstacle_radius + agent.radius
		if absf(local.y) >= expanded:
			continue  # não interseta a caixa
		# Interseção círculo/linha: x = cx ± sqrt(r² - cy²)
		var sqrt_part := sqrt(expanded * expanded - local.y * local.y)
		var intersection := local.x - sqrt_part
		if intersection <= 0.0:
			intersection = local.x + sqrt_part
		if intersection < closest_hit:
			closest_hit = intersection
			closest_local = local
			closest_radius = expanded

	if closest_hit == INF:
		return Vector2.ZERO

	# Quanto mais perto, mais forte.
	var multiplier := 1.0 + (detection_box_length - closest_local.x) / detection_box_length
	var side_sign := -signf(closest_local.y) if closest_local.y != 0.0 else 1.0
	var force_local := Vector2(
		(closest_radius - closest_local.x) * braking_weight,
		side_sign * (closest_radius - absf(closest_local.y)) * multiplier)
	return force_local.rotated(heading_angle) * 4.0


## WALL AVOIDANCE — três "antenas" (feelers) lançadas com raycasts. Se uma
## antena atravessa uma parede, aplica-se uma força na direção da normal da
## parede, proporcional à penetração.
func wall_avoidance() -> Vector2:
	_create_feelers()
	var space := agent.get_world_2d().direct_space_state
	var closest_distance := INF
	var force := Vector2.ZERO
	for feeler_end in feelers:
		var query := PhysicsRayQueryParameters2D.create(agent.global_position, feeler_end, wall_collision_mask)
		query.exclude = [agent.get_rid()]
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			continue
		var distance := agent.global_position.distance_to(hit.position)
		if distance < closest_distance:
			closest_distance = distance
			var overshoot: Vector2 = feeler_end - hit.position
			force = hit.normal * overshoot.length() * 6.0
	return force


func _create_feelers() -> void:
	var origin := agent.global_position
	var h := agent.heading
	feelers = PackedVector2Array([
		origin + h * feeler_length,
		origin + h.rotated(deg_to_rad(40)) * feeler_length * 0.7,
		origin + h.rotated(deg_to_rad(-40)) * feeler_length * 0.7,
	])


## PATH FOLLOWING — Seek para o waypoint atual; quando chega perto avança para o
## seguinte. No último waypoint (caminho sem loop) usa Arrive para parar suavemente.
func follow_path() -> Vector2:
	if path.is_empty():
		return Vector2.ZERO
	if agent.global_position.distance_squared_to(path.current_waypoint()) \
			< waypoint_seek_distance * waypoint_seek_distance:
		path.advance()
	if path.is_last_waypoint():
		return arrive(path.current_waypoint())
	return seek(path.current_waypoint())


## OFFSET PURSUIT — mantém uma posição relativa ao líder (formação).
## O offset está no espaço local do líder: (-40, 30) = 40 px atrás, 30 px à direita.
func offset_pursuit(the_leader: Node2D, offset: Vector2) -> Vector2:
	var leader_heading := _heading_of(the_leader)
	var world_offset := the_leader.global_position + offset.rotated(leader_heading.angle())
	var to_offset := world_offset - agent.global_position
	var leader_velocity := _velocity_of(the_leader)
	var look_ahead := to_offset.length() / (agent.get_max_speed() + leader_velocity.length())
	return arrive(world_offset + leader_velocity * look_ahead)


## SEPARATION — afasta-se dos vizinhos (força inversamente proporcional à distância).
func separation() -> Vector2:
	var force := Vector2.ZERO
	for neighbor in neighbors:
		var to_agent := agent.global_position - neighbor.global_position
		var distance := to_agent.length()
		if distance > 0.01:
			force += to_agent.normalized() * (separation_strength / distance)
	return force


## ALIGNMENT — tenta alinhar a sua direção com a direção média dos vizinhos.
func alignment() -> Vector2:
	if neighbors.is_empty():
		return Vector2.ZERO
	var average_heading := Vector2.ZERO
	for neighbor in neighbors:
		average_heading += _heading_of(neighbor)
	average_heading = (average_heading / neighbors.size()).normalized()
	return average_heading * agent.get_max_speed() - agent.velocity


## COHESION — dirige-se ao centro de massa dos vizinhos.
func cohesion() -> Vector2:
	if neighbors.is_empty():
		return Vector2.ZERO
	var center := Vector2.ZERO
	for neighbor in neighbors:
		center += neighbor.global_position
	center /= neighbors.size()
	return seek(center) * 0.5


func _update_neighbors() -> void:
	neighbors.clear()
	var radius_sq := neighbor_radius * neighbor_radius
	for other in agent.get_tree().get_nodes_in_group(flock_group):
		if other == agent or not (other is Node2D):
			continue
		if agent.global_position.distance_squared_to(other.global_position) < radius_sq:
			neighbors.append(other)


# --------------------------------------------------------------------------
# Utilitários
# --------------------------------------------------------------------------

func _valid(node: Node2D) -> bool:
	return node != null and is_instance_valid(node)


static func _velocity_of(node: Node2D) -> Vector2:
	if "velocity" in node:
		return node.velocity
	return Vector2.ZERO


static func _heading_of(node: Node2D) -> Vector2:
	if "heading" in node:
		return node.heading
	var v := _velocity_of(node)
	if v.length_squared() > 1.0:
		return v.normalized()
	return Vector2.RIGHT.rotated(node.rotation)
