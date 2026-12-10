extends World
## Nível principal — "O Distrito" (40 x 23 células de 32 px = 1280 x 736 px).
##
## Zonas: armazém (NO), rua e banca do mercado (N), escritórios (NE),
## sala de extração vigiada pelo guarda 5 (NE), praça com pombos (centro),
## mercado (SO), beco de partida (S), quartel do esquadrão (SE).
##
## Objetivo: recolher os 3 documentos (I) e chegar à extração (X).


func get_layout() -> PackedStringArray:
	return PackedStringArray([
		"########################################",
		"#a.....b#..............#i........j#XXXX#",
		"#..I....#..............#..........#XXXX#",
		"#...1...#....e..2....f.#.....3....#..5.#",
		"#....O..#....######....#..........##..##",
		"#d.....c.....#....#........k...........#",
		"#.......#....#.I..#....O...............#",
		"#.......#....#....#....................#",
		"####.####....##.###..p.........q....####",
		"#..........B..................E........#",
		"#....O.........O...........O...........#",
		"#..s.....................r.............#",
		"######..#########.....#######..#########",
		"#l...........m#........#...............#",
		"#....4.O......#........#.......I.......#",
		"#.............#........#...............#",
		"#......O...............#......S........#",
		"#.............#........#...............#",
		"#.............#.................O......#",
		"#n...........o#........#...............#",
		"#.............#...P....#...............#",
		"#.............#........#...............#",
		"########################################",
	])


func get_patrol_routes() -> Dictionary:
	return {
		"1": "abcd",   # armazém (quadrado)
		"2": "ef",     # rua norte (vai e vem)
		"3": "ijk",    # escritórios
		"4": "lmon",   # mercado
		"E": "pqrs",   # elite: grande volta pela praça
		# guarda 5 sem rota -> vigia fixo da extração
	}
