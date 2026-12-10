class_name Squad
extends Node2D
## Esquadrão de Reforço — COMPORTAMENTO DE GRUPO e coordenação multiagente.
##
## Um líder + N seguidores. O Squad é o "cérebro" do grupo (FSM de grupo):
##
##   IDLE ──(pedido de reforços)──> DEPLOY ──(alguém vê o jogador)──> ENGAGE
##     ^                              │                                 │
##     │                        (líder chegou)              (4 s sem contacto)
##     │                              v                                 v
##   RETURN <──(fim do tempo)────── SEARCH <────────────────────────────┘
##
## Algoritmos usados:
##   - Leader Following / Offset Pursuit: seguidores mantêm formação em V
##     (offset no espaço local do líder);
##   - Flocking (Separation + Alignment + Cohesion) durante a busca em grupo;
##   - A* para o líder (e para seguidores que ficam para trás de uma parede);
##   - Perceção PARTILHADA: se um membro vê o jogador, todos sabem onde ele está.

enum SquadState { IDLE, DEPLOY, ENGAGE, SEARCH, RETURN }

const STATE_NAMES := {
	SquadState.IDLE: "IDLE",
	SquadState.DEPLOY: "DEPLOY",
	SquadState.ENGAGE: "ENGAGE",
	SquadState.SEARCH: "SEARCH",
	SquadState.RETURN: "RETURN",
}

## load() em vez de preload() para evitar dependência cíclica Squad <-> SquadMember.
const MEMBER_SCENE_PATH := "res://scenes/enemies/squad_member.tscn"

@export var follower_count: int = 3
## Formação em V (x negativo = atrás do líder, y = lado).
@export var formation_offsets: Array[Vector2] = [
	Vector2(-36, -30), Vector2(-36, 30), Vector2(-72, 0), Vector2(-72, -60), Vector2(-72, 60)]
@export var respond_to_reinforcements: bool = true
@export var search_duration: float = 12.0
@export var search_radius: float = 150.0

const FOLLOWER_SPEED_BONUS := 1.35

var state: SquadState = SquadState.IDLE
var leader: SquadMember
var members: Array[SquadMember] = []
var home_position: Vector2
var target_position: Vector2
var shared_last_known: Vector2 = Vector2.INF

var _state_time: float = 0.0
var _time_since_contact: float = INF
var _flock_group: StringName


func _ready() -> void:
	home_position = global_position
	target_position = global_position
	_flock_group = StringName("squad_%d" % get_instance_id())
	_spawn_members()
	if respond_to_reinforcements:
		EventBus.reinforcements_requested.connect(_on_reinforcements_requested)


func _spawn_members() -> void:
	var member_scene: PackedScene = load(MEMBER_SCENE_PATH)
	for i in follower_count + 1:
		var member: SquadMember = member_scene.instantiate()
		member.squad = self
		member.is_leader = i == 0
		if i > 0:
			member.formation_offset = formation_offsets[(i - 1) % formation_offsets.size()]
		member.position = member.formation_offset
		add_child(member)
		member.add_to_group(_flock_group)
		members.append(member)
	leader = members[0]


## Ordem externa (pedido de reforços de um guarda, ou da cena de demo).
func deploy_to(position_to_secure: Vector2) -> void:
	target_position = position_to_secure
	if state != SquadState.ENGAGE:
		_set_state(SquadState.DEPLOY)


func _on_reinforcements_requested(at: Vector2, _requester: Node) -> void:
	deploy_to(at)


func get_state_name() -> String:
	return STATE_NAMES[state]


# --------------------------------------------------------------------------
# Decisão de grupo (uma vez por frame; o pai é processado antes dos filhos)
# --------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_state_time += delta
	_time_since_contact += delta
	var someone_sees := _share_perception()

	match state:
		SquadState.DEPLOY:
			if someone_sees:
				_set_state(SquadState.ENGAGE)
			# Mede a distância ao destino do GRUPO (não usar has_arrived(): logo após
			# a mudança de estado o líder ainda não tem caminho e devolveria true).
			# Timeout para o caso de o destino ser inalcançável.
			elif leader.global_position.distance_to(target_position) < 40.0 or _state_time > 30.0:
				_set_state(SquadState.SEARCH)
		SquadState.ENGAGE:
			if _time_since_contact > 4.0:
				target_position = shared_last_known
				_set_state(SquadState.SEARCH)
		SquadState.SEARCH:
			if someone_sees:
				_set_state(SquadState.ENGAGE)
			elif _state_time > search_duration:
				_set_state(SquadState.RETURN)
		SquadState.RETURN:
			if someone_sees:
				_set_state(SquadState.ENGAGE)
			elif leader.global_position.distance_to(home_position) < 30.0 or _state_time > 40.0:
				_set_state(SquadState.IDLE)
	queue_redraw()


## Perceção partilhada: devolve true se algum membro vê o jogador e atualiza a
## última posição conhecida comum a todo o grupo.
func _share_perception() -> bool:
	var sees := false
	for member in members:
		if member.perception.is_target_detected:
			sees = true
			shared_last_known = member.perception.last_known_position
			_time_since_contact = 0.0
	if sees:
		for member in members:
			member.perception.last_known_position = shared_last_known
			member.perception.has_memory = true
	return sees


func _set_state(new_state: SquadState) -> void:
	state = new_state
	_state_time = 0.0


# --------------------------------------------------------------------------
# Execução por membro (chamado por SquadMember._update_ai)
# --------------------------------------------------------------------------

func update_member(m: SquadMember, delta: float) -> void:
	if m.is_badly_hurt() or m.get_meta("fleeing", false):
		_member_flee(m, delta)
		return
	# Ao mudar de estado de grupo, cada membro limpa o seu steering.
	if m.get_meta("squad_state", -1) != state:
		m.set_meta("squad_state", state)
		m.clear_movement()
		m.engaging = false
		m.speed_multiplier = 1.0


	# Só o líder mostra o estado do grupo (evita etiquetas sobrepostas).
	m.state_text = ("ESQUADRÃO: %s" % STATE_NAMES[state]) if m.is_leader else ""

	# Leader following: os seguidores precisam de ser um pouco MAIS RÁPIDOS do
	# que o líder; caso contrário, quando ficam para trás (curvas, portas)
	# nunca recuperam o seu lugar na formação.
	if state != SquadState.ENGAGE:
		var leader_speed := 1.2 if state == SquadState.DEPLOY else 1.0
		m.speed_multiplier = leader_speed if m.is_leader else leader_speed * FOLLOWER_SPEED_BONUS

	match state:
		SquadState.IDLE:
			if m.is_leader:
				if not m.has_arrived(12.0):
					m.move_to(home_position)
			else:
				_keep_formation(m, false)
		SquadState.DEPLOY:
			if m.is_leader:
				m.move_to(target_position)
			else:
				_keep_formation(m, false)
		SquadState.ENGAGE:
			_engage(m, delta)
		SquadState.SEARCH:
			if m.is_leader:
				if m.has_arrived(24.0):
					var pathfinder := GameManager.get_pathfinder()
					var point := target_position + Vector2(randf_range(-1, 1), randf_range(-1, 1)) * search_radius
					if pathfinder != null:
						point = pathfinder.random_walkable_point_near(target_position, search_radius)
					m.move_to(point, true)
			else:
				_keep_formation(m, true)
		SquadState.RETURN:
			if m.is_leader:
				m.move_to(home_position)
			else:
				_keep_formation(m, false)


## Formação: Offset Pursuit em relação ao líder. Se o seguidor ficou longe ou
## sem linha de visão (parede no meio), usa A* para alcançar o seu lugar.
## Com 'flocking' ativo junta Separation + Alignment + Cohesion (grupo mais solto).
func _keep_formation(m: SquadMember, flocking: bool) -> void:
	var slot := leader.global_position + m.formation_offset.rotated(leader.heading.angle())
	var far := m.global_position.distance_to(slot) > 110.0
	if far or not m.perception.has_line_of_sight(leader.global_position):
		m.steering.set_on(SteeringBehaviors.Behavior.OFFSET_PURSUIT, false)
		m.move_to(slot)
		return
	m.steering.set_on(SteeringBehaviors.Behavior.FOLLOW_PATH, false)
	m.steering.set_on(SteeringBehaviors.Behavior.ARRIVE, false)
	m.steering.set_on(SteeringBehaviors.Behavior.WALL_AVOIDANCE, true)   # sem caminho A*
	m.steering.offset_pursuit_on(leader, m.formation_offset)
	if flocking:
		m.steering.flocking_on(_flock_group)
		m.steering.neighbor_radius = 80.0
		m.steering.weights[SteeringBehaviors.Behavior.OFFSET_PURSUIT] = 0.6
	else:
		m.steering.weights[SteeringBehaviors.Behavior.OFFSET_PURSUIT] = 1.0


func _engage(m: SquadMember, delta: float) -> void:
	m.engaging = true
	m.speed_multiplier = m.chase_speed_multiplier
	var player := m.get_player()
	if player == null:
		return
	if m.can_attack(player):
		m.clear_movement()
		m.face_towards(player.global_position, delta, 12.0)
		m.attack_player(player, delta)
	elif m.perception.is_target_detected:
		m.chase(player)
	elif shared_last_known != Vector2.INF:
		m.move_to(shared_last_known)


func _member_flee(m: SquadMember, delta: float) -> void:
	var player := m.get_player()
	if not m.get_meta("fleeing", false):
		m.set_meta("fleeing", true)
		m.clear_movement()
		m.speed_multiplier = 1.3
		m.engaging = false
		m.flee_from(player)
	m.state_text = "FLEE"
	if player == null or m.global_position.distance_to(player.global_position) > 220.0:
		m.heal(7.0 * delta)
	if m.health_ratio() >= 0.7:
		m.set_meta("fleeing", false)
		m.set_meta("squad_state", -1)


# --------------------------------------------------------------------------
# Debug: base e destino do esquadrão
# --------------------------------------------------------------------------

func _draw() -> void:
	if not DebugSettings.show_paths:
		return
	draw_arc(to_local(home_position), 20.0, 0.0, TAU, 24, Color(1, 0.6, 0.2, 0.5), 2.0)
	if state != SquadState.IDLE and leader != null:
		draw_line(to_local(leader.global_position), to_local(target_position), Color(1, 0.6, 0.2, 0.35), 1.0)
		draw_circle(to_local(target_position), 5.0, Color(1, 0.6, 0.2, 0.7))
