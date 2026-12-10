class_name EnemyBase
extends SteeringAgent
## Base comum a todos os inimigos (Guarda FSM, Guarda Elite BT, membros do Esquadrão).
##
## Junta numa só classe as "ações" que a camada de decisão pode pedir:
##   move_to()            -> A* + Path Following (com recálculo quando o alvo muda)
##   chase()              -> Pursuit direto se houver linha de visão, senão A*
##   flee_from()          -> procura um ponto seguro longe da ameaça e vai para lá
##   attack_player()      -> dano por segundo em alcance curto
##   raise_alarm() / call_reinforcements()
## A decisão (FSM/BT) não precisa de saber COMO estas ações são feitas.

@export var max_health: float = 100.0
@export var attack_range: float = 30.0
@export var patrol_speed: float = 80.0
@export var chase_speed_multiplier: float = 1.45
## Fração de vida abaixo da qual o NPC foge.
@export var flee_health_ratio: float = 0.35

var health: float = 100.0
var perception: Perception
## Rota de patrulha (posições no mundo), definida pelo construtor do mapa.
var patrol_points: PackedVector2Array = PackedVector2Array()
## Posto inicial (para RETURN_TO_POST).
var post_position: Vector2 = Vector2.ZERO
## Texto mostrado por cima do NPC (estado da FSM / nó da BT).
var state_text: String = ""
var stun_time_left: float = 0.0
var reinforcements_cooldown: float = 0.0

var _path_goal: Vector2 = Vector2.INF
var _repath_timer: float = 0.0
var _label: Label


func _ready() -> void:
	super._ready()
	health = max_health
	max_speed = patrol_speed
	post_position = global_position
	collision_layer = 4   # camada 3 "npc"
	collision_mask = 1    # colide só com o mundo
	add_to_group("enemies")
	_setup_perception()
	_setup_label()
	_enable_default_avoidance()


func _physics_process(delta: float) -> void:
	_repath_timer -= delta
	reinforcements_cooldown = maxf(0.0, reinforcements_cooldown - delta)
	if stun_time_left > 0.0:
		stun_time_left -= delta
		steering.all_off()
		velocity = velocity.move_toward(Vector2.ZERO, max_force * delta)
		move_and_slide()
		queue_redraw()
		return
	super._physics_process(delta)


func _process(_delta: float) -> void:
	if _label != null:
		_label.visible = DebugSettings.show_state_labels
		_label.text = state_text


func _setup_perception() -> void:
	for child in get_children():
		if child is Perception:
			perception = child
			return
	perception = Perception.new()
	perception.name = "Perception"
	add_child(perception)


func _setup_label() -> void:
	_label = Label.new()
	_label.position = Vector2(-60, -48)
	_label.size = Vector2(120, 20)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 11)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 4)
	add_child(_label)


## Comportamentos de "segurança" que ficam sempre ligados.
func _enable_default_avoidance() -> void:
	steering.set_on(SteeringBehaviors.Behavior.WALL_AVOIDANCE)
	steering.set_on(SteeringBehaviors.Behavior.OBSTACLE_AVOIDANCE)
	steering.flock_group = &"enemies"
	steering.neighbor_radius = 40.0
	steering.set_on(SteeringBehaviors.Behavior.SEPARATION)


## Desliga os comportamentos de movimento mas mantém a evitação de obstáculos.
func clear_movement() -> void:
	steering.all_off()
	_enable_default_avoidance()
	_path_goal = Vector2.INF


func get_max_speed() -> float:
	return super.get_max_speed() * DifficultyManager.speed_multiplier()


func get_player() -> Node2D:
	return perception.get_target() if perception != null else GameManager.get_player()


# --------------------------------------------------------------------------
# Navegação (Pathfinding + Steering)
# --------------------------------------------------------------------------

## Vai até 'target' usando A*. Só recalcula se o alvo mudou (> 24 px) ou se
## passou o intervalo mínimo — evita recalcular o caminho todos os frames.
func move_to(target: Vector2, force_repath: bool = false) -> void:
	var goal_changed := _path_goal == Vector2.INF or _path_goal.distance_to(target) > 24.0
	if not force_repath and not goal_changed:
		return
	if not force_repath and _repath_timer > 0.0 and _path_goal != Vector2.INF:
		return
	_repath_timer = 0.4
	_path_goal = target
	steering.set_on(SteeringBehaviors.Behavior.SEEK, false)
	steering.set_on(SteeringBehaviors.Behavior.PURSUIT, false)
	var pathfinder := GameManager.get_pathfinder()
	if pathfinder == null:
		# Cena sem grelha (demo): vai em linha reta.
		steering.set_on(SteeringBehaviors.Behavior.FOLLOW_PATH, false)
		steering.set_on(SteeringBehaviors.Behavior.WALL_AVOIDANCE, true)
		steering.arrive_on(target)
		return
	var points := pathfinder.find_path(global_position, target)
	if points.is_empty():
		steering.set_on(SteeringBehaviors.Behavior.FOLLOW_PATH, false)
		steering.set_on(SteeringBehaviors.Behavior.WALL_AVOIDANCE, true)
		steering.arrive_on(target)
		return
	steering.set_on(SteeringBehaviors.Behavior.ARRIVE, false)
	# O caminho A* (suavizado com folga = raio do agente) já evita as paredes.
	# Com Wall Avoidance ligado, as antenas laterais tocariam nos dois lados das
	# portas de 1 célula e empurrariam o agente para trás (ficava preso à porta).
	steering.set_on(SteeringBehaviors.Behavior.WALL_AVOIDANCE, false)
	steering.follow_path_on(points, false)


func has_arrived(tolerance: float = 16.0) -> bool:
	if _path_goal == Vector2.INF:
		return true
	return global_position.distance_to(_path_goal) <= tolerance


## Perseguição: Pursuit direto quando vê o alvo; caso contrário A* até à última
## posição conhecida (o Pursuit puro ficaria preso nas paredes).
func chase(target: Node2D) -> void:
	if target == null:
		return
	if perception.has_line_of_sight(target.global_position) \
			and global_position.distance_to(target.global_position) < 220.0:
		steering.set_on(SteeringBehaviors.Behavior.FOLLOW_PATH, false)
		steering.set_on(SteeringBehaviors.Behavior.ARRIVE, false)
		steering.set_on(SteeringBehaviors.Behavior.WALL_AVOIDANCE, true)   # movimento livre
		steering.pursuit_on(target)
		_path_goal = Vector2.INF
	else:
		move_to(perception.last_known_position)


## Fuga: escolhe, entre vários pontos aleatórios, o mais longe da ameaça
## e vai para lá com A*; liga Evasion para reagir se a ameaça se aproximar.
func flee_from(threat: Node2D) -> void:
	var pathfinder := GameManager.get_pathfinder()
	var threat_pos := threat.global_position if threat != null else perception.last_known_position
	if threat != null:
		steering.evade_on(threat)
		steering.weights[SteeringBehaviors.Behavior.EVADE] = 0.6
	if pathfinder == null:
		steering.flee_on(threat_pos)
		return
	var best := post_position
	var best_distance := best.distance_to(threat_pos)
	for i in 12:
		var candidate := pathfinder.random_walkable_point_near(global_position, 320.0)
		var d := candidate.distance_to(threat_pos)
		if d > best_distance:
			best = candidate
			best_distance = d
	move_to(best, true)


# --------------------------------------------------------------------------
# Combate / vida
# --------------------------------------------------------------------------

func can_attack(target: Node2D) -> bool:
	return target != null and global_position.distance_to(target.global_position) <= attack_range + 14.0


func attack_player(target: Node2D, delta: float) -> void:
	if target != null and target.has_method("take_damage"):
		target.take_damage(DifficultyManager.damage_per_second() * delta)


func take_damage(amount: float, stun_seconds: float = 1.2) -> void:
	health = maxf(0.0, health - amount)
	stun_time_left = stun_seconds
	EventBus.npc_damaged.emit(self, health, max_health)
	NoiseSystem.emit_noise(self, global_position, 160.0)


func heal(amount: float) -> void:
	health = minf(max_health, health + amount)


func is_badly_hurt() -> bool:
	return health <= max_health * flee_health_ratio


func health_ratio() -> float:
	return health / max_health


# --------------------------------------------------------------------------
# Comunicação entre NPCs
# --------------------------------------------------------------------------

func raise_alarm(at: Vector2) -> void:
	EventBus.alarm_raised.emit(at, self)
	NoiseSystem.emit_noise(self, global_position, 260.0)


func call_reinforcements(at: Vector2) -> void:
	reinforcements_cooldown = 25.0
	EventBus.reinforcements_requested.emit(at, self)


## Verdadeiro se este NPC está ativamente a perseguir/atacar o jogador
## (usado pelo Elite para decidir flanquear). Subclasses substituem.
func is_engaging_player() -> bool:
	return false


func allies_nearby(within: float = 300.0) -> int:
	var count := 0
	for other in get_tree().get_nodes_in_group("enemies"):
		if other != self and global_position.distance_to(other.global_position) <= within:
			count += 1
	return count


# --------------------------------------------------------------------------
# Desenho extra: barra de vida e ícone de estado
# --------------------------------------------------------------------------

func _draw_debug_above() -> void:
	super._draw_debug_above()
	if health < max_health:
		var w := 28.0
		draw_rect(Rect2(Vector2(-w * 0.5, radius + 6), Vector2(w, 4)), Color(0.2, 0.0, 0.0))
		draw_rect(Rect2(Vector2(-w * 0.5, radius + 6), Vector2(w * health_ratio(), 4)), Color(0.2, 0.9, 0.3))
	if stun_time_left > 0.0:
		draw_arc(Vector2.ZERO, radius + 4, 0.0, TAU, 16, Color(0.4, 0.7, 1.0), 2.0)
