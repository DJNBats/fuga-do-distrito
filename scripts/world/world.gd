class_name World
extends Node2D
## Construtor de mapas a partir de TEXTO ASCII (ideal para a equipa de level design:
## editar um nível = editar texto, sem TileMaps nem ferramentas extra).
##
## Legenda:
##   #  parede                .  chão               O  caixote (obstáculo redondo)
##   P  jogador               I  documento          X  zona de extração
##   1-9 guarda (FSM)         E  guarda elite (BT)  S  esquadrão de reforço
##   B  bando de pombos       a-z waypoint de patrulha
##
## As rotas de patrulha ligam um id de NPC a uma sequência de waypoints:
##   {"1": "abcd", "E": "pqrs"}
##
## Para criar um nível novo: script que "extends World" e substitui
## get_layout() e get_patrol_routes() (ver level_district.gd).

const CELL := 32
const GUARD_SCENE := preload("res://scenes/enemies/guard.tscn")
const ELITE_SCENE := preload("res://scenes/enemies/elite_guard.tscn")
const PLAYER_SCENE := preload("res://scenes/player/player.tscn")

const FLOOR_COLOR := Color(0.15, 0.16, 0.19)
const FLOOR_ALT_COLOR := Color(0.165, 0.175, 0.205)
const WALL_COLOR := Color(0.33, 0.35, 0.41)
const WALL_TOP_COLOR := Color(0.45, 0.47, 0.54)

## Se falso, o mapa não se regista no GameManager (útil em cenas de demo).
@export var register_as_game_world: bool = true

var pathfinder: GridPathfinder = GridPathfinder.new()
var player: Player = null
var squads: Array[Squad] = []
var grid_size: Vector2i = Vector2i.ZERO
var layout: PackedStringArray = PackedStringArray()
var item_count: int = 0

var _solid_cells: Array[Vector2i] = []
var _wall_cells: Dictionary = {}
var _waypoints: Dictionary = {}
var _extraction_cells: Array[Vector2i] = []
var _walls_root: Node2D
var _entities_root: Node2D


# --------------------------------------------------------------------------
# Métodos a substituir pelos níveis
# --------------------------------------------------------------------------

func get_layout() -> PackedStringArray:
	return PackedStringArray()


func get_patrol_routes() -> Dictionary:
	return {}


func get_bird_count() -> int:
	return 7


# --------------------------------------------------------------------------
# Construção
# --------------------------------------------------------------------------

func _ready() -> void:
	layout = get_layout()
	if layout.is_empty():
		push_warning("World: layout vazio.")
		return
	_walls_root = Node2D.new()
	_walls_root.name = "Walls"
	add_child(_walls_root)
	_entities_root = Node2D.new()
	_entities_root.name = "Entities"
	add_child(_entities_root)

	_parse_layout()
	pathfinder.setup(grid_size, CELL, _solid_cells)
	if register_as_game_world:
		GameManager.register_world(self, item_count)
	_build_walls()
	_spawn_entities()
	if player != null:
		player.setup_camera_limits(get_map_rect())
	EventBus.debug_settings_changed.connect(queue_redraw)
	queue_redraw()


func get_map_rect() -> Rect2:
	return Rect2(Vector2.ZERO, Vector2(grid_size) * CELL)


func char_at(cell: Vector2i) -> String:
	if cell.y < 0 or cell.y >= layout.size():
		return "#"
	var row := layout[cell.y]
	if cell.x < 0 or cell.x >= row.length():
		return "#"
	return row[cell.x]


func _parse_layout() -> void:
	var width := 0
	for row in layout:
		width = maxi(width, row.length())
	grid_size = Vector2i(width, layout.size())
	for y in grid_size.y:
		for x in grid_size.x:
			var cell := Vector2i(x, y)
			var ch := char_at(cell)
			match ch:
				"#":
					_solid_cells.append(cell)
					_wall_cells[cell] = true
				"O":
					_solid_cells.append(cell)
				"I":
					item_count += 1
				"X":
					_extraction_cells.append(cell)
			if ch >= "a" and ch <= "z":
				_waypoints[ch] = Vector2(cell) * CELL + Vector2(CELL, CELL) * 0.5


## Junta paredes horizontais contíguas num só StaticBody2D (menos corpos físicos).
func _build_walls() -> void:
	for y in grid_size.y:
		var x := 0
		while x < grid_size.x:
			if not _wall_cells.has(Vector2i(x, y)):
				x += 1
				continue
			var start := x
			while x < grid_size.x and _wall_cells.has(Vector2i(x, y)):
				x += 1
			_add_wall_body(Rect2(start * CELL, y * CELL, (x - start) * CELL, CELL))


func _add_wall_body(rect: Rect2) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = rect.get_center()
	var shape := RectangleShape2D.new()
	shape.size = rect.size
	var collision := CollisionShape2D.new()
	collision.shape = shape
	body.add_child(collision)
	_walls_root.add_child(body)


func _spawn_entities() -> void:
	for y in grid_size.y:
		for x in grid_size.x:
			var cell := Vector2i(x, y)
			var ch := char_at(cell)
			var pos := pathfinder.cell_to_world(cell)
			match ch:
				"P":
					player = PLAYER_SCENE.instantiate()
					player.position = pos
					_entities_root.add_child(player)
				"O":
					var crate := Crate.new()
					crate.position = pos
					_entities_root.add_child(crate)
				"I":
					var item := Collectible.new()
					item.position = pos
					_entities_root.add_child(item)
				"E":
					var elite: EnemyBase = ELITE_SCENE.instantiate()
					elite.position = pos
					elite.patrol_points = route_points("E")
					_entities_root.add_child(elite)
				"S":
					var squad := Squad.new()
					squad.position = pos
					_entities_root.add_child(squad)
					squads.append(squad)
				"B":
					_spawn_birds(pos)
				_:
					if ch >= "1" and ch <= "9":
						var guard: EnemyBase = GUARD_SCENE.instantiate()
						guard.name = "Guard%s" % ch
						guard.position = pos
						guard.patrol_points = route_points(ch)
						_entities_root.add_child(guard)
	_spawn_extraction_zone()


func _spawn_birds(center: Vector2) -> void:
	for i in get_bird_count():
		var bird := Bird.new()
		bird.position = center + Vector2.from_angle(TAU * i / get_bird_count()) * randf_range(10.0, 30.0)
		bird.heading = Vector2.from_angle(randf() * TAU)
		_entities_root.add_child(bird)


func _spawn_extraction_zone() -> void:
	if _extraction_cells.is_empty():
		return
	var min_cell := _extraction_cells[0]
	var max_cell := _extraction_cells[0]
	for c in _extraction_cells:
		min_cell = Vector2i(mini(min_cell.x, c.x), mini(min_cell.y, c.y))
		max_cell = Vector2i(maxi(max_cell.x, c.x), maxi(max_cell.y, c.y))
	var zone := ExtractionZone.new()
	zone.size = Vector2(max_cell - min_cell + Vector2i.ONE) * CELL
	zone.position = Vector2(min_cell) * CELL + zone.size * 0.5
	_entities_root.add_child(zone)


## Converte a rota (ex.: "abcd") numa lista de posições no mundo.
func route_points(npc_id: String) -> PackedVector2Array:
	var points := PackedVector2Array()
	var route: String = get_patrol_routes().get(npc_id, "")
	for letter in route:
		if _waypoints.has(letter):
			points.append(_waypoints[letter])
	return points


# --------------------------------------------------------------------------
# Desenho do mapa (formas simples) + overlays de debug
# --------------------------------------------------------------------------

func _draw() -> void:
	if grid_size == Vector2i.ZERO:
		return
	draw_rect(get_map_rect(), FLOOR_COLOR)
	for y in grid_size.y:
		for x in grid_size.x:
			if (x + y) % 2 == 0 and not _wall_cells.has(Vector2i(x, y)):
				draw_rect(Rect2(x * CELL, y * CELL, CELL, CELL), FLOOR_ALT_COLOR)
	for cell in _wall_cells.keys():
		var r := Rect2(Vector2(cell) * CELL, Vector2(CELL, CELL))
		draw_rect(r, WALL_COLOR)
		draw_rect(Rect2(r.position, Vector2(CELL, 4)), WALL_TOP_COLOR)

	if DebugSettings.show_grid:
		_draw_grid()
	if DebugSettings.show_paths:
		_draw_patrol_routes()


func _draw_grid() -> void:
	var line_color := Color(1, 1, 1, 0.06)
	for x in grid_size.x + 1:
		draw_line(Vector2(x * CELL, 0), Vector2(x * CELL, grid_size.y * CELL), line_color)
	for y in grid_size.y + 1:
		draw_line(Vector2(0, y * CELL), Vector2(grid_size.x * CELL, y * CELL), line_color)
	for cell in _solid_cells:
		draw_rect(Rect2(Vector2(cell) * CELL, Vector2(CELL, CELL)), Color(1, 0, 0, 0.15))


func _draw_patrol_routes() -> void:
	var font := ThemeDB.fallback_font
	var routes := get_patrol_routes()
	for npc_id in routes.keys():
		var points := route_points(npc_id)
		if points.size() >= 2:
			var closed := points.duplicate()
			closed.append(points[0])
			draw_polyline(closed, Color(0.3, 0.8, 1.0, 0.18), 1.0)
	for letter in _waypoints.keys():
		var p: Vector2 = _waypoints[letter]
		draw_circle(p, 4.0, Color(0.3, 0.8, 1.0, 0.4))
		draw_string(font, p + Vector2(5, -5), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.3, 0.8, 1.0, 0.7))
