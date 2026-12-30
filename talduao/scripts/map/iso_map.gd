class_name IsoMap
extends Node3D
## Carga un mapa desde JSON, lo dibuja y resuelve caminos sobre la cuadrícula.
## La lógica usa solo la cuadrícula (1 casilla = 1 unidad), para poder repetirla
## en el servidor Python más adelante.

const BLOCKING := ["#", "T", "R"]
## Árboles del bosque: 5 variantes de pino (arbol0 a arbol4). Cada una se escala para que su copa mida
## unas 2,7 casillas (lo que tapa un grupo de casillas de bosque), sin pasar de cierto alto para no tapar
## al héroe. Si no hay ningún archivo, cada casilla de árbol se dibuja con el tronco y el cono de antes.
## Se cargan al armar el mapa, no con preload.
## Pasto decorativo (sin colisión): mechones sueltos sobre las casillas de pasto. Orden: chico, mediano, grande,
## con flores y el parche grande (este último va aparte, poco). Densidad media: ~GRASS_CHANCE por casilla.
const GRASS_MODELS := [
	"res://assets/models/Pasto1chico.glb",
	"res://assets/models/Pasto2mediano.glb",
	"res://assets/models/Pasto3grande.glb",
	"res://assets/models/Pasto4flores.glb",
	"res://assets/models/Pasto5muchos.glb",
]
const GRASS_CHANCE := 0.68  ## probabilidad de que una casilla de pasto lleve un mechón (densidad media: ~3.500 por mapa)
const GRASS_PATCH_CHANCE := 0.012  ## y de que lleve un parche grande
const GRASS_WEIGHTS := [0.40, 0.30, 0.15, 0.15]  ## chico, mediano, grande, con flores (suman 1)
const GRASS_SCALE := 2.0  ## los modelos son muy chicos (0,4 de ancho): se agrandan
const GRASS_VARIATION := 0.25
const GRASS_TINT := Color(0.80, 0.88, 0.72)  ## oliva, como el césped del terreno
const GRASS_TEXTURE_TINT := Color(1.0, 1.0, 1.0)  ## multiplica la textura del pasto (1 = sin cambios)
const TREE_MODELS := [
	"res://assets/models/arbol0.glb",
	"res://assets/models/arbol1.glb",
	"res://assets/models/arbol2.glb",
	"res://assets/models/arbol3.glb",
	"res://assets/models/arbol4.glb",
]
const TREE_WIDTH := 2.7  ## ancho de copa buscado, en casillas
const TREE_MIN_SCALE := 0.4
const TREE_MAX_SCALE := 0.85
const TREE_MAX_HEIGHT := 7.0
const TREE_VARIATION := 0.12  ## cada árbol mide hasta un 12 % más o menos
## Rocas (roca0 a roca4). Cada casilla de roca (R) dibuja una de las 5, con giro y tamaño distintos. Las
## chicas se agrandan y las grandes se achican hacia ROCK_FIT casillas, para que lo que se ve se parezca a
## lo que bloquea. Sin archivos, se dibuja la caja gris de antes.
const ROCK_MODELS := [
	"res://assets/models/roca0.glb",
	"res://assets/models/roca1.glb",
	"res://assets/models/roca2.glb",
	"res://assets/models/roca3.glb",
	"res://assets/models/roca4.glb",
]
const ROCK_FIT := 1.15
const ROCK_FIT_WEIGHT := 0.75  ## 0 = tamaño original del modelo, 1 = todas del mismo ancho
const ROCK_VARIATION := 0.15
## Colisión de árboles y rocas: un círculo en la base. Árbol: la mediana del radio de los vértices del 12 %
## inferior del modelo (sin escala; se multiplica por la del árbol al ponerlo), entre TRUNK_MIN y TRUNK_MAX. Roca: casi el radio de la propia roca (ROCK_BODY = 0,9 de su medio ancho).
const TRUNK_BAND := 0.12
const TRUNK_MIN := 0.1
const TRUNK_MAX := 1.5
const ROCK_BODY := 0.9
const FOREST_CHUNK := 20  ## el bosque se dibuja por sectores de 20 x 20 casillas (solo se dibuja el que se ve)
const TERRAIN_SHADER := preload("res://assets/shaders/terrain.gdshader")
const WIND_SHADER := preload("res://assets/shaders/viento.gdshader")
const WIND_GRASS := {"breeze": 0.05, "gust": 0.35, "still": 0.0, "power": 1.6}  ## pasto: se mece entero, más en la punta
const WIND_TREE := {"breeze": 0.04, "gust": 0.22, "still": 0.3, "power": 2.2}  ## árboles: el tronco casi quieto, se mueve la copa
static var wind_strength := 1.0  ## 0 = sin viento
const GRASS_TEX := preload("res://assets/models/terrain/Pasto.png")
const EDGE_TEX := preload("res://assets/models/terrain/TierraPasto.png")
const DIRT_TEX := preload("res://assets/models/terrain/Tierra.png")

var map_name := ""
var size := Vector2i.ZERO
var player_spawn := Vector2i.ZERO
var _blocked := {}  # casillas ocupadas por cofres, santuarios, la puerta de troncos: bloquean cuerpos y caminos
var _path_only := {}  # casillas que solo estorban a los caminos (A*): la casa y los cofres; sus cuerpos son círculos o cajas
var _circles := {}  # casilla -> [Vector3(x, z, radio)]: bases de árboles, rocas y cofres
var _circle_list := PackedVector3Array()
var _boxes := {}  # id -> {center: Vector2, half: Vector2, yaw: float, on: bool, reach: float}
var safe_zones: Array[Rect2i] = []  # sin dibujo: solo reglas
var _rows: Array = []
var _barrier := {}  # frontera entre zonas: {band, wall, trees, rocks}
var _wall_cells := {}  # casillas de la línea continua de la frontera: frenan a los cuerpos aunque no se vean
var grass_count := 0
var tree_count := 0  ## árboles dibujados (para diagnóstico)
var rock_count := 0
var _tree_spots: Array = []  # troncos de los árboles dibujados (los da el generador; si faltan, se calculan)
var _astar := AStarGrid2D.new()
var _materials := {}
var _batches := {}  # [forma, medidas, color] -> posiciones


func load_map(path: String) -> bool:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) != TYPE_DICTIONARY:
		push_error("Mapa inválido: " + path)
		return false
	return load_data(data)


## Arma el mapa desde un diccionario {name, rows}. Lo usan load_map (archivo) y MapGenerator (semilla).
func load_data(data: Dictionary) -> bool:
	map_name = data.name
	_rows = data.rows
	_tree_spots = data.get("trees", [])
	_barrier = data.get("barrier", {})
	_wall_cells.clear()
	for cell: Vector2i in _barrier.get("wall", []):
		_wall_cells[cell] = true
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


## Operación inversa de block_cell (la puerta de troncos al abrirse). Solo libera lo que no es muro, árbol ni roca.
func unblock_cell(cell: Vector2i) -> void:
	_blocked.erase(cell)
	if not BLOCKING.has(terrain_at(cell)):
		_astar.set_point_solid(cell, false)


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


## Altura del suelo en un punto: 0, salvo donde hay una casa con rampa y piso elevado (la define quien la agrega).
var ground_height_source := Callable()


func ground_height(pos: Vector3) -> float:
	return ground_height_source.call(pos) if ground_height_source.is_valid() else 0.0


func is_safe(pos: Vector3) -> bool:
	var cell := world_to_cell(pos)
	for zone in safe_zones:
		if zone.has_point(cell):
			return true
	return false


## Casilla libre para los CAMINOS (A*): cuenta todo lo que ocupa casillas, también el bosque y la casa. Los
## cuerpos usan `fits`, que solo choca con muros, círculos (árboles, rocas, cofres) y cajas (la casa).
func is_walkable(cell: Vector2i) -> bool:
	if cell.x < 0 or cell.y < 0 or cell.x >= size.x or cell.y >= size.y:
		return false
	return not BLOCKING.has(_rows[cell.y][cell.x]) and not _blocked.has(cell) and not _path_only.has(cell)


## Casilla que frena a un cuerpo sí o sí: fuera del mapa, muro "#" o algo puesto con block_cell.
func _is_solid(cell: Vector2i) -> bool:
	if cell.x < 0 or cell.y < 0 or cell.x >= size.x or cell.y >= size.y:
		return true
	return _rows[cell.y][cell.x] == "#" or _blocked.has(cell) or _wall_cells.has(cell)


## Solo estorba a los caminos (los cuerpos chocan con círculos o cajas puestos aparte).
func block_path_cell(cell: Vector2i) -> void:
	_path_only[cell] = true
	_astar.set_point_solid(cell, true)


func unblock_path_cell(cell: Vector2i) -> void:
	_path_only.erase(cell)
	if not BLOCKING.has(terrain_at(cell)) and not _blocked.has(cell):
		_astar.set_point_solid(cell, false)


## Círculo de colisión (base de un árbol, una roca, un cofre).
func add_circle(x: float, z: float, radius: float) -> void:
	var key := Vector2i(floori(x), floori(z))
	if not _circles.has(key):
		_circles[key] = []
	_circles[key].append(Vector3(x, z, radius))
	_circle_list.append(Vector3(x, z, radius))


## Caja de colisión girada `yaw` radianes sobre Y (la casa). `half` son las medias medidas.
func set_box(id: String, center: Vector2, half: Vector2, yaw: float, on := true) -> void:
	_boxes[id] = {"center": center, "half": half, "yaw": yaw, "on": on, "reach": half.length()}


func enable_box(id: String, on: bool) -> void:
	if _boxes.has(id):
		_boxes[id].on = on


func _hits_obstacle(pos: Vector3, radius: float) -> bool:
	var cell := world_to_cell(pos)
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var list: Variant = _circles.get(Vector2i(cell.x + dx, cell.y + dy))
			if list == null:
				continue
			for circle: Vector3 in list:
				var reach: float = circle.z + radius
				if (pos.x - circle.x) * (pos.x - circle.x) + (pos.z - circle.y) * (pos.z - circle.y) < reach * reach:
					return true
	for id: String in _boxes:
		var box: Dictionary = _boxes[id]
		if not box.on:
			continue
		var offset := Vector2(pos.x, pos.z) - box.center as Vector2
		if offset.length() > box.reach + radius:
			continue
		var local := Basis(Vector3.UP, box.yaw).inverse() * Vector3(offset.x, 0.0, offset.y)
		var half: Vector2 = box.half
		var near := Vector2(clampf(local.x, -half.x, half.x), clampf(local.z, -half.y, half.y))
		if Vector2(local.x, local.z).distance_squared_to(near) < radius * radius:
			return true
	return false


## Malla de depuración (F3) de lo que frena a un cuerpo, alrededor de `center`: círculos naranja (bases de
## árboles, rocas y cofres), cajas rojas (la casa) y casillas violetas (muros y cosas puestas con block_cell).
func build_collision_mesh(center: Vector3, radius: int) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var height := 0.05  ## los círculos y las casillas van pegados al suelo; las cajas de la casa, sobre el piso (0,75)
	var middle := world_to_cell(center)
	var reach := float(radius)
	for y in range(maxi(middle.y - radius, 0), mini(middle.y + radius + 1, size.y)):
		for x in range(maxi(middle.x - radius, 0), mini(middle.x + radius + 1, size.x)):
			if _is_solid(Vector2i(x, y)):
				_debug_quad(vertices, colors, indices, [Vector3(x + 0.04, height, y + 0.04), Vector3(x + 0.96, height, y + 0.04), Vector3(x + 0.96, height, y + 0.96), Vector3(x + 0.04, height, y + 0.96)], Color(0.7, 0.2, 1.0, 0.4))
	for circle in _circle_list:
		if absf(circle.x - center.x) > reach or absf(circle.y - center.z) > reach:
			continue
		var base := vertices.size()
		vertices.append(Vector3(circle.x, height, circle.y))
		for k in 24:
			var angle := TAU * k / 24.0
			vertices.append(Vector3(circle.x + cos(angle) * circle.z, height, circle.y + sin(angle) * circle.z))
		for k in 24:
			indices.append_array([base, base + 1 + k, base + 1 + (k + 1) % 24])
		for k in 25:
			colors.append(Color(1.0, 0.55, 0.1, 0.5))
	for id: String in _boxes:
		var box: Dictionary = _boxes[id]
		if not box.on or box.center.distance_to(Vector2(center.x, center.z)) > reach:
			continue
		var turn := Basis(Vector3.UP, box.yaw)
		var corners := []
		for sign_pair in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var local := Vector3(sign_pair.x * box.half.x, 0.0, sign_pair.y * box.half.y)
			var point: Vector3 = turn * local
			corners.append(Vector3(box.center.x + point.x, 0.78, box.center.y + point.z))
		_debug_quad(vertices, colors, indices, corners, Color(1.0, 0.15, 0.1, 0.55))
	var mesh := ArrayMesh.new()
	if vertices.is_empty():
		return mesh
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _debug_quad(vertices: PackedVector3Array, colors: PackedColorArray, indices: PackedInt32Array, corners: Array, color: Color) -> void:
	var base := vertices.size()
	for corner: Vector3 in corners:
		vertices.append(corner)
		colors.append(color)
	indices.append_array([base, base + 1, base + 2, base, base + 2, base + 3])


## Un cuerpo de ese radio entra en la posición sin tocar obstáculos.
func fits(pos: Vector3, radius: float) -> bool:
	for dx in [-radius, radius]:
		for dz in [-radius, radius]:
			if _is_solid(world_to_cell(pos + Vector3(dx, 0.0, dz))):
				return false
	return not _hits_obstacle(pos, radius)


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
	var steps := maxi(ceili(delta.length() / 0.2), 1)
	for i in steps + 1:
		if not fits(from + delta * (float(i) / steps), radius):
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
	var tree_variants := _load_variants(TREE_MODELS, true)
	var rock_variants := _load_variants(ROCK_MODELS, false)
	var rock_spots: Array = []
	for y in size.y:
		for x in size.x:
			var tile: String = _rows[y][x]
			var center := cell_to_world(Vector2i(x, y))
			match tile:
				"#":
					_add_box(Vector3(1, 0.8, 1), center + Vector3(0, 0.4, 0), Color("6b6b73"))
				"R":
					if rock_variants.is_empty():
						_add_box(Vector3(0.8, 0.55, 0.7), center + Vector3(0, 0.27, 0), Color("8d8d8d"), 0.5)
						add_circle(center.x, center.z, 0.4)
					else:
						rock_spots.append(Vector2i(x, y))
				"T":
					if tree_variants.is_empty():
						_add_box(Vector3(0.25, 0.8, 0.25), center + Vector3(0, 0.4, 0), Color("5c3d22"))
						_add_cone(center + Vector3(0, 1.35, 0))
						add_circle(center.x, center.z, 0.3)
	if not tree_variants.is_empty():
		var spots: Array = _tree_spots if not _tree_spots.is_empty() else Forest.spots(_rows)
		var band := {}  # la franja de la frontera no lleva el bosque común: solo sus árboles y rocas
		for cell: Vector2i in _barrier.get("band", []):
			band[cell] = true
		tree_count = _scatter(tree_variants, spots.filter(func(c): return not band.has(c)), TREE_VARIATION, 0.12, 0, true)
		tree_count += _scatter_free(tree_variants, _barrier.get("trees", []), 31)
	if not rock_variants.is_empty():
		rock_count = _scatter(rock_variants, rock_spots, ROCK_VARIATION, 0.08, 31337, true)
		rock_count += _scatter_free(rock_variants, _barrier.get("rocks", []), 4242)
	_build_ground()
	_flush_batches()


## Material del pasto. Si el modelo trae su propio material con textura (exportado desde Blender con la imagen
## dentro del .glb) se usa ese, a doble cara y sin brillo; si no, el color de vértice de antes con un tinte oliva.
func _grass_material(mesh: Mesh, path: String) -> ShaderMaterial:
	var own := mesh.surface_get_material(0) as StandardMaterial3D if mesh.get_surface_count() > 0 else null
	if own != null and own.albedo_texture != null:
		var material := _wind_material(mesh, WIND_GRASS)
		material.set_shader_parameter("use_texture", true)
		material.set_shader_parameter("albedo_tex", own.albedo_texture)
		material.set_shader_parameter("tint", GRASS_TEXTURE_TINT)
		return material
	var material := _tree_material(mesh, path, WIND_GRASS)
	material.set_shader_parameter("tint", GRASS_TINT)
	return material


## Material con viento: mismo aspecto que un StandardMaterial3D sin brillo, más el vaivén (viento.gdshader).
func _wind_material(mesh: Mesh, config: Dictionary) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = WIND_SHADER
	material.set_shader_parameter("model_height", maxf(mesh.get_aabb().end.y, 0.01))
	material.set_shader_parameter("breeze", config.breeze)
	material.set_shader_parameter("gust", config.gust)
	material.set_shader_parameter("still_part", config.still)
	material.set_shader_parameter("bend_power", config.power)
	material.set_shader_parameter("strength", wind_strength)
	return material


## Reparte el pasto decorativo (se llama una vez que la casa y lo demás ya ocuparon sus casillas).
## `excluded`: casillas donde no va pasto (la casa y su entorno). Sin colisión: no cambia los caminos.
func build_grass(excluded: Dictionary) -> void:
	var variants: Array = []
	for path: String in GRASS_MODELS:
		if not ResourceLoader.exists(path):
			push_warning("Falta %s" % path)
			return
		var instance: Node = (load(path) as PackedScene).instantiate()
		var meshes := instance.find_children("*", "MeshInstance3D", true, false)
		var mesh: Mesh = (meshes[0] as MeshInstance3D).mesh if not meshes.is_empty() else null
		instance.free()
		if mesh == null:
			return
		variants.append({"mesh": mesh, "material": _grass_material(mesh, path)})
	var groups := {}
	var rng := RandomNumberGenerator.new()
	grass_count = 0
	for y in size.y:
		for x in size.x:
			var cell := Vector2i(x, y)
			if _rows[y][x] != "." or excluded.has(cell) or _blocked.has(cell) or _path_only.has(cell):
				continue
			rng.seed = x * 7919 + y * 104729 + 9001
			var items: Array[int] = []
			if rng.randf() < GRASS_CHANCE:
				var roll := rng.randf()
				var acc := 0.0
				for k in GRASS_WEIGHTS.size():
					acc += GRASS_WEIGHTS[k]
					if roll <= acc:
						items.append(k)
						break
			if rng.randf() < GRASS_PATCH_CHANCE:
				items.append(4)
			for index in items:
				var model_scale := GRASS_SCALE * (1.0 + rng.randf_range(-GRASS_VARIATION, GRASS_VARIATION)) * (0.8 if index == 4 else 1.0)
				var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * model_scale)
				var origin := cell_to_world(cell) + Vector3(rng.randf_range(-0.45, 0.45), 0.0, rng.randf_range(-0.45, 0.45))
				var key := [Vector2i(x / FOREST_CHUNK, y / FOREST_CHUNK), index]
				if not groups.has(key):
					groups[key] = []
				groups[key].append(Transform3D(basis, origin))
				grass_count += 1
	_emit_groups(groups, variants, false)


## Carga las variantes que existan: [{mesh, scale, material}]. Con `tree` el tamaño se ajusta al ancho de copa
## y el material usa el color de vértice; con rocas se conserva el material del modelo (con sus texturas).
func _load_variants(paths: Array, tree: bool) -> Array:
	var variants: Array = []
	for path: String in paths:
		if not ResourceLoader.exists(path):
			push_warning("Falta %s" % path)
			continue
		var instance: Node = (load(path) as PackedScene).instantiate()
		var meshes := instance.find_children("*", "MeshInstance3D", true, false)
		var mesh: Mesh = (meshes[0] as MeshInstance3D).mesh if not meshes.is_empty() else null
		instance.free()
		if mesh == null:
			push_warning("%s no tiene malla" % path)
			continue
		var box := mesh.get_aabb().size
		var width := maxf(maxf(box.x, box.z), 0.01)
		var variant := {"mesh": mesh, "material": null, "foot": Vector2.ZERO, "radius": 0.3}
		if tree:
			var base := _trunk_circle(mesh)
			variant.foot = base.center
			variant.radius = clampf(base.radius, TRUNK_MIN, TRUNK_MAX)
			variant.scale = minf(clampf(TREE_WIDTH / width, TREE_MIN_SCALE, TREE_MAX_SCALE), TREE_MAX_HEIGHT / maxf(box.y, 0.01))
			variant.material = _tree_material(mesh, path)
		else:
			variant.scale = lerpf(1.0, ROCK_FIT / width, ROCK_FIT_WEIGHT)
			var box_aabb := mesh.get_aabb()
			variant.foot = Vector2(box_aabb.get_center().x, box_aabb.get_center().z)
			variant.radius = (box_aabb.size.x + box_aabb.size.z) * 0.25 * ROCK_BODY
		variants.append(variant)
	return variants


## Círculo de la base del tronco (espacio del modelo, sin escala). Los pinos tienen raíces y faldones que se
## abren mucho abajo, así que el radio es la mediana de la distancia al eje de los vértices del TRUNK_BAND
## inferior del modelo (no el máximo, que mediría la copa baja).
func _trunk_circle(mesh: Mesh) -> Dictionary:
	var box := mesh.get_aabb()
	var low := box.position.y + box.size.y * TRUNK_BAND
	var radii: Array = []
	for surface in mesh.get_surface_count():
		for vertex: Vector3 in mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
			if vertex.y <= low:
				radii.append(Vector2(vertex.x, vertex.z).length())
	if radii.is_empty():
		return {"center": Vector2.ZERO, "radius": 0.3}
	radii.sort()
	return {"center": Vector2.ZERO, "radius": radii[radii.size() / 2]}


## Material del árbol. El modelo se pinta con color de vértice (en Blender, material Mat_Pino_VC): se
## activa a mano para no depender de cómo lo importe cada Godot. Si la malla importada no trae colores,
## se pinta de verde para que no quede blanca.
func _tree_material(mesh: Mesh, path: String, config: Dictionary = WIND_TREE) -> ShaderMaterial:
	var material := _wind_material(mesh, config)
	if mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_COLOR != 0:
		material.set_shader_parameter("use_vertex_color", true)
	else:
		push_warning("La malla de %s no trae colores de vértice: se pinta de verde" % path)
		material.set_shader_parameter("use_vertex_color", false)
		material.set_shader_parameter("tint", Color("2f5d2b"))
	return material


## Pone un modelo en cada casilla de `spots`, eligiendo la variante, el giro y el tamaño por la posición
## (el mismo mapa se ve igual en cada partida). Se agrupan en sectores de FOREST_CHUNK casillas, uno por
## variante, para que la tarjeta gráfica no dibuje los que quedan fuera de la pantalla.
func _scatter(variants: Array, spots: Array, variation: float, jitter: float, salt: int, collide := false, min_radius := 0.0) -> int:
	var groups := {}  # [sector, variante] -> transformaciones
	var rng := RandomNumberGenerator.new()
	for cell: Vector2i in spots:
		rng.seed = cell.x * 7919 + cell.y * 104729 + salt
		var index := rng.randi() % variants.size()
		var model_scale: float = variants[index].scale * (1.0 + rng.randf_range(-variation, variation))
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * model_scale)
		var offset := Vector3(rng.randf_range(-jitter, jitter), 0.0, rng.randf_range(-jitter, jitter))
		var key := [Vector2i(cell.x / FOREST_CHUNK, cell.y / FOREST_CHUNK), index]
		if not groups.has(key):
			groups[key] = []
		groups[key].append(Transform3D(basis, cell_to_world(cell) + offset))
		if collide:  # círculo en la base: el centro y el radio medidos en el modelo, con su tamaño y giro
			var foot: Vector3 = basis * Vector3(variants[index].foot.x, 0.0, variants[index].foot.y)
			var spot := cell_to_world(cell) + offset + foot
			add_circle(spot.x, spot.z, maxf(variants[index].radius * model_scale, min_radius))
	_emit_groups(groups, variants)
	return spots.size()


## Como _scatter, pero con posiciones libres del mundo Vector3(x, z, escala), ya con su desplazamiento
## (la frontera de árboles y rocas). El giro y la variante salen de la posición, así que no cambian entre partidas.
func _scatter_free(variants: Array, items: Array, salt: int) -> int:
	var groups := {}
	var rng := RandomNumberGenerator.new()
	for item: Vector3 in items:
		rng.seed = int(item.x * 1009.0) * 7919 + int(item.y * 1013.0) * 104729 + salt
		var index := rng.randi() % variants.size()
		var model_scale: float = variants[index].scale * item.z
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * model_scale)
		var origin := Vector3(item.x, 0.0, item.y)
		var key := [Vector2i(floori(item.x) / FOREST_CHUNK, floori(item.y) / FOREST_CHUNK), index]
		if not groups.has(key):
			groups[key] = []
		groups[key].append(Transform3D(basis, origin))
		var foot: Vector3 = basis * Vector3(variants[index].foot.x, 0.0, variants[index].foot.y)
		add_circle(origin.x + foot.x, origin.z + foot.z, variants[index].radius * model_scale)
	_emit_groups(groups, variants)
	return items.size()


func _emit_groups(groups: Dictionary, variants: Array, shadows := true) -> void:
	for key: Array in groups:
		var variant: Dictionary = variants[key[1]]
		var transforms: Array = groups[key]
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = variant.mesh
		multi.use_colors = variant.material != null  # los árboles van con color blanco: manda el color de vértice
		multi.instance_count = transforms.size()
		for i in transforms.size():
			multi.set_instance_transform(i, transforms[i])
			if multi.use_colors:
				multi.set_instance_color(i, Color.WHITE)
		var node := MultiMeshInstance3D.new()
		node.multimesh = multi
		if not shadows:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if variant.material != null:
			node.material_override = variant.material
		add_child(node)


## Suelo continuo: un solo plano. El shader mezcla pasto y tierra según las casillas.
func _build_ground() -> void:
	var splat := Image.create(size.x, size.y, false, Image.FORMAT_R8)
	for y in size.y:
		for x in size.x:
			splat.set_pixel(x, y, Color(1.0 if _rows[y][x] == "," else 0.0, 0, 0))
	var material := ShaderMaterial.new()
	material.shader = TERRAIN_SHADER
	material.set_shader_parameter("splat_tex", ImageTexture.create_from_image(splat))
	material.set_shader_parameter("grass_tex", GRASS_TEX)
	material.set_shader_parameter("mix_tex", EDGE_TEX)
	material.set_shader_parameter("dirt_tex", DIRT_TEX)
	material.set_shader_parameter("map_size", Vector2(size))
	var plane := PlaneMesh.new()
	plane.size = Vector2(size)
	var ground := MeshInstance3D.new()
	ground.mesh = plane
	ground.material_override = material
	ground.position = Vector3(size.x / 2.0, 0.0, size.y / 2.0)
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground)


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
