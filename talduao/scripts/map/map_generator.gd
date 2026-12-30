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
var width := 100
var height := 100
var camp_count := 24  ## total (principales + de rama)
var main_camp_count := 10  ## campamentos sobre el camino principal
var main_waypoints := 7  ## puntos intermedios del camino principal
var main_sway := 28.0  ## cuánto se desvía el camino principal de la diagonal
var boss_min_gap := 10.0  ## distancia mínima de un campamento al jefe final
var camp_min_gap := 14.0  ## distancia mínima entre campamentos
var spawn_min_gap := 14.0  ## distancia mínima del campamento al punto de inicio
var forest_threshold := 0.0  ## más bajo = más bosque (0.0 ≈ 49% árboles)
var tree_scatter := 0.04  ## árboles sueltos fuera de los bosques
var rock_chance := 0.015
var extra_links := 3  ## caminos extra; solo entre puntos del mismo lado de la puerta
var door_width := 3  ## casillas de ancho del corredor y de la puerta (impar)
var intermediate_bosses := 2  ## jefes intermedios (adelante de la puerta)
var boss_min_distance := 28.0  ## distancia mínima entre los jefes intermedios
var band_half := 2  ## la barrera de árboles de la puerta mide 2 * band_half + 1 casillas de grosor
var path_clearance := 1  ## casillas libres de árboles a cada lado del camino (1 = pasillo de 3 como mínimo)
var zone_count := 5  ## anillos de dificultad desde el inicio (0 = el más fácil)

var _rng := RandomNumberGenerator.new()
var _grid := PackedByteArray()
var _horizontal := true  ## la barrera de la puerta corre de lado a lado (true) o de arriba a abajo (false)
var _band_pos := 0  ## posición de la barrera en el eje que la cruza
var _rng_seed_cabin := 0
var _door_along := 0  ## posición de la puerta a lo largo de la barrera


func generate(seed_value := 0) -> Dictionary:
	if seed_value == 0:
		_rng.randomize()
		seed_value = maxi(_rng.randi(), 1)  # nunca 0: 0 significa "semilla nueva"
	_rng.seed = seed_value
	_rng_seed_cabin = seed_value + 9001  # corriente propia
	_grid.resize(width * height)
	_fill_terrain(seed_value)
	var corners := _pick_corners()
	var spawn: Vector2i = corners[0]
	var boss: Vector2i = corners[1]
	_clear_disc(spawn, 3, GRASS)
	_clear_disc(boss, 4, GRASS)
	_plan_door(spawn, boss)
	# Camino principal: del inicio al jefe final, con desvíos, pasando por el corredor de la puerta.
	var main_path := _carve_main_path(spawn, boss)
	var main_camps := _place_main_camps(main_path, spawn, boss)
	var branch_camps := _place_branch_camps(spawn, boss, main_camps)
	var points: Array[Vector2i] = [spawn, boss]
	points.append_array(main_camps)
	points.append_array(branch_camps)
	_connect(points, 2 + main_camps.size())
	_widen_paths()
	var cabin := _place_cabin(spawn, main_camps + branch_camps)
	_seal_barrier()
	_remove_unreachable(spawn)
	var trees := _trim_trees()
	var data := _to_data(seed_value, spawn, boss, main_camps, branch_camps)
	data["cabin"] = cabin
	data["trees"] = trees
	data["barrier"] = _barrier_data(seed_value)
	return data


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


## El inicio y el jefe final quedan en esquinas opuestas (la esquina la decide la semilla).
func _pick_corners() -> Array[Vector2i]:
	var near := 8 + _rng.randi_range(0, 3)
	var far_x := width - 1 - (8 + _rng.randi_range(0, 3))
	var far_y := height - 1 - (8 + _rng.randi_range(0, 3))
	var corners: Array[Vector2i] = [Vector2i(near, near), Vector2i(far_x, near), Vector2i(near, far_y), Vector2i(far_x, far_y)]
	var first := _rng.randi_range(0, 3)
	return [corners[first], corners[3 - first]]  # 0-3 y 1-2 son opuestas


## Decide dónde va la barrera de la puerta: una franja de árboles de lado a lado del mapa, a mitad
## de camino entre el inicio y el jefe final, con un único hueco (el corredor de la puerta, de door_width casillas).
func _plan_door(spawn: Vector2i, boss: Vector2i) -> void:
	_horizontal = _rng.randi_range(0, 1) == 0
	var a_spawn := _across(spawn)
	var a_boss := _across(boss)
	_band_pos = roundi(lerpf(a_spawn, a_boss, _rng.randf_range(0.45, 0.55)))
	var limit := width if _horizontal else height
	_door_along = _rng.randi_range(18, limit - 19)


## Coordenada que cruza la barrera (y si la barrera es horizontal, x si es vertical).
func _across(c: Vector2i) -> int:
	return c.y if _horizontal else c.x


func _along(c: Vector2i) -> int:
	return c.x if _horizontal else c.y


func _cell_at(across: int, along: int) -> Vector2i:
	return Vector2i(along, across) if _horizontal else Vector2i(across, along)


func _in_band(c: Vector2i) -> bool:
	return absi(_across(c) - _band_pos) <= band_half


## Lado de la barrera: -1 o 1 (el que se parece al inicio se llama "adelante").
func _side(c: Vector2i) -> int:
	return signi(_across(c) - _band_pos)


## Camino sinuoso del inicio al jefe final, pasando por puntos intermedios corridos hacia los costados
## y por el corredor de la puerta.
func _carve_main_path(spawn: Vector2i, boss: Vector2i) -> Array[Vector2i]:
	var line := Vector2(boss - spawn)
	var sideways := Vector2(-line.y, line.x).normalized()
	var front_sign := _side(spawn)
	var margin := band_half + 8  # el camino principal se mantiene lejos de la barrera, salvo en el corredor
	var front: Array[Vector2i] = [spawn]
	var back: Array[Vector2i] = []
	for k in range(1, main_waypoints + 1):
		var t := float(k) / float(main_waypoints + 1)
		var p := Vector2(spawn).lerp(Vector2(boss), t) + sideways * _rng.randf_range(-main_sway, main_sway)
		var cell := Vector2i(clampi(roundi(p.x), 6, width - 7), clampi(roundi(p.y), 6, height - 7))
		var base_across := roundi(lerpf(_across(spawn), _across(boss), t))
		var wanted_side := front_sign if signi(base_across - _band_pos) == front_sign else -front_sign
		var across := _across(cell)
		if wanted_side * (across - _band_pos) < margin:
			across = _band_pos + wanted_side * margin
		cell = _cell_at(clampi(across, 6, (height if _horizontal else width) - 7), _along(cell))
		if wanted_side == front_sign:
			front.append(cell)
		else:
			back.append(cell)
	var entry := _cell_at(_band_pos + front_sign * (band_half + 1), _door_along)
	var exit_cell := _cell_at(_band_pos - front_sign * (band_half + 1), _door_along)
	front.append(entry)
	back.insert(0, exit_cell)
	back.append(boss)
	var path: Array[Vector2i] = []
	for i in range(front.size() - 1):
		path.append_array(_carve_path(front[i], front[i + 1]))
	# Corredor de la puerta: recto (el ancho lo abre _seal_barrier).
	var step := -front_sign
	for k in range(band_half * 2 + 2):
		var c := _cell_at(_across(entry) + step * k, _door_along)
		_grid[c.y * width + c.x] = DIRT
		path.append(c)
	for i in range(back.size() - 1):
		path.append_array(_carve_path(back[i], back[i + 1]))
	return path


## Campamentos principales: repartidos a lo largo del camino principal, sin pisar el inicio ni el jefe final.
func _place_main_camps(path: Array[Vector2i], spawn: Vector2i, boss: Vector2i) -> Array[Vector2i]:
	var camps: Array[Vector2i] = []
	var step := float(path.size()) / float(main_camp_count + 1)
	for i in main_camp_count:
		var target := roundi(step * (i + 1))
		for shift in range(0, path.size()):  # busca cerca de lo ideal y, si no entra, cada vez más lejos
			var found := false
			for sign in [1, -1]:
				var index := clampi(target + shift * sign, 0, path.size() - 1)
				var c := path[index]
				if _camp_fits(c, camps, spawn, boss):
					camps.append(c)
					_clear_disc(c, _rng.randi_range(2, 3), GRASS)
					found = true
					break
			if found:
				break
	return camps


## Campamentos de rama: al azar, para completar camp_count. Después se unen a un punto de su mismo lado.
func _place_branch_camps(spawn: Vector2i, boss: Vector2i, main_camps: Array[Vector2i]) -> Array[Vector2i]:
	var all: Array[Vector2i] = main_camps.duplicate()
	var branches: Array[Vector2i] = []
	var tries := 0
	while all.size() < camp_count and tries < 3000:
		tries += 1
		var c := Vector2i(_rng.randi_range(6, width - 7), _rng.randi_range(6, height - 7))
		if not _camp_fits(c, all, spawn, boss):
			continue
		all.append(c)
		branches.append(c)
		_clear_disc(c, _rng.randi_range(2, 3), GRASS)
	return branches


func _camp_fits(c: Vector2i, camps: Array[Vector2i], spawn: Vector2i, boss: Vector2i) -> bool:
	if Vector2(c).distance_to(Vector2(spawn)) < spawn_min_gap or Vector2(c).distance_to(Vector2(boss)) < boss_min_gap:
		return false
	if absi(_across(c) - _band_pos) <= band_half + 3:
		return false  # lejos de la barrera de la puerta
	for other in camps:
		if Vector2(c).distance_to(Vector2(other)) < camp_min_gap:
			return false
	return true


## Une cada campamento de rama al punto ya unido más cercano DEL MISMO LADO de la puerta (árbol de
## caminos mínimo). Los primeros `linked_count` puntos (inicio, jefe final y campamentos principales)
## ya están unidos por el camino principal. Después, algunos caminos extra, también del mismo lado:
## un camino que cruce la barrera sería un atajo que esquiva la puerta.
func _connect(points: Array[Vector2i], linked_count: int) -> void:
	var linked: Array[int] = []
	var pending: Array[int] = []
	for i in points.size():
		if i < linked_count:
			linked.append(i)
		else:
			pending.append(i)
	while not pending.is_empty():
		var best := INF
		var best_a := 0
		var best_b := pending[0]
		for a in linked:
			for b in pending:
				if _side(points[a]) != _side(points[b]):
					continue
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
		if a != b and _side(points[a]) == _side(points[b]) and Vector2(points[a]).distance_to(Vector2(points[b])) < 30.0:
			_carve_path(points[a], points[b])


## Camino sinuoso: avanza hacia el destino pero con desvíos al azar.
func _carve_path(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var pos := from
	var guard := (width + height) * 20
	while pos != to and guard > 0:
		guard -= 1
		_paint_dirt(pos)
		cells.append(pos)
		var delta := to - pos
		var step := Vector2i.ZERO
		if _rng.randf() < 0.2:
			step = DIRS[_rng.randi_range(0, 3)]
		elif _rng.randf() * (absi(delta.x) + absi(delta.y)) < absi(delta.x):
			step = Vector2i(signi(delta.x), 0)
		else:
			step = Vector2i(0, signi(delta.y))
		if _inside(pos + step) and not _in_band(pos + step):  # nunca entra en la barrera de la puerta
			pos += step
	# Si por mala suerte no llegó, termina en línea recta (nunca queda un campamento aislado).
	while pos != to:
		_paint_dirt(pos)
		cells.append(pos)
		pos += Vector2i(signi(to.x - pos.x), 0) if pos.x != to.x else Vector2i(0, signi(to.y - pos.y))
	_paint_dirt(to)
	cells.append(to)
	return cells


func _paint_dirt(cell: Vector2i) -> void:
	if _inside(cell):
		_grid[cell.y * width + cell.x] = DIRT
	if _rng.randf() < 0.35:  # a veces el camino se ensancha
		var side: Vector2i = cell + DIRS[_rng.randi_range(0, 3)]
		if _inside(side):
			_grid[side.y * width + side.x] = DIRT


## Los árboles y rocas no quedan pegados al camino: alrededor de cada casilla de tierra queda
## pasto libre, así entre un árbol y el del otro lado hay al menos 3 casillas.
func _widen_paths() -> void:
	var dirt: Array[Vector2i] = []
	for y in height:
		for x in width:
			if _grid[y * width + x] == DIRT:
				dirt.append(Vector2i(x, y))
	for c in dirt:
		for dy in range(-path_clearance, path_clearance + 1):
			for dx in range(-path_clearance, path_clearance + 1):
				var n := c + Vector2i(dx, dy)
				if _inside(n) and (_grid[n.y * width + n.x] == TREE or _grid[n.y * width + n.x] == ROCK):
					_grid[n.y * width + n.x] = GRASS


## Terreno que ocupa la casa (assets/models/casa_abandonada_lite.glb) con el ancla en `anchor` (el centro del
## piso), más `margin` casillas alrededor: cuerpo, porche y rampa de entrada, 9 x 7 casillas (ver CabinLayout).
## `rot` es la vista de la casa: con 0 el frente (puerta) mira a +Z; con 1, a +X.
static func cabin_cells(anchor: Vector2i, rot: int, margin := 0) -> Array[Vector2i]:
	return CabinLayout.footprint(anchor, rot, margin)


## Hacia dónde mira el frente (la puerta) de la casa: +Z con 0, +X con 1.
static func cabin_front(rot: int) -> Vector2i:
	return Vector2i(0, 1) if rot == 0 else Vector2i(1, 0)


## Giros posibles de la cabaña. La cámara isométrica mira desde +X +Z, así que el frente (la puerta) solo
## puede ir a +Z (0: en pantalla, diagonal abajo a la izquierda) o a +X (1: diagonal abajo a la derecha).
const CABIN_ROTATIONS := [0, 1]


## Una cabaña cerca del inicio, en un claro, con el frente (la puerta) hacia el lado del inicio, de las dos direcciones permitidas. Va del lado de adelante de la
## puerta, sin pisar caminos, campamentos ni la barrera. Devuelve {} si no encontró lugar.
func _place_cabin(spawn: Vector2i, camps: Array[Vector2i]) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = _rng_seed_cabin
	for attempt in 600:
		var anchor := Vector2i(rng.randi_range(8, width - 9), rng.randi_range(8, height - 9))
		var distance := Vector2(anchor).distance_to(Vector2(spawn))
		if distance < 12.0 or distance > 40.0 or _side(anchor) != _side(spawn) or absi(_across(anchor) - _band_pos) < band_half + 12:
			continue
		var best_rot := 0
		var best_dot := -INF
		for rot in CABIN_ROTATIONS:
			var dot := Vector2(cabin_front(rot)).dot(Vector2(spawn - anchor).normalized())
			if dot > best_dot:
				best_dot = dot
				best_rot = rot
		var ok := true
		for cell in cabin_cells(anchor, best_rot, 1):  # el cuerpo y 1 casilla alrededor: sin camino ni muro
			if not _inside(cell) or _grid[cell.y * width + cell.x] == DIRT or _grid[cell.y * width + cell.x] == WALL:
				ok = false
				break
		if not ok:
			continue
		for camp in camps:
			if Vector2(camp).distance_to(Vector2(anchor)) < 9.0:
				ok = false
				break
		if not ok:
			continue
		for cell in cabin_cells(anchor, best_rot, 3):  # claro de 3 casillas alrededor (también el porche)
			if _inside(cell) and (_grid[cell.y * width + cell.x] == TREE or _grid[cell.y * width + cell.x] == ROCK):
				_grid[cell.y * width + cell.x] = GRASS
		return {"x": anchor.x, "y": anchor.y, "rot": best_rot}
	return {}


## La barrera de la puerta: toda la franja es árbol de lado a lado, salvo el corredor de `door_width` casillas.
## Se arma al final para que el ensanchado de caminos no la abra.
func _seal_barrier() -> void:
	var limit := width if _horizontal else height
	for along in range(1, limit - 1):
		for offset in range(-band_half, band_half + 1):
			var c := _cell_at(_band_pos + offset, along)
			_grid[c.y * width + c.x] = DIRT if absi(along - _door_along) <= door_width / 2 else TREE


## La frontera entre las dos zonas. Se separa lo lógico de lo visual:
##  - "wall": una línea CONTINUA de casillas (4 vecinas entre sí) que ningún cuerpo atraviesa; es el cierre de
##    verdad y no depende de los árboles. Corre dentro de la franja lógica y ondula suavemente (seno + ruido
##    de la semilla), pero recta junto al corredor de la puerta, para empalmar con la puerta de troncos.
##  - "band": todas las casillas de la franja lógica (para los caminos de los enemigos); no se dibujan árboles
##    en cada una, solo los de "trees" y "rocks".
##  - "trees" / "rocks": lo que se ve, en posiciones del mundo Vector3(x, z, escala): 1 o 2 filas escalonadas
##    a lo largo de la línea (~18 % rocas), con desplazamiento y giro marcados, algunos sueltos a 1 a 3 casillas
##    hacia afuera o adentro (solo sobre casillas de árbol, sin tapar caminos) y 2 rocas grandes que enmarcan
##    la puerta.
func _barrier_data(seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 777
	var limit := width if _horizontal else height
	var phase_a := rng.randf() * TAU
	var phase_b := rng.randf() * TAU
	var straight := door_width / 2 + 4  # casillas rectas a cada lado del corredor
	var offsets := {}  # along -> desplazamiento (en casillas) de la línea respecto del centro de la franja
	for along in range(1, limit - 1):
		var gap := absf(along + 0.5 - (_door_along + 0.5)) - straight
		var ease := clampf(gap / 6.0, 0.0, 1.0)
		offsets[along] = (sin(along * 0.19 + phase_a) * 0.9 + sin(along * 0.47 + phase_b) * 0.4) * ease
	var band: Array[Vector2i] = []
	var wall: Array[Vector2i] = []
	var previous := -1000
	for along in range(1, limit - 1):
		for offset in range(-band_half, band_half + 1):
			var cell := _cell_at(_band_pos + offset, along)
			if _grid[cell.y * width + cell.x] == TREE:
				band.append(cell)
		if absi(along - _door_along) <= door_width / 2:
			previous = -1000
			continue  # el corredor lo cierra la puerta de troncos
		var across := floori(_band_pos + 0.5 + offsets[along])
		var low := across if previous == -1000 else mini(across, previous)
		var high := across if previous == -1000 else maxi(across, previous)
		for a in range(low, high + 1):
			wall.append(_cell_at(a, along))
		previous = across
	var trees: Array[Vector3] = []
	var rocks: Array[Vector3] = []
	var door_center := _door_along + 0.5
	var along_pos := 1.5
	while along_pos < limit - 1.0:
		var gap := absf(along_pos - door_center)
		if gap > door_width / 2.0 + 0.9:  # fuera del corredor (+ margen)
			var rows := 1 if rng.randf() < 0.55 else 2
			for row in rows:
				var line := _band_pos + 0.5 + _offset_at(offsets, along_pos)
				var across_pos := line + (rng.randf_range(0.2, 0.6) * (1.0 if (int(along_pos * 3) + row) % 2 == 0 else -1.0)) + (row * 0.9 * (1.0 if rng.randf() < 0.5 else -1.0))
				across_pos += rng.randf_range(-0.3, 0.3)
				var along_jitter := along_pos + rng.randf_range(-0.4, 0.4)
				var world := _world_xz(across_pos, along_jitter)
				_add_barrier_item(world, trees, rocks, rng, 1.0)
			# sueltos hacia afuera o adentro de la barrera: solo sobre casillas de árbol (no tapan caminos)
			if rng.randf() < 0.28 and gap > door_width / 2.0 + 3.0:
				var away := rng.randf_range(1.0, 3.0) * (1.0 if rng.randf() < 0.5 else -1.0)
				var scattered := _world_xz(_band_pos + 0.5 + away, along_pos + rng.randf_range(-0.5, 0.5))
				var home := Vector2i(floori(scattered.x), floori(scattered.y))
				if _inside(home) and _grid[home.y * width + home.x] == TREE:
					_add_barrier_item(scattered, trees, rocks, rng, 1.0)
		along_pos += rng.randf_range(1.5, 2.3)  # espaciado según el ancho de copa: se cierra a la vista con pocos
	# Las dos rocas grandes que enmarcan la puerta
	for side in [-1.0, 1.0]:
		var framing := _world_xz(_band_pos + 0.5, door_center + side * (door_width / 2.0 + 0.9))
		rocks.append(Vector3(framing.x, framing.y, 1.6))
	return {"band": band, "wall": wall, "trees": trees, "rocks": rocks}


func _offset_at(offsets: Dictionary, along_pos: float) -> float:
	var key := floori(along_pos)
	return float(offsets.get(key, 0.0))


## Posición del mundo (x, z) de un punto con `across` (cruza la barrera) y `along` (a lo largo de ella).
func _world_xz(across_pos: float, along_pos: float) -> Vector2:
	return Vector2(along_pos, across_pos) if _horizontal else Vector2(across_pos, along_pos)


func _add_barrier_item(world: Vector2, trees: Array[Vector3], rocks: Array[Vector3], rng: RandomNumberGenerator, factor: float) -> void:
	if rng.randf() < 0.14:  # con las 2 rocas grandes de la puerta, el total queda cerca del 18 %
		rocks.append(Vector3(world.x, world.y, rng.randf_range(0.9, 1.3) * factor))
	else:
		trees.append(Vector3(world.x, world.y, rng.randf_range(1.05, 1.30) * factor))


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


## Achica la colisión de los árboles. Cada árbol dibujado (Forest.spots) tapa un cuadrado de 3 x 3
## casillas, pero su copa no llega a las esquinas: esas casillas bloqueaban sin que se viera nada. Acá se
## liberan las casillas de árbol del borde del bosque que quedan fuera de la cruz de su árbol (la casilla
## del tronco y sus 4 vecinas), siempre que no abran un hueco de lado a lado (no se libera una casilla con
## libres dos lados opuestos). La barrera de la puerta no se toca. Devuelve los troncos de los árboles.
func _trim_trees() -> Array[Vector2i]:
	var rows := []
	for y in height:
		var line := ""
		for x in width:
			line += CHARS[_grid[y * width + x]]
		rows.append(line)
	var spots := Forest.spots(rows)
	var core := {}
	for spot in spots:
		core[spot] = true
		for d: Vector2i in DIRS:
			core[spot + d] = true
	for y in range(1, height - 1):
		for x in range(1, width - 1):
			var cell := Vector2i(x, y)
			if _grid[y * width + x] != TREE or core.has(cell) or absi(_across(cell) - _band_pos) <= band_half + 1:
				continue
			var left := _is_open(_grid[y * width + x - 1])
			var right := _is_open(_grid[y * width + x + 1])
			var up := _is_open(_grid[(y - 1) * width + x])
			var down := _is_open(_grid[(y + 1) * width + x])
			if (left or right or up or down) and not (left and right) and not (up and down):
				_grid[y * width + x] = GRASS
	return spots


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


func _to_data(seed_value: int, spawn: Vector2i, boss: Vector2i, main_camps: Array[Vector2i], branch_camps: Array[Vector2i]) -> Dictionary:
	var camps: Array[Vector2i] = main_camps.duplicate()
	camps.append_array(branch_camps)
	var rows := []
	for y in height:
		var line := ""
		for x in width:
			line += CHARS[_grid[y * width + x]]
		rows.append(line)
	var walked := _walk_distances(spawn)
	var farthest := maxi(1, walked[boss.y * width + boss.x])  # profundidad 1 = el jefe final
	var door_cell := _cell_at(_band_pos, _door_along)
	var door_depth := clampf(float(walked[door_cell.y * width + door_cell.x]) / float(farthest), 0.0, 1.0)
	var camp_data := []
	for c in camps:
		var depth := clampf(float(walked[c.y * width + c.x]) / float(farthest), 0.0, 1.0)
		camp_data.append({"x": c.x, "y": c.y, "depth": depth, "steps": mini(walked[c.y * width + c.x], roundi(Vector2(c).distance_to(Vector2(spawn)) * 2.0)), "main": main_camps.has(c), "behind": _side(c) != _side(spawn), "zone": mini(int(depth * zone_count), zone_count - 1)})
	var boss_ids := _pick_intermediate_bosses(camp_data, door_depth, seed_value, spawn)
	return {
		"name": map_name,
		"seed": seed_value,
		"rows": rows,
		"player_spawn": [spawn.x, spawn.y],
		"safe_zone": [spawn.x - 3, spawn.y - 3, 7, 7],
		"final_boss": [boss.x, boss.y],
		"intermediate_bosses": boss_ids,
		"door": {"x": door_cell.x, "y": door_cell.y, "axis": "z" if _horizontal else "x", "width": door_width, "depth": door_depth},
		"camps": camp_data,
	}


## Elige los jefes intermedios: campamentos de adelante de la puerta (el lado del inicio), con profundidad
## desde 0,30 (si hay menos de 2, la ventana se ensancha a 0,15 y luego a 0), a distancia entre sí.
## Usa su propia corriente de azar: agregar sistemas no cambia las partidas guardadas.
## Marca cada campamento elegido con `boss_id` (estable: sale de la semilla y de su posición).
func _pick_intermediate_bosses(camp_data: Array, door_depth: float, seed_value: int, spawn: Vector2i) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 6007
	var candidates: Array = []
	# Lejos del inicio (el inicio es de nivel bajo); si no alcanza, se relaja la distancia y la ventana de profundidad.
	for far in [30.0, 20.0, 0.0]:
		for lower in [0.30, 0.15, 0.0]:
			candidates = camp_data.filter(func(c): return not c.behind and c.depth >= lower \
				and Vector2(c.x, c.y).distance_to(Vector2(spawn)) >= far)
			if candidates.size() >= intermediate_bosses:
				break
		if candidates.size() >= intermediate_bosses:
			break
	var chosen: Array = []
	if not candidates.is_empty():
		var first: Dictionary = candidates[rng.randi_range(0, candidates.size() - 1)]
		chosen.append(first)
		candidates.erase(first)
	while chosen.size() < intermediate_bosses and not candidates.is_empty():
		var wide: Array = camp_data.filter(func(c): return not c.behind and c != chosen[0] \
			and Vector2(c.x, c.y).distance_to(Vector2(spawn)) >= 18.0)
		var apart: Array = candidates.filter(func(c): return Vector2(c.x, c.y).distance_to(Vector2(chosen[0].x, chosen[0].y)) >= boss_min_distance)
		if apart.is_empty():  # ensancha el grupo: cualquier campamento de adelante, lejos del inicio
			apart = wide.filter(func(c): return Vector2(c.x, c.y).distance_to(Vector2(chosen[0].x, chosen[0].y)) >= boss_min_distance)
			candidates = wide if not wide.is_empty() else candidates
		var second: Dictionary
		if not apart.is_empty():
			second = apart[rng.randi_range(0, apart.size() - 1)]
		else:  # nadie a la distancia pedida: el más lejano
			second = candidates[0]
			for c: Dictionary in candidates:
				if Vector2(c.x, c.y).distance_to(Vector2(chosen[0].x, chosen[0].y)) > Vector2(second.x, second.y).distance_to(Vector2(chosen[0].x, chosen[0].y)):
					second = c
		chosen.append(second)
		candidates.erase(second)
	var ids: Array = []
	for camp: Dictionary in chosen:
		camp["boss_id"] = "jefe_%d_%d_%d" % [seed_value, camp.x, camp.y]
		ids.append(camp.boss_id)
	return ids


## Casillas caminadas desde el inicio (por los caminos reales, no en línea recta). -1 = inalcanzable.
func _walk_distances(spawn: Vector2i) -> PackedInt32Array:
	var dist := PackedInt32Array()
	dist.resize(width * height)
	dist.fill(-1)
	var queue: Array[Vector2i] = [spawn]
	dist[spawn.y * width + spawn.x] = 0
	var head := 0
	while head < queue.size():
		var c: Vector2i = queue[head]
		head += 1
		for d: Vector2i in DIRS:
			var n := c + d
			if not _inside(n):
				continue
			var i := n.y * width + n.x
			if dist[i] != -1 or not _is_open(_grid[i]):
				continue
			dist[i] = dist[c.y * width + c.x] + 1
			queue.append(n)
	return dist


## Nivel base de un campamento: la curva de la profundidad, pero sin pasar de 1 + pasos/16.
## "steps" es lo menor entre los pasos caminados y el doble de la distancia en línea recta: así un
## campamento cercano al inicio es de nivel bajo aunque el camino hasta él dé muchas vueltas.
static func level_for_camp(depth: float, steps: int, door_depth := 0.5) -> float:
	return minf(level_for_depth(depth, door_depth), 1.0 + steps / 16.0)


## Nivel base según la profundidad (0 = inicio, 1 = jefe final).
## Antes de la puerta sube de 1 a 6,5; después de la puerta, de 6,5 a 10.
static func level_for_depth(depth: float, door_depth := 0.5) -> float:
	depth = clampf(depth, 0.0, 1.0)
	if depth <= door_depth:
		return 1.0 + 5.5 * (depth / door_depth)
	return 6.5 + 3.5 * ((depth - door_depth) / (1.0 - door_depth))
