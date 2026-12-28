extends SceneTree
## Prueba del generador de mapas. Correr sin interfaz:
##   godot --headless --path . --script res://tests/test_map_generator.gd
## Sale con código 1 si algo falla.

const Gen = preload("res://scripts/map/map_generator.gd")
const SEEDS := 300


func _init() -> void:
	var failures := 0
	var t0 := Time.get_ticks_msec()
	var tree_ratio := 0.0
	for s in range(1, SEEDS + 1):
		var data: Dictionary = Gen.new().generate(s)
		var rows: Array = data.rows
		if rows.size() != 80 or rows[0].length() != 80:
			failures += 1
			print("FALLA tamaño, semilla ", s)
			continue
		var astar := AStarGrid2D.new()
		astar.region = Rect2i(0, 0, 80, 80)
		astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
		astar.update()
		var trees := 0
		for y in 80:
			for x in 80:
				var ch: String = rows[y][x]
				astar.set_point_solid(Vector2i(x, y), ch == "#" or ch == "T" or ch == "R")
				if ch == "T":
					trees += 1
		tree_ratio += trees / 6400.0
		var spawn := Vector2i(data.player_spawn[0], data.player_spawn[1])
		if astar.is_point_solid(spawn):
			failures += 1
			print("FALLA spawn bloqueado, semilla ", s)
		for c in data.camps:
			var cell := Vector2i(c.x, c.y)
			if astar.is_point_solid(cell) or astar.get_id_path(spawn, cell).is_empty():
				failures += 1
				print("FALLA campamento inalcanzable, semilla ", s, " en ", cell)
	var a: Dictionary = Gen.new().generate(42)
	var b: Dictionary = Gen.new().generate(42)
	var c: Dictionary = Gen.new().generate(43)
	if a.rows != b.rows:
		failures += 1
		print("FALLA: la misma semilla dio mapas distintos")
	if a.rows == c.rows:
		failures += 1
		print("FALLA: semillas distintas dieron el mismo mapa")
	if Gen.new().generate().rows == Gen.new().generate().rows:
		failures += 1
		print("FALLA: sin semilla repitió el mapa")
	var ms := Time.get_ticks_msec() - t0
	print("%d mapas en %d ms | árboles promedio %.1f%% | fallas: %d" % [SEEDS, ms, tree_ratio / SEEDS * 100.0, failures])
	quit(1 if failures > 0 else 0)
