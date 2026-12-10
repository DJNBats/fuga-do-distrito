class_name EliteGuard
extends EnemyBase
## Guarda Elite — decisão por BEHAVIOR TREE.
##
## Árvore (Selector reativo na raiz = prioridades, de cima para baixo):
##
##  ? Raiz
##  ├─ → Sobreviver:        [Ferido?] -> Fugir e recuperar
##  ├─ → Pedir reforços:    [Detetado?] [Aliados perto?] -> Cooldown(25s) -> Rádio
##  ├─ → Combater:          [Detetado?] -> ? Tática
##  │                                       ├─ → [Em alcance?] -> Atacar
##  │                                       ├─ → [Aliado já persegue?] -> Flanquear
##  │                                       └─ Perseguir (Pursuit)
##  ├─ → Caçar pela memória: [Lembra-se?] -> Ir à última posição conhecida
##  ├─ → Investigar ruído:   [Ouviu ruído/alarme?] -> Investigar
##  └─ Patrulhar
##
## Vantagem face à FSM: acrescentar um comportamento novo é inserir um ramo
## na posição de prioridade certa, sem reescrever transições.


var tree: BehaviorTree

var _mode: String = ""
var _fleeing: bool = false
var _flee_replan: float = 0.0
var _radio_time: float = 0.0
var _look_time: float = 0.0
var _patrol_index: int = 0
var _investigate_target: Vector2 = Vector2.INF
var _investigate_dirty: bool = false


func _ready() -> void:
	super._ready()
	_build_tree()


func _update_ai(delta: float) -> void:
	tree.tick(delta)
	state_text = "[BT] " + str(tree.blackboard.get("current_action", ""))


func is_engaging_player() -> bool:
	return _mode in ["chase", "attack", "flank"]


# --------------------------------------------------------------------------
# Construção da árvore
# --------------------------------------------------------------------------

func _build_tree() -> void:
	var root := BTSelector.new("Raiz (prioridades)", [
		BTSequence.new("Sobreviver", [
			BTCondition.new("Ferido? (<35%, até 70%)", _should_flee),
			BTAction.new("Fugir e recuperar", _act_flee),
		]),
		BTSequence.new("Pedir reforços", [
			BTCondition.new("Jogador detetado?", _is_player_detected),
			BTCondition.new("Aliados próximos?", _has_allies_nearby),
			BTCooldown.new(25.0, BTAction.new("Rádio: pedir reforços", _act_call_reinforcements)),
		]),
		BTSequence.new("Combater", [
			BTCondition.new("Jogador detetado?", _is_player_detected),
			BTSelector.new("Tática", [
				BTSequence.new("Atacar", [
					BTCondition.new("Em alcance?", _is_in_attack_range),
					BTAction.new("Atacar", _act_attack),
				]),
				BTSequence.new("Flanquear", [
					BTCondition.new("Aliado já persegue?", _ally_is_chasing),
					BTAction.new("Flanquear (cortar caminho)", _act_flank),
				]),
				BTAction.new("Perseguir (Pursuit)", _act_chase),
			]),
		]),
		BTSequence.new("Caçar pela memória", [
			BTCondition.new("Lembra-se do jogador?", _has_memory),
			BTAction.new("Ir à última posição conhecida", _act_go_last_known),
		]),
		BTSequence.new("Investigar ruído", [
			BTCondition.new("Ouviu ruído / alarme?", _has_noise_to_investigate),
			BTAction.new("Investigar", _act_investigate),
		]),
		BTAction.new("Patrulhar", _act_patrol),
	])
	tree = BehaviorTree.new(self, root)


## Muda de "modo" (ação ativa). Devolve true na primeira vez, para a ação se
## inicializar (limpar steering, calcular caminho...).
func _enter_mode(mode: String) -> bool:
	if _mode == mode:
		return false
	_mode = mode
	clear_movement()
	speed_multiplier = 1.0
	_look_time = 0.0
	return true


func _look_around(delta: float) -> void:
	_look_time += delta
	heading = heading.rotated(sin(_look_time * 2.0) * 2.2 * delta).normalized()


# --------------------------------------------------------------------------
# Condições
# --------------------------------------------------------------------------

func _should_flee() -> bool:
	if health_ratio() < flee_health_ratio:
		_fleeing = true
	elif health_ratio() >= 0.7:
		_fleeing = false
	return _fleeing


func _is_player_detected() -> bool:
	return perception.is_target_detected


func _has_allies_nearby() -> bool:
	return allies_nearby(450.0) > 0


func _is_in_attack_range() -> bool:
	return can_attack(get_player())


func _ally_is_chasing() -> bool:
	var player := get_player()
	if player == null or global_position.distance_to(player.global_position) < 110.0:
		return false
	for other in get_tree().get_nodes_in_group("enemies"):
		if other != self and other.has_method("is_engaging_player") and other.is_engaging_player():
			return true
	return false


func _has_memory() -> bool:
	return perception.has_memory


func _has_noise_to_investigate() -> bool:
	if perception.heard_noise:
		_investigate_target = perception.noise_position
		_investigate_dirty = true
		perception.consume_noise()
	elif perception.alarm_active:
		_investigate_target = perception.alarm_position
		_investigate_dirty = true
		perception.consume_alarm()
	return _investigate_target != Vector2.INF


# --------------------------------------------------------------------------
# Ações (devolvem BTNode.Status)
# --------------------------------------------------------------------------

func _act_flee(delta: float) -> int:
	var player := get_player()
	if _enter_mode("flee"):
		speed_multiplier = 1.3
		flee_from(player)
		_flee_replan = 1.5
	_flee_replan -= delta
	var distance: float = INF
	if player != null:
		distance = global_position.distance_to(player.global_position)
	if distance > 230.0:
		heal(7.0 * delta)
	if _flee_replan <= 0.0 and (has_arrived(20.0) or distance < 140.0):
		_flee_replan = 1.5
		flee_from(player)
	return BTNode.Status.RUNNING


func _act_call_reinforcements(delta: float) -> int:
	if _enter_mode("radio"):
		_radio_time = 0.0
		call_reinforcements(perception.last_known_position)
		raise_alarm(perception.last_known_position)
	_radio_time += delta
	var player := get_player()
	if player != null:
		face_towards(player.global_position, delta, 10.0)
	return BTNode.Status.SUCCESS if _radio_time >= 0.8 else BTNode.Status.RUNNING


func _act_attack(delta: float) -> int:
	_enter_mode("attack")
	var player := get_player()
	face_towards(player.global_position, delta, 12.0)
	attack_player(player, delta)
	return BTNode.Status.RUNNING


func _act_chase(_delta: float) -> int:
	_enter_mode("chase")
	speed_multiplier = chase_speed_multiplier
	chase(get_player())
	return BTNode.Status.RUNNING


## Flanquear: em vez de seguir atrás do jogador, vai para um ponto À FRENTE dele
## (posição + direção * 110 px), cortando-lhe o caminho enquanto um aliado o persegue.
func _act_flank(_delta: float) -> int:
	_enter_mode("flank")
	speed_multiplier = chase_speed_multiplier
	var player := get_player()
	var player_velocity := SteeringBehaviors._velocity_of(player)
	if player_velocity.length() < 20.0:
		chase(player)
		return BTNode.Status.RUNNING
	var flank_point := player.global_position + player_velocity.normalized() * 110.0
	var pathfinder := GameManager.get_pathfinder()
	if pathfinder != null and not pathfinder.is_world_point_walkable(flank_point):
		flank_point = player.global_position
	move_to(flank_point)
	return BTNode.Status.RUNNING


func _act_go_last_known(delta: float) -> int:
	if _enter_mode("hunt"):
		speed_multiplier = 1.2
		move_to(perception.last_known_position + perception.last_known_velocity * 0.8, true)
	if has_arrived(22.0):
		clear_movement()
		_look_around(delta)
		if _look_time > 3.0:
			perception.forget()
			_mode = ""
			return BTNode.Status.SUCCESS
	return BTNode.Status.RUNNING


func _act_investigate(delta: float) -> int:
	if _enter_mode("investigate") or _investigate_dirty:
		_investigate_dirty = false
		_look_time = 0.0
		speed_multiplier = 1.15
		move_to(_investigate_target, true)
	if has_arrived(22.0):
		clear_movement()
		_look_around(delta)
		if _look_time > 2.5:
			_investigate_target = Vector2.INF
			_mode = ""
			return BTNode.Status.SUCCESS
	return BTNode.Status.RUNNING


func _act_patrol(delta: float) -> int:
	if _enter_mode("patrol"):
		if patrol_points.size() > 0:
			_patrol_index = _closest_patrol_index()
			move_to(patrol_points[_patrol_index], true)
		else:
			move_to(post_position, true)
	if patrol_points.is_empty():
		if has_arrived(20.0):
			clear_movement()
			_look_around(delta)
		return BTNode.Status.RUNNING
	if has_arrived(18.0):
		clear_movement()
		_look_around(delta)
		if _look_time > 1.2:
			_look_time = 0.0
			_patrol_index = (_patrol_index + 1) % patrol_points.size()
			move_to(patrol_points[_patrol_index], true)
	return BTNode.Status.RUNNING


func _closest_patrol_index() -> int:
	var best := 0
	for i in patrol_points.size():
		if global_position.distance_to(patrol_points[i]) < global_position.distance_to(patrol_points[best]):
			best = i
	return best


# --------------------------------------------------------------------------
# Desenho: "coroa" para distinguir o Elite
# --------------------------------------------------------------------------

func _draw_body() -> void:
	super._draw_body()
	draw_arc(Vector2.ZERO, radius + 3.0, 0.0, TAU, 24, Color(1.0, 0.85, 0.2), 2.0)
