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
const FOREST_CHUNK := 20  ## el bosque se dibuja por sectores de 20 x 20 casillas (solo se dibuja el que se ve)
const TERRAIN_SHADER := preload("res://assets/shaders/terrain.gdshader")
const GRASS_TEX := preload("res://assets/models/terrain/Pasto.png")
const EDGE_TEX := preload("res://assets/models/terrain/TierraPasto.png")
const DIRT_TEX := preload("res://assets/models/terrain/Tierra.png")

var map_name := ""
var size := Vector2i.ZERO
var player_spawn := Vector2i.ZERO
var _blocked := {}  # casillas ocupadas por cofres, etc.
var safe_zones: Array[Rect2i] = []  # sin dibujo: solo reglas
var _rows: Array = []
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
					else:
						rock_spots.append(Vector2i(x, y))
				"T":
					if tree_variants.is_empty():
						_add_box(Vector3(0.25, 0.8, 0.25), center + Vector3(0, 0.4, 0), Color("5c3d22"))
						_add_cone(center + Vector3(0, 1.35, 0))
	if not tree_variants.is_empty():
		var spots: Array = _tree_spots if not _tree_spots.is_empty() else Forest.spots(_rows)
		_scatter(tree_variants, spots, TREE_VARIATION, 0.12, 0)
	if not rock_variants.is_empty():
		_scatter(rock_variants, rock_spots, ROCK_VARIATION, 0.08, 31337)
	_build_ground()
	_flush_batches()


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
		var variant := {"mesh": mesh, "material": null}
		if tree:
			variant.scale = minf(clampf(TREE_WIDTH / width, TREE_MIN_SCALE, TREE_MAX_SCALE), TREE_MAX_HEIGHT / maxf(box.y, 0.01))
			variant.material = _tree_material(mesh, path)
		else:
			variant.scale = lerpf(1.0, ROCK_FIT / width, ROCK_FIT_WEIGHT)
		variants.append(variant)
	return variants


## Material del árbol. El modelo se pinta con color de vértice (en Blender, material Mat_Pino_VC): se
## activa a mano para no depender de cómo lo importe cada Godot. Si la malla importada no trae colores,
## se pinta de verde para que no quede blanca.
func _tree_material(mesh: Mesh, path: String) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.roughness = 1.0
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	if mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_COLOR != 0:
		material.vertex_color_use_as_albedo = true
	else:
		push_warning("La malla de %s no trae colores de vértice: se pinta de verde" % path)
		material.albedo_color = Color("2f5d2b")
	return material


## Pone un modelo en cada casilla de `spots`, eligiendo la variante, el giro y el tamaño por la posición
## (el mismo mapa se ve igual en cada partida). Se agrupan en sectores de FOREST_CHUNK casillas, uno por
## variante, para que la tarjeta gráfica no dibuje los que quedan fuera de la pantalla.
func _scatter(variants: Array, spots: Array, variation: float, jitter: float, salt: int) -> void:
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
