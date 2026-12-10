extends Node
## DifficultyManager (autoload) — Dificuldade Adaptativa (DDA).
##
## Forma simples de "aprendizagem": o jogo observa o desempenho do jogador e
## ajusta os parâmetros da IA dos inimigos.
##
##  dificuldade final d = preset + offset_aprendido + offset_ao_vivo   (0..1)
##
##  - preset           : Fácil (0.2) / Normal (0.5) / Difícil (0.8), escolhido no menu.
##  - offset_aprendido : atualizado no FIM de cada partida e guardado em disco
##                       (user://difficulty.cfg) -> o jogo "lembra-se" do jogador.
##  - offset_ao_vivo   : atualizado a cada janela de 20 s DURANTE a partida
##                       (muitas deteções -> mais fácil; nenhuma -> mais difícil).
##
## Os NPCs leem os parâmetros (alcance de visão, tempo de reação, etc.) através
## das funções públicas abaixo, por isso o ajuste tem efeito imediato.

signal difficulty_changed(value: float)

enum Preset { EASY, NORMAL, HARD }

const PRESET_VALUES := {Preset.EASY: 0.2, Preset.NORMAL: 0.5, Preset.HARD: 0.8}
const PRESET_NAMES := {Preset.EASY: "Fácil", Preset.NORMAL: "Normal", Preset.HARD: "Difícil"}
const SAVE_PATH := "user://difficulty.cfg"
const LIVE_WINDOW := 20.0          # segundos por janela de avaliação
const DETECTION_COOLDOWN := 3.0    # deteções seguidas contam só uma vez

var preset: int = Preset.NORMAL
var adaptive_enabled: bool = true
var learned_offset: float = 0.0    # [-0.3, 0.3]
var live_offset: float = 0.0       # [-0.2, 0.2]

# Métricas da partida atual
var detections: int = 0
var damage_taken: float = 0.0
var runs_played: int = 0
var runs_won: int = 0

var _running: bool = false
var _window_timer: float = 0.0
var _window_detections: int = 0
var _time_since_detection: float = 999.0
var _last_hp: float = -1.0


func _ready() -> void:
	_load()
	EventBus.player_spotted.connect(_on_player_spotted)
	EventBus.player_health_changed.connect(_on_player_health_changed)


func _process(delta: float) -> void:
	if not _running or get_tree().paused:
		return
	_time_since_detection += delta
	_window_timer += delta
	if _window_timer >= LIVE_WINDOW:
		_evaluate_live_window()


# --------------------------------------------------------------------------
# Parâmetros lidos pelos NPCs (interpolação linear entre fácil e difícil)
# --------------------------------------------------------------------------

func get_difficulty() -> float:
	var d: float = PRESET_VALUES[preset]
	if adaptive_enabled:
		d += learned_offset + live_offset
	return clampf(d, 0.0, 1.0)


func vision_range() -> float:
	return lerpf(200.0, 340.0, get_difficulty())


func vision_angle_deg() -> float:
	return lerpf(70.0, 110.0, get_difficulty())


## Tempo (s) que o jogador tem de estar visível até o guarda "confirmar" a deteção.
func reaction_time() -> float:
	return lerpf(0.9, 0.25, get_difficulty())


func speed_multiplier() -> float:
	return lerpf(0.85, 1.15, get_difficulty())


func hearing_multiplier() -> float:
	return lerpf(0.8, 1.3, get_difficulty())


func damage_per_second() -> float:
	return lerpf(12.0, 30.0, get_difficulty())


# --------------------------------------------------------------------------
# Ciclo de vida da partida
# --------------------------------------------------------------------------

func set_preset(new_preset: int) -> void:
	preset = new_preset
	_save()
	difficulty_changed.emit(get_difficulty())


func start_run() -> void:
	_running = true
	detections = 0
	damage_taken = 0.0
	live_offset = 0.0
	_window_timer = 0.0
	_window_detections = 0
	_time_since_detection = 999.0
	_last_hp = -1.0
	difficulty_changed.emit(get_difficulty())


func end_run(victory: bool, run_time: float) -> void:
	_running = false
	runs_played += 1
	if victory:
		runs_won += 1
		# Vitória limpa (poucas deteções) -> sobe mais.
		var bonus := 0.05 if detections <= 2 else 0.0
		learned_offset += 0.05 + bonus
	else:
		learned_offset -= 0.08
	learned_offset = clampf(learned_offset, -0.3, 0.3)
	print("[DDA] Partida terminada: vitória=%s tempo=%.0fs deteções=%d dano=%.0f -> offset aprendido=%.2f"
		% [victory, run_time, detections, damage_taken, learned_offset])
	_save()
	difficulty_changed.emit(get_difficulty())


func reset_learning() -> void:
	learned_offset = 0.0
	live_offset = 0.0
	runs_played = 0
	runs_won = 0
	_save()
	difficulty_changed.emit(get_difficulty())


func describe() -> String:
	return "%s | d=%.2f (aprendido %+.2f, ao vivo %+.2f)%s" % [
		PRESET_NAMES[preset], get_difficulty(), learned_offset, live_offset,
		"" if adaptive_enabled else " [adaptativa OFF]"]


# --------------------------------------------------------------------------
# Observação do jogador
# --------------------------------------------------------------------------

func _on_player_spotted(_by: Node, _position: Vector2) -> void:
	if not _running or _time_since_detection < DETECTION_COOLDOWN:
		return
	_time_since_detection = 0.0
	detections += 1
	_window_detections += 1


func _on_player_health_changed(current: float, _maximum: float) -> void:
	if _last_hp >= 0.0 and current < _last_hp:
		damage_taken += _last_hp - current
	_last_hp = current


func _evaluate_live_window() -> void:
	if _window_detections >= 3:
		live_offset -= 0.05      # o jogador está em apuros -> facilitar
	elif _window_detections == 0:
		live_offset += 0.03      # o jogador passa despercebido -> dificultar
	live_offset = clampf(live_offset, -0.2, 0.2)
	_window_timer = 0.0
	_window_detections = 0
	difficulty_changed.emit(get_difficulty())


# --------------------------------------------------------------------------
# Persistência
# --------------------------------------------------------------------------

func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("dda", "preset", preset)
	cfg.set_value("dda", "adaptive_enabled", adaptive_enabled)
	cfg.set_value("dda", "learned_offset", learned_offset)
	cfg.set_value("dda", "runs_played", runs_played)
	cfg.set_value("dda", "runs_won", runs_won)
	cfg.save(SAVE_PATH)


func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	preset = cfg.get_value("dda", "preset", Preset.NORMAL)
	adaptive_enabled = cfg.get_value("dda", "adaptive_enabled", true)
	learned_offset = cfg.get_value("dda", "learned_offset", 0.0)
	runs_played = cfg.get_value("dda", "runs_played", 0)
	runs_won = cfg.get_value("dda", "runs_won", 0)
