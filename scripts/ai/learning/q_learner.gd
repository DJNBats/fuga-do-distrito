class_name QLearner
extends RefCounted
## Q-Learning tabular (aprendizagem por reforço), genérico e reutilizável.
##
##   Q(s,a) <- Q(s,a) + α · [ r + γ · max_a' Q(s',a') − Q(s,a) ]
##
##   α (alpha)   taxa de aprendizagem — quanto cada experiência altera o valor
##   γ (gamma)   fator de desconto    — importância das recompensas futuras
##   ε (epsilon) exploração           — probabilidade de escolher ação aleatória
##
## O estado pode ser qualquer valor usável como chave de dicionário
## (Vector2i, String, Array...). Usado na demo de grelha; o mesmo código serve
## para o jogo (ex.: estado = [distância, vida, aliados]; ações = táticas).

var alpha: float = 0.2
var gamma: float = 0.95
var epsilon: float = 0.2
var action_count: int = 4
## Tabela Q: estado -> Array de valores (um por ação).
var q_table: Dictionary = {}


func _init(actions: int = 4) -> void:
	action_count = actions


func get_q_values(state: Variant) -> Array:
	if not q_table.has(state):
		var values: Array = []
		values.resize(action_count)
		values.fill(0.0)
		q_table[state] = values
	return q_table[state]


## Política ε-greedy: explora com probabilidade ε, senão escolhe a melhor ação.
func choose_action(state: Variant) -> int:
	if randf() < epsilon:
		return randi() % action_count
	return best_action(state)


## Melhor ação (desempate aleatório para não favorecer sempre a ação 0).
func best_action(state: Variant) -> int:
	var values := get_q_values(state)
	var best_value: float = values.max()
	var candidates: Array[int] = []
	for a in action_count:
		if is_equal_approx(values[a], best_value):
			candidates.append(a)
	return candidates[randi() % candidates.size()]


func max_q(state: Variant) -> float:
	return get_q_values(state).max()


## Atualização de Bellman (uma experiência: s, a, r, s', terminou?).
func update(state: Variant, action: int, reward: float, next_state: Variant, done: bool) -> void:
	var values := get_q_values(state)
	var target := reward if done else reward + gamma * max_q(next_state)
	values[action] += alpha * (target - values[action])


func reset() -> void:
	q_table.clear()


func save(path: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_var(q_table)


func load_table(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return false
	var data = file.get_var()
	if data is Dictionary:
		q_table = data
		return true
	return false
