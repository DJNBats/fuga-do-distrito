class_name Player
extends CharacterBody2D
## Jogador controlável (top-down).
##
## Controlos:
##   WASD / setas  mover            Shift  correr (rápido mas BARULHENTO)
##   Ctrl / C      agachar (lento, silencioso, mais difícil de ver)
##   Espaço        taser (atordoa e fere guardas próximos — gera ruído)
##   Q / botão dir. atirar pedra para o rato (ruído que distrai os guardas)
##   Tab           alternar câmara (seguir / mapa inteiro)
##
## O jogador alimenta a PERCEÇÃO dos NPCs através de:
##   - 'visibility' (lida pela visão dos guardas)
##   - ruídos emitidos via NoiseSystem (lidos pela audição)

@export var walk_speed: float = 135.0
@export var run_speed: float = 215.0
@export var sneak_speed: float = 65.0
@export var acceleration: float = 1400.0
@export var max_health: float = 100.0
@export var radius: float = 11.0

@export_group("Ruído")
@export var run_noise_radius: float = 210.0
@export var walk_noise_radius: float = 70.0
@export var taser_noise_radius: float = 150.0
@export var stone_noise_radius: float = 240.0

@export_group("Ações")
@export var taser_range: float = 46.0
@export var taser_damage: float = 40.0
@export var taser_cooldown: float = 1.0
@export var throw_cooldown: float = 3.0
@export var throw_max_distance: float = 320.0

var health: float = 100.0
var heading: Vector2 = Vector2.RIGHT
var is_running: bool = false
var is_sneaking: bool = false
## 1.0 = normal; agachado = 0.6 (os guardas veem-no a 60% da distância).
var visibility: float = 1.0
var controls_enabled: bool = true
## Nas cenas de demonstração o jogador não morre.
var invulnerable: bool = false
## Se >= 0, substitui a visibilidade calculada (usado pelas demos).
var visibility_override: float = -1.0

var _noise_timer: float = 0.0
var _taser_timer: float = 0.0
var _throw_timer: float = 0.0
var _taser_flash: float = 0.0
var _hurt_flash: float = 0.0

@onready var camera: Camera2D = get_node_or_null("Camera2D")


func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	collision_layer = 2
	collision_mask = 1
	health = max_health
	add_to_group("player")
	GameManager.register_player(self)
	EventBus.player_health_changed.emit(health, max_health)


func _physics_process(delta: float) -> void:
	_taser_timer -= delta
	_throw_timer -= delta
	_taser_flash -= delta
	_hurt_flash -= delta

	var input := Vector2.ZERO
	if controls_enabled:
		input = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	is_sneaking = controls_enabled and Input.is_action_pressed("sneak")
	is_running = controls_enabled and Input.is_action_pressed("run") and not is_sneaking and input != Vector2.ZERO
	visibility = 0.6 if is_sneaking else 1.0
	if visibility_override >= 0.0:
		visibility = visibility_override

	var speed := walk_speed
	if is_running:
		speed = run_speed
	elif is_sneaking:
		speed = sneak_speed
	velocity = velocity.move_toward(input * speed, acceleration * delta)
	move_and_slide()
	if velocity.length_squared() > 25.0:
		heading = velocity.normalized()

	_emit_footstep_noise(delta)
	if controls_enabled:
		if Input.is_action_just_pressed("taser"):
			_use_taser()
		if Input.is_action_just_pressed("throw"):
			_throw_stone(get_global_mouse_position())
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_TAB:
		_toggle_overview()


# --------------------------------------------------------------------------
# Ruído e ações
# --------------------------------------------------------------------------

func _emit_footstep_noise(delta: float) -> void:
	_noise_timer -= delta
	if _noise_timer > 0.0 or velocity.length() < 20.0 or is_sneaking:
		return
	if is_running:
		NoiseSystem.emit_noise(self, global_position, run_noise_radius)
		_noise_timer = 0.4
	else:
		# Andar faz pouco barulho: só guardas muito próximos ouvem.
		EventBus.noise_emitted.emit(global_position, walk_noise_radius, self)
		_noise_timer = 0.5


func _use_taser() -> void:
	if _taser_timer > 0.0:
		return
	_taser_timer = taser_cooldown
	_taser_flash = 0.15
	NoiseSystem.emit_noise(self, global_position, taser_noise_radius)
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy is EnemyBase and global_position.distance_to(enemy.global_position) <= taser_range + enemy.radius:
			enemy.take_damage(taser_damage, 1.5)


func _throw_stone(target: Vector2) -> void:
	if _throw_timer > 0.0:
		return
	_throw_timer = throw_cooldown
	var offset := target - global_position
	if offset.length() > throw_max_distance:
		target = global_position + offset.normalized() * throw_max_distance
	var stone := Stone.new()
	stone.start = global_position
	stone.target = target
	stone.noise_radius = stone_noise_radius
	get_tree().current_scene.add_child(stone)


func take_damage(amount: float) -> void:
	if health <= 0.0:
		return
	if invulnerable:
		_hurt_flash = 0.1
		return
	health = maxf(0.0, health - amount)
	_hurt_flash = 0.1
	EventBus.player_health_changed.emit(health, max_health)
	if health <= 0.0:
		controls_enabled = false
		GameManager.finish_game(false)


func throw_cooldown_ratio() -> float:
	return clampf(_throw_timer / throw_cooldown, 0.0, 1.0)


func taser_cooldown_ratio() -> float:
	return clampf(_taser_timer / taser_cooldown, 0.0, 1.0)


# --------------------------------------------------------------------------
# Câmara
# --------------------------------------------------------------------------

func setup_camera_limits(map_rect: Rect2) -> void:
	if camera == null:
		return
	camera.limit_left = int(map_rect.position.x)
	camera.limit_top = int(map_rect.position.y)
	camera.limit_right = int(map_rect.end.x)
	camera.limit_bottom = int(map_rect.end.y)


func _toggle_overview() -> void:
	if camera == null:
		return
	camera.zoom = Vector2.ONE * (1.0 if camera.zoom.x > 1.01 else 1.5)


# --------------------------------------------------------------------------
# Desenho
# --------------------------------------------------------------------------

func _draw() -> void:
	var color := Color(0.3, 0.75, 1.0)
	if is_sneaking:
		color = Color(0.2, 0.45, 0.65)
	if _hurt_flash > 0.0:
		color = Color(1, 0.3, 0.3)
	draw_circle(Vector2.ZERO, radius, color)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 24, color.darkened(0.5), 2.0)
	var tip := heading * radius * 1.5
	draw_colored_polygon(PackedVector2Array([
		tip, heading.rotated(2.4) * radius * 0.7, heading.rotated(-2.4) * radius * 0.7]), Color.WHITE)
	if _taser_flash > 0.0:
		draw_arc(Vector2.ZERO, taser_range, 0.0, TAU, 32, Color(0.5, 0.9, 1.0, 0.8), 3.0)
	if is_running:
		draw_arc(Vector2.ZERO, radius + 5, 0.0, TAU, 20, Color(1, 1, 1, 0.25), 1.0)
