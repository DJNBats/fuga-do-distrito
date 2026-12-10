class_name Bird
extends SteeringAgent
## Pombo — agente de FLOCKING (boids de Reynolds) usado como "alarme natural".
##
##  Calmo  : Wander + Separation + Alignment + Cohesion + Arrive suave para casa
##  Assustado (jogador a correr perto, ou muito perto): EVASION forte durante uns
##            segundos. O primeiro pombo a assustar-se emite um RUÍDO que os
##            guardas ouvem -> correr perto dos pombos denuncia o jogador!

@export var home_radius: float = 90.0
@export var scare_distance_running: float = 130.0
@export var scare_distance_walking: float = 55.0
@export var scare_duration: float = 2.5
@export var scare_noise_radius: float = 240.0
## Raio do "grito de alarme": pombos dentro deste raio também se assustam.
@export var alarm_call_radius: float = 180.0

## Para evitar que 8 pombos gerem 8 ruídos no mesmo instante.
static var _last_flock_noise_msec: int = -100000

var home_position: Vector2
var scared_time_left: float = 0.0
## Alvo do qual foge (por defeito o jogador; a demo pode mudar).
var threat: Node2D = null


func _ready() -> void:
	max_speed = 70.0
	max_force = 260.0
	radius = 6.0
	body_color = Color(0.75, 0.78, 0.82)
	super._ready()
	collision_layer = 0
	collision_mask = 1
	home_position = global_position
	add_to_group("birds")
	steering.wander_radius = 20.0
	steering.wander_distance = 35.0
	steering.wander_jitter = 260.0
	steering.evade_threat_range = 400.0
	steering.neighbor_radius = 90.0
	steering.separation_strength = 500.0
	steering.flocking_on(&"birds")
	steering.set_on(SteeringBehaviors.Behavior.WANDER)
	steering.set_on(SteeringBehaviors.Behavior.WALL_AVOIDANCE)
	steering.feeler_length = 30.0
	steering.weights[SteeringBehaviors.Behavior.WANDER] = 0.4
	steering.weights[SteeringBehaviors.Behavior.COHESION] = 1.2
	steering.weights[SteeringBehaviors.Behavior.ALIGNMENT] = 0.8


func get_threat() -> Node2D:
	if threat != null and is_instance_valid(threat):
		return threat
	return GameManager.get_player()


func _update_ai(delta: float) -> void:
	var t := get_threat()
	if scared_time_left > 0.0:
		scared_time_left -= delta
		if scared_time_left <= 0.0:
			_calm_down()
		return
	if t != null and _is_scared_by(t):
		_scare(t)
		return
	# Calmo: se se afastou demasiado de casa, volta suavemente (Arrive).
	var far_from_home := global_position.distance_to(home_position) > home_radius
	steering.set_on(SteeringBehaviors.Behavior.ARRIVE, far_from_home)
	steering.target_position = home_position
	steering.weights[SteeringBehaviors.Behavior.ARRIVE] = 1.5


func _is_scared_by(t: Node2D) -> bool:
	var distance := global_position.distance_to(t.global_position)
	var is_running: bool = t.get("is_running") == true
	return distance < scare_distance_walking or (is_running and distance < scare_distance_running)


func _scare(t: Node2D) -> void:
	scared_time_left = scare_duration
	speed_multiplier = 2.6
	steering.evade_on(t)
	steering.weights[SteeringBehaviors.Behavior.EVADE] = 3.0
	steering.set_on(SteeringBehaviors.Behavior.ARRIVE, false)
	steering.set_on(SteeringBehaviors.Behavior.WANDER, false)
	# "Grito de alarme": assusta os pombos próximos, que por sua vez avisam os
	# seus vizinhos -> o susto propaga-se pelo bando como uma onda.
	for other in get_tree().get_nodes_in_group("birds"):
		if other != self and other is Bird and other.scared_time_left <= 0.0 \
				and global_position.distance_to(other.global_position) <= alarm_call_radius:
			other.call_deferred("_scare", t)
	var now := Time.get_ticks_msec()
	if now - _last_flock_noise_msec > 2000:
		_last_flock_noise_msec = now
		NoiseSystem.emit_noise(self, global_position, scare_noise_radius)


func _calm_down() -> void:
	speed_multiplier = 1.0
	steering.set_on(SteeringBehaviors.Behavior.EVADE, false)
	steering.set_on(SteeringBehaviors.Behavior.WANDER)


func _draw_body() -> void:
	var tip := heading * radius * 1.8
	var left := heading.rotated(2.5) * radius
	var right := heading.rotated(-2.5) * radius
	var color := body_color if scared_time_left <= 0.0 else Color(1.0, 1.0, 1.0)
	draw_colored_polygon(PackedVector2Array([tip, left, Vector2.ZERO - heading * 2.0, right]), color)
