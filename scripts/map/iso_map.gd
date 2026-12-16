class_name IsoMap
extends Node3D
## Carga un mapa desde JSON, lo dibuja y resuelve caminos sobre la cuadrícula.
## La lógica usa solo la cuadrícula (1 casilla = 1 unidad), para poder repetirla
## en el servidor Python más adelante.

const BLOCKING := ["#", "T", "R"]

var map_name := ""
var size := Vector2i.ZERO
var player_spawn := Vector2i.ZERO
var _blocked := {}  # casillas ocupadas por cofres, etc.
var safe_zones: Array[Rect2i] = []  # sin dibujo: solo reglas
var _rows: Array = []
var _astar := AStarGrid2D.new()
var _materials := {}
var _batches := {}  # [forma, medidas, color] -> posiciones


func load_map(path: String) -> bool:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) != TYPE_DICTIONARY:
		push_error("Mapa inválido: " + path)
		return false
	map_name = data.name
	_rows = data.rows
	size = Vector2i(_rows[0].length(), _rows.size())
	_build_astar()
	_build_visuals()
	return true


func cell_to_world(cell: Vector2i) -> Vector3:
	return Vector3(cell.x + 0.5, 0.0, cell.y + 0.5)


## Carácter del terreno: # muro, T árbol, R roca, . pasto, , tierra.
func terrain_at(cell: Vector2i) -> String:
	if cell.x < 0 or cell.y < 0 or cell.x >= size.x or cell.y >= size.y:
		return "#"
	return _rows[cell.y][cell.x]


func world_to_cell(pos: Vector3) -> Vector2i:
	return Vector2i(floori(pos.x), floori(pos.z))


func block_cell(cell: Vector2i) -> void:
	_blocked[cell] = true
	_astar.set_point_solid(cell, true)


## Casilla libre más cercana a la pedida (para ubicar monstruos aunque el mapa cambie).
func nearest_free(wanted: Vector2i, taken: Dictionary) -> Vector2i:
	for radius in 9:
		for dx in range(-radius, radius + 1):
			for dy in range(-radius, radius + 1):
				if maxi(absi(dx), absi(dy)) != radius:
					continue
				var cell := wanted + Vector2i(dx, dy)
				if is_walkable(cell) and not taken.has(cell):
					return cell
	return wanted


func is_safe(pos: Vector3) -> bool:
	var cell := world_to_cell(pos)
	for zone in safe_zones:
		if zone.has_point(cell):
			return true
	return false


func is_walkable(cell: Vector2i) -> bool:
	if cell.x < 0 or cell.y < 0 or cell.x >= size.x or cell.y >= size.y:
		return false
	return not BLOCKING.has(_rows[cell.y][cell.x]) and not _blocked.has(cell)


## Un cuerpo de ese radio entra en la posición sin tocar obstáculos.
func fits(pos: Vector3, radius: float) -> bool:
	for dx in [-radius, radius]:
		for dz in [-radius, radius]:
			if not is_walkable(world_to_cell(pos + Vector3(dx, 0.0, dz))):
				return false
	return true


## Movimiento directo: si choca, se desliza por el eje que quede libre.
func slide(from: Vector3, step: Vector3, radius: float) -> Vector3:
	var result := from
	if fits(result + Vector3(step.x, 0.0, 0.0), radius):
		result.x += step.x
	if fits(result + Vector3(0.0, 0.0, step.z), radius):
		result.z += step.z
	return result


## Línea libre para un cuerpo con un radio dado (se muestrea en pasos cortos).
func has_clear_line(from: Vector3, to: Vector3, radius := 0.3) -> bool:
	var delta := to - from
	var side := Vector3(-delta.z, 0.0, delta.x).normalized() * radius
	var steps := maxi(ceili(delta.length() / 0.2), 1)
	for i in steps + 1:
		var p := from + delta * (float(i) / steps)
		if not (is_walkable(world_to_cell(p + side)) and is_walkable(world_to_cell(p - side))):
			return false
	return true


func find_path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var start := world_to_cell(from)
	var goal := world_to_cell(to).clamp(Vector2i.ZERO, size - Vector2i.ONE)
	if is_walkable(goal) and has_clear_line(from, to):
		return PackedVector3Array([to])
	var cells := _astar.get_id_path(start, goal, true)
	var points := PackedVector3Array()
	for i in range(1, cells.size()):
		points.append(cell_to_world(cells[i]))
	# Suavizado: saltea puntos intermedios si hay línea directa.
	var smooth := PackedVector3Array()
	var anchor := from
	var index := 0
	while index < points.size():
		var far := index
		for j in range(points.size() - 1, index, -1):
			if has_clear_line(anchor, points[j]):
				far = j
				break
		smooth.append(points[far])
		anchor = points[far]
		index = far + 1
	return smooth


func _build_astar() -> void:
	_astar.region = Rect2i(Vector2i.ZERO, size)
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_astar.update()
	for y in size.y:
		for x in size.x:
			_astar.set_point_solid(Vector2i(x, y), not is_walkable(Vector2i(x, y)))


func _build_visuals() -> void:
	for y in size.y:
		for x in size.x:
			var tile: String = _rows[y][x]
			var center := cell_to_world(Vector2i(x, y))
			var ground := Color("4a7a3a") if (x + y) % 2 == 0 else Color("457336")
			if tile == ",":
				ground = Color("8a6d45") if (x + y) % 2 == 0 else Color("836740")
			_add_box(Vector3(1, 0.2, 1), center + Vector3(0, -0.1, 0), ground)
			match tile:
				"#":
					_add_box(Vector3(1, 0.8, 1), center + Vector3(0, 0.4, 0), Color("6b6b73"))
				"R":
					_add_box(Vector3(0.8, 0.55, 0.7), center + Vector3(0, 0.27, 0), Color("8d8d8d"), 0.5)
				"T":
					_add_box(Vector3(0.25, 0.8, 0.25), center + Vector3(0, 0.4, 0), Color("5c3d22"))
					_add_cone(center + Vector3(0, 1.35, 0))
	_flush_batches()


func _material(color: Color) -> StandardMaterial3D:
	if not _materials.has(color):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.roughness = 1.0
		_materials[color] = mat
	return _materials[color]


func _add_box(box_size: Vector3, pos: Vector3, color: Color, yaw := 0.0) -> void:
	_queue([false, box_size, color], Transform3D(Basis(Vector3.UP, yaw), pos))


func _add_cone(pos: Vector3) -> void:
	_queue([true, Vector3(0.6, 1.3, 0.6), Color("2f5d2b")], Transform3D(Basis(), pos))


func _queue(key: Array, transform_3d: Transform3D) -> void:
	if not _batches.has(key):
		_batches[key] = []
	_batches[key].append(transform_3d)


func _flush_batches() -> void:
	for key: Array in _batches:
		var mesh: Mesh
		if key[0]:
			var cone := CylinderMesh.new()
			cone.top_radius = 0.0
			cone.bottom_radius = key[1].x
			cone.height = key[1].y
			mesh = cone
		else:
			var box := BoxMesh.new()
			box.size = key[1]
			mesh = box
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = mesh
		multi.instance_count = _batches[key].size()
		for i in multi.instance_count:
			multi.set_instance_transform(i, _batches[key][i])
		var node := MultiMeshInstance3D.new()
		node.multimesh = multi
		node.material_override = _material(key[2])
		add_child(node)
	_batches.clear()
