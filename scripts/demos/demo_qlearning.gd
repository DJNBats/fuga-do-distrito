extends Node2D
## DEMO 7 — Q-LEARNING (aprendizagem por reforço)
##
## Um "infiltrado" aprende, por tentativa e erro, a chegar à saída (G) evitando
## guardas (T) numa grelha. Ninguém lhe diz o caminho: só recebe recompensas.
##   chegar à saída  +10 (fim do episódio)
##   apanhado (T)    -10 (fim do episódio)
##   cada passo      -0.1 (incentiva caminhos curtos)
##   bater na parede -0.5 (fica no mesmo sítio)
##
## Cor das células = max Q (vermelho negativo -> verde positivo).
## Setas = melhor ação aprendida (política greedy).

const CELL := 64
const ORIGIN := Vector2(40, 60)
const LAYOUT := [
	"S...#.......",
	"....#..T....",
	"..#.#..#....",
	"..#....#.T..",
	"..####.#....",
	"......T#..#.",
	".T.....#..#.",
	"....#.....#G",
	"....#..T....",
]
const ACTIONS := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
const MAX_STEPS := 200
const SAVE_PATH := "user://qtable_demo.dat"

var learner: QLearner = QLearner.new(4)
var size: Vector2i
var start_cell: Vector2i
var agent_cell: Vector2i
var episode: int = 0
var steps_in_episode: int = 0
var episode_reward: float = 0.0
var recent_rewards: Array[float] = []
var recent_success: Array[bool] = []
var steps_per_frame: int = 5
var epsilon_decay: bool = true
var paused: bool = false
var info: Label


func _ready() -> void:
	size = Vector2i(LAYOUT[0].length(), LAYOUT.size())
	for y in size.y:
		for x in size.x:
			if LAYOUT[y][x] == "S":
				start_cell = Vector2i(x, y)
	agent_cell = start_cell
	learner.epsilon = 0.3
	_build_panel()


func tile(c: Vector2i) -> String:
	if c.x < 0 or c.y < 0 or c.x >= size.x or c.y >= size.y:
		return "#"
	return LAYOUT[c.y][c.x]


## Um passo do ambiente: devolve [próximo estado, recompensa, terminou].
func env_step(cell: Vector2i, action: int) -> Array:
	var next: Vector2i = cell + ACTIONS[action]
	match tile(next):
		"#":
			return [cell, -0.5, false]
		"G":
			return [next, 10.0, true]
		"T":
			return [next, -10.0, true]
	return [next, -0.1, false]


## Um passo de aprendizagem (escolher ação, observar, atualizar Q).
func train_step() -> void:
	var action := learner.choose_action(agent_cell)
	var result := env_step(agent_cell, action)
	var next_cell: Vector2i = result[0]
	var reward: float = result[1]
	var done: bool = result[2]
	learner.update(agent_cell, action, reward, next_cell, done)
	agent_cell = next_cell
	episode_reward += reward
	steps_in_episode += 1
	if done or steps_in_episode >= MAX_STEPS:
		_end_episode(done and reward > 0.0)


func _end_episode(success: bool) -> void:
	episode += 1
	recent_rewards.append(episode_reward)
	recent_success.append(success)
	if recent_rewards.size() > 50:
		recent_rewards.pop_front()
		recent_success.pop_front()
	if epsilon_decay:
		learner.epsilon = maxf(0.02, learner.epsilon * 0.99)
	agent_cell = start_cell
	steps_in_episode = 0
	episode_reward = 0.0


func train_episodes(count: int) -> void:
	var target := episode + count
	while episode < target:
		train_step()


func _process(_delta: float) -> void:
	if not paused:
		for i in steps_per_frame:
			train_step()
	var avg := 0.0
	for r in recent_rewards:
		avg += r
	if not recent_rewards.is_empty():
		avg /= recent_rewards.size()
	var wins := recent_success.count(true)
	info.text = "Episódio: %d\nε (exploração): %.3f\nRecompensa média (últ. 50): %.2f\nTaxa de sucesso (últ. 50): %d%%\nEstados conhecidos: %d" % [
		episode, learner.epsilon, avg,
		0 if recent_success.is_empty() else int(100.0 * wins / recent_success.size()),
		learner.q_table.size()]
	queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	for y in size.y:
		for x in size.x:
			var c := Vector2i(x, y)
			var rect := Rect2(ORIGIN + Vector2(c) * CELL, Vector2(CELL, CELL))
			var t := tile(c)
			if t == "#":
				draw_rect(rect, Color(0.33, 0.35, 0.41))
				continue
			var value := learner.max_q(c) if learner.q_table.has(c) else 0.0
			var color := Color(0.15, 0.16, 0.19)
			if value > 0.0:
				color = color.lerp(Color(0.1, 0.7, 0.3), clampf(value / 10.0, 0.0, 1.0))
			elif value < 0.0:
				color = color.lerp(Color(0.8, 0.15, 0.15), clampf(-value / 3.0, 0.0, 1.0))
			draw_rect(rect, color)
			draw_rect(rect, Color(1, 1, 1, 0.06), false, 1.0)
			var center := rect.get_center()
			match t:
				"G":
					draw_string(font, center + Vector2(-8, 8), "G", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color.WHITE)
				"T":
					draw_circle(center, 14.0, Color(0.86, 0.3, 0.3))
				_:
					if learner.q_table.has(c):
						_draw_arrow(center, Vector2(ACTIONS[learner.best_action(c)]))
					if t == "S":
						draw_string(font, rect.position + Vector2(4, 16), "S", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.7, 0.8, 1.0))
	var agent_pos := ORIGIN + Vector2(agent_cell) * CELL + Vector2(CELL, CELL) * 0.5
	draw_circle(agent_pos, 12.0, Color(0.3, 0.75, 1.0))


func _draw_arrow(center: Vector2, direction: Vector2) -> void:
	var tip := center + direction * 18.0
	var color := Color(1, 1, 1, 0.75)
	draw_line(center - direction * 12.0, tip, color, 2.0)
	draw_line(tip, tip - direction.rotated(0.5) * 8.0, color, 2.0)
	draw_line(tip, tip - direction.rotated(-0.5) * 8.0, color, 2.0)


func _build_panel() -> void:
	var panel := DemoPanel.new()
	add_child(panel)
	panel.add_title("Demo 7 — Q-Learning")
	panel.add_text("O agente azul aprende sozinho a chegar a G evitando os guardas (círculos vermelhos). Esc menu.", 12)
	info = panel.add_text("", 12, Color(0.6, 1.0, 0.7))
	panel.add_separator()
	panel.add_slider("Passos por frame (velocidade)", 1, 2000, 1, steps_per_frame, func(v: float) -> void:
		steps_per_frame = int(v))
	panel.add_slider("α (taxa de aprendizagem)", 0.01, 1.0, 0.01, learner.alpha, func(v: float) -> void:
		learner.alpha = v)
	panel.add_slider("γ (desconto)", 0.0, 0.99, 0.01, learner.gamma, func(v: float) -> void:
		learner.gamma = v)
	panel.add_slider("ε (exploração)", 0.0, 1.0, 0.01, learner.epsilon, func(v: float) -> void:
		learner.epsilon = v)
	panel.add_check("Decaimento de ε por episódio", true, func(on: bool) -> void:
		epsilon_decay = on)
	panel.add_check("Pausa", false, func(on: bool) -> void:
		paused = on)
	panel.add_button("Treinar 500 episódios agora", func() -> void: train_episodes(500))
	panel.add_button("Apagar tabela Q (recomeçar)", func() -> void:
		learner.reset()
		learner.epsilon = 0.3
		episode = 0
		recent_rewards.clear()
		recent_success.clear()
		agent_cell = start_cell)
	panel.add_button("Guardar tabela Q", func() -> void: learner.save(SAVE_PATH))
	panel.add_button("Carregar tabela Q", func() -> void: learner.load_table(SAVE_PATH))
	panel.add_separator()
	panel.add_text("Ligação ao jogo: a mesma classe QLearner pode aprender a tática do Guarda Elite (estado = distância/vida/aliados; ações = perseguir, flanquear, pedir reforços, emboscar; recompensa = apanhar o jogador). Ver documentation/02_ARQUITETURA_IA.md.", 11, Color(0.7, 0.7, 0.75))
