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
		if rows.size() != 100 or rows[0].length() != 100:
			failures += 1
			print("FALLA tamaño, semilla ", s)
			continue
		var astar := AStarGrid2D.new()
		astar.region = Rect2i(0, 0, 100, 100)
		astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
		astar.update()
		var trees := 0
		for y in 100:
			for x in 100:
				var ch: String = rows[y][x]
				astar.set_point_solid(Vector2i(x, y), ch == "#" or ch == "T" or ch == "R")
				if ch == "T":
					trees += 1
		tree_ratio += trees / 10000.0
		if _tree_touches_path(rows, data.door):
			failures += 1
			print("FALLA: árbol o roca pegado al camino, semilla ", s)
		var spawn := Vector2i(data.player_spawn[0], data.player_spawn[1])
		if astar.is_point_solid(spawn):
			failures += 1
			print("FALLA spawn bloqueado, semilla ", s)
		if data.camps.size() != 24:
			failures += 1
			print("FALLA: ", data.camps.size(), " campamentos en vez de 24, semilla ", s)
		var boss := Vector2i(data.final_boss[0], data.final_boss[1])
		if absi(boss.x - spawn.x) < 55 or absi(boss.y - spawn.y) < 55:
			failures += 1
			print("FALLA: inicio y jefe final no están en esquinas opuestas, semilla ", s)
		if astar.is_point_solid(boss) or astar.get_id_path(spawn, boss).is_empty():
			failures += 1
			print("FALLA: jefe final inalcanzable, semilla ", s)
		_check_door(data, astar, spawn, boss, s)
		_check_bosses(data, s)
		_check_cabin(data, astar, spawn, s)
		_check_forest(data, s)
		var mains: Array = data.camps.filter(func(c): return c.main)
		if mains.size() < 6:
			failures += 1
			print("FALLA: solo ", mains.size(), " campamentos principales, semilla ", s)
		elif mains.map(func(c): return c.depth).min() > 0.3 or mains.map(func(c): return c.depth).max() < 0.5:
			failures += 1
			print("FALLA: la profundidad no recorre el camino principal, semilla ", s)
		for c in data.camps:
			if c.depth < 0.0 or c.depth > 1.0:
				failures += 1
				print("FALLA profundidad fuera de 0..1, semilla ", s)
			if c.steps <= 20 and Gen.level_for_camp(c.depth, c.steps) > 3.0:
				failures += 1
				print("FALLA: campamento cercano con nivel alto, semilla ", s)
			var cell := Vector2i(c.x, c.y)
			if astar.is_point_solid(cell) or astar.get_id_path(spawn, cell).is_empty():
				failures += 1
				print("FALLA campamento inalcanzable, semilla ", s, " en ", cell)
	if not (is_equal_approx(Gen.level_for_depth(0.0), 1.0) and is_equal_approx(Gen.level_for_depth(0.5), 6.5) and is_equal_approx(Gen.level_for_depth(1.0), 10.0)):
		failures += 1
		print("FALLA: curva de niveles (esperado 1 / 6,5 / 10)")
	var a: Dictionary = Gen.new().generate(42)
	var b: Dictionary = Gen.new().generate(42)
	var c: Dictionary = Gen.new().generate(43)
	if a.rows != b.rows:
		failures += 1
		print("FALLA: la misma semilla dio mapas distintos")
	if a.intermediate_bosses != b.intermediate_bosses or a.intermediate_bosses == c.intermediate_bosses:
		failures += 1
		print("FALLA: los jefes intermedios no son estables por semilla")
	if a.rows == c.rows:
		failures += 1
		print("FALLA: semillas distintas dieron el mismo mapa")
	if Gen.new().generate().rows == Gen.new().generate().rows:
		failures += 1
		print("FALLA: sin semilla repitió el mapa")
	var ms := Time.get_ticks_msec() - t0
	print("%d mapas en %d ms | árboles promedio %.1f%% | fallas: %d (puerta: %d)" % [SEEDS, ms, tree_ratio / SEEDS * 100.0, failures, _door_failures])
	print("modelos de árbol dibujados: %d en promedio, %d como máximo | casillas de árbol que bloquean: %d en promedio" % [_forest_total / SEEDS, _forest_max, _tree_cells_total / SEEDS])
	quit(1 if failures + _door_failures > 0 else 0)


## Algún árbol o roca en una casilla vecina (también en diagonal) a una casilla de camino.
func _tree_touches_path(rows: Array, door: Dictionary) -> bool:
	for y in range(1, 99):
		for x in range(1, 99):
			if rows[y][x] != ",":
				continue
			var near_barrier: bool = absi(y - door.y) <= 3 if door.axis == "z" else absi(x - door.x) <= 3
			if near_barrier:
				continue  # junto a la barrera de la puerta los árboles son a propósito
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var near: String = rows[y + dy][x + dx]
					if near == "T" or near == "R":
						return true
	return false


var _door_failures := 0


## La puerta es el único paso al jefe final: cerrada, el jefe y lo de atrás son inalcanzables; abierta, todo se alcanza.
func _check_door(data: Dictionary, astar: AStarGrid2D, spawn: Vector2i, boss: Vector2i, s: int) -> void:
	var door := Vector2i(data.door.x, data.door.y)
	var spread := Vector2i(1, 0) if data.door.axis == "z" else Vector2i(0, 1)  # la puerta se extiende a lo ancho del camino
	var half: int = data.door.width / 2
	var cells: Array[Vector2i] = []
	for k in range(-half, half + 1):
		cells.append(door + spread * k)
	for cell in cells:
		if astar.is_point_solid(cell):
			_fail("puerta sobre una casilla bloqueada", s)
			return
	# Corredor de data.door.width casillas: justo al lado hay árbol o roca.
	for sign in [1, -1]:
		if not astar.is_point_solid(door + spread * ((half + 1) * sign)):
			_fail("el corredor de la puerta es más ancho que %d casillas" % data.door.width, s)
	if data.door.depth < 0.25 or data.door.depth > 0.75:
		_fail("puerta fuera de la profundidad 0,25 a 0,75 (%.2f)" % data.door.depth, s)
	for cell in cells:
		astar.set_point_solid(cell, true)  # puerta cerrada
	if not astar.get_id_path(spawn, boss).is_empty():
		_fail("con la puerta cerrada el jefe final se alcanza igual (atajo)", s)
	var behind := 0
	var intermediate_candidates := 0
	for c in data.camps:
		var cell := Vector2i(c.x, c.y)
		var reachable := not astar.get_id_path(spawn, cell).is_empty()
		if c.behind and reachable:
			_fail("campamento de atrás alcanzable con la puerta cerrada en %s" % cell, s)
		if not c.behind:
			if not reachable:
				_fail("campamento de adelante inalcanzable en %s" % cell, s)
			if c.depth >= 0.15:  # ventana ensanchada del diseño (0,30 normal)
				intermediate_candidates += 1
		else:
			behind += 1
	if intermediate_candidates < 2:
		_fail("menos de 2 campamentos válidos para jefes intermedios (%d)" % intermediate_candidates, s)
	if behind < 3:
		_fail("menos de 3 campamentos detrás de la puerta (%d)" % behind, s)
	for cell in cells:
		astar.set_point_solid(cell, false)  # puerta abierta
	if astar.get_id_path(spawn, boss).is_empty():
		_fail("con la puerta abierta el jefe final es inalcanzable", s)
	for c in data.camps:
		if astar.get_id_path(spawn, Vector2i(c.x, c.y)).is_empty():
			_fail("campamento inalcanzable con la puerta abierta en (%d, %d)" % [c.x, c.y], s)


func _fail(text: String, s: int) -> void:
	_door_failures += 1
	print("FALLA puerta: ", text, ", semilla ", s)


## Dos jefes intermedios por semilla, adelante de la puerta y separados entre sí.
func _check_bosses(data: Dictionary, s: int) -> void:
	var bosses: Array = data.camps.filter(func(c): return c.has("boss_id"))
	if bosses.size() != 2 or data.intermediate_bosses.size() != 2:
		_fail("no hay 2 jefes intermedios (%d)" % bosses.size(), s)
		return
	for b in bosses:
		if b.behind:
			_fail("jefe intermedio detrás de la puerta en (%d, %d)" % [b.x, b.y], s)
	if Vector2(bosses[0].x, bosses[0].y).distance_to(Vector2(bosses[1].x, bosses[1].y)) < 10.0:  # lo preferido es 20; nunca menos de 10 (separación mínima entre campamentos)
		_fail("jefes intermedios demasiado cerca", s)
	if bosses[0].boss_id == bosses[1].boss_id:
		_fail("jefes intermedios con el mismo id", s)


var _cabin_missing := 0
var _forest_total := 0
var _forest_max := 0
var _tree_cells_total := 0


## El bosque se dibuja con pocos árboles grandes: cada casilla de árbol queda tapada y los troncos van sobre árboles.
func _check_forest(data: Dictionary, s: int) -> void:
	var spots: Array = data.trees
	_forest_total += spots.size()
	_forest_max = maxi(_forest_max, spots.size())
	var covered := {}
	for spot: Vector2i in spots:
		if data.rows[spot.y][spot.x] != "T":
			_fail("un tronco fuera de una casilla de árbol en %s" % spot, s)
		for dy in range(-Forest.COVER, Forest.COVER + 1):
			for dx in range(-Forest.COVER, Forest.COVER + 1):
				covered[spot + Vector2i(dx, dy)] = true
	var trees := 0
	for y in data.rows.size():
		for x in String(data.rows[y]).length():
			if data.rows[y][x] == "T":
				trees += 1
				if not covered.has(Vector2i(x, y)):
					_fail("casilla de árbol sin árbol dibujado en (%d, %d)" % [x, y], s)
					return
	_tree_cells_total += trees
	if spots.size() > 1000:
		_fail("demasiados árboles dibujados: %d" % spots.size(), s)


## La cabaña existe, está del lado del inicio, sobre terreno libre, y bloqueada no aísla nada.
func _check_cabin(data: Dictionary, astar: AStarGrid2D, spawn: Vector2i, s: int) -> void:
	if data.cabin.is_empty():
		_cabin_missing += 1
		if _cabin_missing > 3:  # raro pero posible; no más de unas pocas semillas en 300
			_fail("sin cabaña en demasiadas semillas", s)
		return
	if not Gen.CABIN_ROTATIONS.has(data.cabin.rot):
		_fail("la cabaña no mira en diagonal hacia abajo (giro %d)" % data.cabin.rot, s)
	if not [Vector2i(0, 1), Vector2i(1, 0)].has(Gen.cabin_front(data.cabin.rot)):
		_fail("el frente de la cabaña no va a +Z ni a +X", s)
	var anchor := Vector2i(data.cabin.x, data.cabin.y)
	var cells := Gen.cabin_cells(anchor, data.cabin.rot)
	for cell in cells:
		if astar.is_point_solid(cell):
			_fail("la cabaña pisa un árbol, roca o muro en %s" % cell, s)
			return
		if Vector2i(data.door.x, data.door.y).distance_to(cell) < 6:
			_fail("la cabaña pegada a la puerta", s)
	for cell in cells:
		astar.set_point_solid(cell, true)
	for c in data.camps:
		if not c.behind and astar.get_id_path(spawn, Vector2i(c.x, c.y)).is_empty():
			_fail("con la cabaña, campamento de adelante inalcanzable en (%d, %d)" % [c.x, c.y], s)
	for cell in cells:
		astar.set_point_solid(cell, false)
