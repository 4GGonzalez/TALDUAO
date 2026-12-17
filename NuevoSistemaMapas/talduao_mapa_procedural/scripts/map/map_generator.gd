class_name MapGenerator
extends RefCounted
## Genera mapas aleatorios en el mismo formato que el JSON de IsoMap.
## Caracteres: # muro, T árbol, R roca, . pasto, , tierra.
##
## Uso:
##   var data := MapGenerator.new().generate()        # mapa distinto cada vez
##   var data := MapGenerator.new().generate(12345)   # misma semilla = mismo mapa
##   iso_map.load_data(data)

const GRASS := 0
const TREE := 1
const ROCK := 2
const DIRT := 3
const WALL := 4
const CHARS := [".", "T", "R", ",", "#"]
const DIRS := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]

var map_name := "Tierras de campamentos"
var width := 80
var height := 80
var camp_count := 14
var camp_min_gap := 12.0  ## distancia mínima entre campamentos
var spawn_min_gap := 14.0  ## distancia mínima del campamento al punto de inicio
var forest_threshold := 0.0  ## más bajo = más bosque (0.0 ≈ 49% árboles)
var tree_scatter := 0.04  ## árboles sueltos fuera de los bosques
var rock_chance := 0.015
var extra_links := 3  ## caminos extra, para que haya rutas alternativas
var zone_count := 5  ## anillos de dificultad desde el inicio (0 = el más fácil)

var _rng := RandomNumberGenerator.new()
var _grid := PackedByteArray()


func generate(seed_value := 0) -> Dictionary:
	if seed_value == 0:
		_rng.randomize()
		seed_value = maxi(_rng.randi(), 1)  # nunca 0: 0 significa "semilla nueva"
	_rng.seed = seed_value
	_grid.resize(width * height)
	_fill_terrain(seed_value)
	var spawn := _pick_spawn()
	_clear_disc(spawn, 3, GRASS)
	var camps := _place_camps(spawn)
	var points: Array[Vector2i] = [spawn]
	points.append_array(camps)
	_connect(points)
	_remove_unreachable(spawn)
	return _to_data(seed_value, spawn, camps)


func _fill_terrain(seed_value: int) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.09
	for y in height:
		for x in width:
			var cell := GRASS
			if x == 0 or y == 0 or x == width - 1 or y == height - 1:
				cell = WALL
			elif noise.get_noise_2d(x, y) > forest_threshold or _rng.randf() < tree_scatter:
				cell = TREE
			elif _rng.randf() < rock_chance:
				cell = ROCK
			_grid[y * width + x] = cell


## El inicio queda cerca de un borde al azar.
func _pick_spawn() -> Vector2i:
	var margin := 8
	var along_x := _rng.randi_range(margin, width - 1 - margin)
	var along_y := _rng.randi_range(margin, height - 1 - margin)
	match _rng.randi_range(0, 3):
		0:
			return Vector2i(along_x, margin)
		1:
			return Vector2i(along_x, height - 1 - margin)
		2:
			return Vector2i(margin, along_y)
		_:
			return Vector2i(width - 1 - margin, along_y)


func _place_camps(spawn: Vector2i) -> Array[Vector2i]:
	var camps: Array[Vector2i] = []
	var tries := 0
	while camps.size() < camp_count and tries < 3000:
		tries += 1
		var c := Vector2i(_rng.randi_range(6, width - 7), _rng.randi_range(6, height - 7))
		if Vector2(c).distance_to(Vector2(spawn)) < spawn_min_gap:
			continue
		var far_enough := true
		for other in camps:
			if Vector2(c).distance_to(Vector2(other)) < camp_min_gap:
				far_enough = false
				break
		if not far_enough:
			continue
		camps.append(c)
		_clear_disc(c, _rng.randi_range(2, 3), GRASS)
	return camps


## Une el inicio y los campamentos con un árbol de caminos mínimo, más algunos extras.
func _connect(points: Array[Vector2i]) -> void:
	var linked: Array[int] = [0]
	var pending: Array[int] = []
	for i in range(1, points.size()):
		pending.append(i)
	while not pending.is_empty():
		var best := INF
		var best_a := 0
		var best_b := pending[0]
		for a in linked:
			for b in pending:
				var d := Vector2(points[a]).distance_squared_to(Vector2(points[b]))
				if d < best:
					best = d
					best_a = a
					best_b = b
		_carve_path(points[best_a], points[best_b])
		linked.append(best_b)
		pending.erase(best_b)
	for i in extra_links:
		var a := _rng.randi_range(0, points.size() - 1)
		var b := _rng.randi_range(0, points.size() - 1)
		if a != b and Vector2(points[a]).distance_to(Vector2(points[b])) < 30.0:
			_carve_path(points[a], points[b])


## Camino sinuoso: avanza hacia el destino pero con desvíos al azar.
func _carve_path(from: Vector2i, to: Vector2i) -> void:
	var pos := from
	var guard := (width + height) * 20
	while pos != to and guard > 0:
		guard -= 1
		_paint_dirt(pos)
		var delta := to - pos
		var step := Vector2i.ZERO
		if _rng.randf() < 0.2:
			step = DIRS[_rng.randi_range(0, 3)]
		elif _rng.randf() * (absi(delta.x) + absi(delta.y)) < absi(delta.x):
			step = Vector2i(signi(delta.x), 0)
		else:
			step = Vector2i(0, signi(delta.y))
		if _inside(pos + step):
			pos += step
	# Si por mala suerte no llegó, termina en línea recta (nunca queda un campamento aislado).
	while pos != to:
		_paint_dirt(pos)
		pos += Vector2i(signi(to.x - pos.x), 0) if pos.x != to.x else Vector2i(0, signi(to.y - pos.y))
	_paint_dirt(to)


func _paint_dirt(cell: Vector2i) -> void:
	if _inside(cell):
		_grid[cell.y * width + cell.x] = DIRT
	if _rng.randf() < 0.35:  # a veces el camino se ensancha
		var side: Vector2i = cell + DIRS[_rng.randi_range(0, 3)]
		if _inside(side):
			_grid[side.y * width + side.x] = DIRT


## Todo lo caminable que no se alcanza desde el inicio se rellena de árboles.
func _remove_unreachable(spawn: Vector2i) -> void:
	var seen := PackedByteArray()
	seen.resize(width * height)
	var stack: Array[Vector2i] = [spawn]
	seen[spawn.y * width + spawn.x] = 1
	while not stack.is_empty():
		var c: Vector2i = stack.pop_back()
		for d: Vector2i in DIRS:
			var n := c + d
			if not _inside(n):
				continue
			var i := n.y * width + n.x
			if seen[i] == 1 or not _is_open(_grid[i]):
				continue
			seen[i] = 1
			stack.append(n)
	for i in width * height:
		if _is_open(_grid[i]) and seen[i] == 0:
			_grid[i] = TREE


func _clear_disc(center: Vector2i, radius: int, ground: int) -> void:
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			if dx * dx + dy * dy > radius * radius + 1:
				continue
			var c := center + Vector2i(dx, dy)
			if _inside(c):
				_grid[c.y * width + c.x] = ground


func _inside(c: Vector2i) -> bool:
	return c.x > 0 and c.y > 0 and c.x < width - 1 and c.y < height - 1


func _is_open(cell: int) -> bool:
	return cell == GRASS or cell == DIRT


func _to_data(seed_value: int, spawn: Vector2i, camps: Array[Vector2i]) -> Dictionary:
	var rows := []
	for y in height:
		var line := ""
		for x in width:
			line += CHARS[_grid[y * width + x]]
		rows.append(line)
	var farthest := 1.0
	for c in camps:
		farthest = maxf(farthest, Vector2(c).distance_to(Vector2(spawn)))
	var camp_data := []
	for c in camps:
		var ratio := Vector2(c).distance_to(Vector2(spawn)) / farthest
		camp_data.append({"x": c.x, "y": c.y, "zone": mini(int(ratio * zone_count), zone_count - 1)})
	return {
		"name": map_name,
		"seed": seed_value,
		"rows": rows,
		"player_spawn": [spawn.x, spawn.y],
		"safe_zone": [spawn.x - 3, spawn.y - 3, 7, 7],
		"camps": camp_data,
	}
