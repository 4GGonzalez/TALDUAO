class_name Cabin
extends Node3D
## Casa abandonada (assets/models/casa_abandonada_lite.glb), con interior: se entra por la rampa y la puerta,
## adentro hay un cofre, y al entrar el techo y las paredes se vuelven transparentes. El plano sobre la
## cuadrícula está en CabinLayout. Se carga al armar el mapa (no con preload) para que, si falta el archivo,
## el juego arranque igual sin casa.

signal door_changed(open: bool)

const MODEL := "res://assets/models/casa_abandonada_lite.glb"
const FADE_SHADER := preload("res://assets/shaders/cabin_fade.gdshader")
const FADE_TIME := 0.18  ## segundos en desaparecer o volver a verse (en el medio se ve punteado)
const LAMP_COLOR := Color("ffbe6b")  ## luz cálida de una lámpara dentro de la casa
const LAMP_ENERGY := 1.6
const LAMP_RANGE := 7.0
const LAMP_POSITION := Vector3(-0.6, 2.0, 1.1)  ## en coordenadas del modelo, bajo el techo
const DOOR_ANIMATION := &"Abrir_puerta"
const DOOR_CENTER := Vector3(1.86, 1.6, 1.03)  ## centro de la hoja de la puerta, en coordenadas del modelo
## En toda casa hay un cofre, en el rincón del fondo. Contenido: id de poción -> cantidad.
const CHEST_LOOT := {"pocion_vida": 5, "pocion_mana": 2}
const FADE_MESHES := {"Casa": true, "Techo": false}  ## nombre -> usa color de vértice

## Textura de cada material del modelo. Son copias de las imágenes que lleva dentro el .glb, en su propia
## carpeta: algunas versiones de Godot no las sacan bien al importar el modelo y la casa quedaba blanca. Si al
## importar el modelo no quedaron puestas, se cargan desde estos archivos. Las de color; las "normal" van aparte.
const FOLDER := "res://assets/textures/casa/"
const ALBEDO := {
	"M_Casa": "T_Casa.jpg",
	"M_Puerta": "T_Puerta.jpg",
	"M_Techo": "T_Techo.jpg",
	"M_roca1": "roca1_musgo.jpg",
	"M_roca2": "roca2_diffuse.jpg",
	"M_roca4": "roca4_musgo.jpg",
}
const NORMAL := {
	"M_roca1": "roca1_normal.jpg",
	"M_roca2": "roca2_normal.jpg",
	"M_roca4": "roca4_normal.jpg",
}

var rot := 0  ## vista de la casa: 0 = frente (puerta) a +Z, 1 = a +X (ver CabinLayout)
var anchor := Vector2i.ZERO  ## casilla del mapa que coincide con el centro del piso
var is_open := false  ## la puerta está abierta
var _fade := 0.0
var _fade_target := 0.0
var _lamp: OmniLight3D
var _fade_materials: Array[ShaderMaterial] = []
var _door_player: AnimationPlayer


static var _path_checked := false
static var _path := ""
## Por qué no se usó cada archivo que existía (para mostrarlo en pantalla).
static var problems: Array[String] = []


## Ruta del modelo de la casa, o "" si no está en assets/models, no se pudo importar o está vacío (sin mallas,
## por ejemplo un .glb exportado sin nada seleccionado). Se revisa una sola vez.
static func model_path() -> String:
	if _path_checked:
		return _path
	_path_checked = true
	if not ResourceLoader.exists(MODEL):
		return _path
	var scene := load(MODEL) as PackedScene
	if scene == null:
		problems.append("%s no se pudo importar" % MODEL.get_file())
		return _path
	var instance := scene.instantiate()
	var has_mesh := not instance.find_children("*", "MeshInstance3D", true, false).is_empty()
	instance.free()
	if not has_mesh:
		problems.append("%s está vacío (sin mallas)" % MODEL.get_file())
		return _path
	_path = MODEL
	return _path


func _ready() -> void:
	var path := model_path()
	if path == "":
		return
	var model: Node3D = (load(path) as PackedScene).instantiate()
	# El juego se mueve por la cuadrícula: los cuerpos de colisión del modelo no se usan.
	for body in model.find_children("*", "CollisionObject3D", true, false):
		body.free()
	apply_textures(model)
	_install_fade(model)
	add_child(model)
	_lamp = OmniLight3D.new()
	_lamp.light_color = LAMP_COLOR
	_lamp.omni_range = LAMP_RANGE
	_lamp.omni_attenuation = 1.3
	_lamp.light_energy = 0.0
	_lamp.visible = false
	_lamp.position = LAMP_POSITION
	add_child(_lamp)
	position = CabinLayout.model_position(anchor, rot)
	rotation_degrees.y = CabinLayout.model_degrees(rot)
	var players := model.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty():
		_door_player = players[0]
		if _door_player.has_animation(DOOR_ANIMATION):
			_door_player.play(DOOR_ANIMATION)
			_door_player.seek(0.0, true)  # primer fotograma: cerrada
			_door_player.pause()
		else:
			_door_player = null


func _process(delta: float) -> void:
	if is_equal_approx(_fade, _fade_target):
		return
	_fade = move_toward(_fade, _fade_target, delta / FADE_TIME)
	for material in _fade_materials:
		material.set_shader_parameter("fade", _fade)
	_lamp.light_energy = LAMP_ENERGY * _fade  # la lámpara se enciende al entrar y se apaga al salir
	_lamp.visible = _fade > 0.0


## Techo, paredes y puerta con el material que se vuelve transparente (la transparencia arranca en 0: se ven normales).
func _install_fade(model: Node) -> void:
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		if not FADE_MESHES.has(String(mesh_instance.name)):
			continue
		var source := mesh_instance.get_active_material(0) as BaseMaterial3D
		var material := ShaderMaterial.new()
		material.shader = FADE_SHADER
		material.set_shader_parameter("albedo_texture", source.albedo_texture if source != null else null)
		material.set_shader_parameter("use_vertex_color", FADE_MESHES[String(mesh_instance.name)])
		material.set_shader_parameter("whole", String(mesh_instance.name) != "Casa")
		mesh_instance.set_surface_override_material(0, material)
		_fade_materials.append(material)


## Transparente (true) o normal (false): techo y paredes, que desaparecen (la puerta se ve siempre), y se enciende la lámpara.
func set_inside(inside: bool) -> void:
	_fade_target = 1.0 if inside else 0.0


## ¿Hay techo sobre esa posición del mundo (piso interior, puerta o porche)?
func is_roofed(pos: Vector3) -> bool:
	var local := to_local(pos)
	var i := floori(local.x - CabinLayout.ORIGIN.x)
	var j := floori(local.z - CabinLayout.ORIGIN.y)
	# Todo el interior cuenta como "adentro", también junto a la mesa, el hogar y el cofre: así las paredes y el
	# techo no reaparecen mientras se camina dentro de la casa.
	if local.x > CabinLayout.FLOOR_X.x - 0.1 and local.x < CabinLayout.FLOOR_X.y + 0.1 and local.z > CabinLayout.FLOOR_Z.x - 0.1 and local.z < CabinLayout.FLOOR_Z.y + 0.1:
		return true
	if i < 0 or j < 0 or i >= CabinLayout.COLUMNS or j >= CabinLayout.ROWS:
		return false
	return CabinLayout.ROOFED.contains(String(CabinLayout.PLAN[j])[i])


## Altura del suelo en esa posición del mundo: 0 afuera; sube por la rampa, el porche y el piso interior.
func ground_height(pos: Vector3) -> float:
	var local := to_local(pos)
	if absf(local.x) > 9.0 or absf(local.z) > 9.0:
		return 0.0
	return CabinLayout.height_at(local.x, local.z)


## Casillas que la casa bloquea siempre (paredes, mesa, hogar y el lugar del cofre).
func blocked_cells() -> Array[Vector2i]:
	return CabinLayout.cells_of(anchor, rot, CabinLayout.BLOCKING)


## Pone las cajas de colisión de la casa en el mapa (paredes, muebles, barandas y la hoja de la puerta).
func register_collisions(map: IsoMap) -> void:
	var yaw := rotation.y
	for id in CabinLayout.BOXES:
		_add_box(map, "casa_" + String(id), CabinLayout.BOXES[id], yaw)
	_add_box(map, "casa_puerta", CabinLayout.DOOR_BOX, yaw)
	map.enable_box("casa_puerta", not is_open)


func _add_box(map: IsoMap, id: String, rect: Rect2, yaw: float) -> void:
	var middle := to_global(Vector3(rect.position.x + rect.size.x * 0.5, 0.0, rect.position.y + rect.size.y * 0.5))
	map.set_box(id, Vector2(middle.x, middle.z), rect.size * 0.5, yaw)


func door_cell() -> Vector2i:
	return CabinLayout.world_cell(anchor, rot, CabinLayout.DOOR_CELL.x, CabinLayout.DOOR_CELL.y)


## Centro de la hoja de la puerta en el mundo (para apuntarle con el mouse).
func door_position() -> Vector3:
	return to_global(DOOR_CENTER)


func chest_cell() -> Vector2i:
	return CabinLayout.world_cell(anchor, rot, CabinLayout.CHEST_CELL.x, CabinLayout.CHEST_CELL.y)


## Dónde va el cofre: centro de su casilla, sobre el piso.
func chest_position() -> Vector3:
	var local := Vector3(CabinLayout.ORIGIN.x + CabinLayout.CHEST_CELL.x + 0.5, CabinLayout.FLOOR_HEIGHT, CabinLayout.ORIGIN.y + CabinLayout.CHEST_CELL.y + 0.5)
	return to_global(local)


## Giro del cofre: el frente mira hacia adentro de la casa (a +Z del modelo).
func chest_degrees() -> float:
	return CabinLayout.model_degrees(rot) - 90.0


func open_door() -> void:
	_set_door(true)


func close_door() -> void:
	_set_door(false)


func _set_door(open: bool) -> void:
	if open == is_open:
		return
	is_open = open
	if _door_player != null:
		if open:
			_door_player.play(DOOR_ANIMATION)
		else:
			_door_player.play_backwards(DOOR_ANIMATION)
	door_changed.emit(open)


## Pone las texturas a los materiales que quedaron sin textura de color. Los que ya la traen no se tocan.
static func apply_textures(node: Node) -> void:
	if node is MeshInstance3D:
		var mesh_instance := node as MeshInstance3D
		for surface in mesh_instance.mesh.get_surface_count():
			var source := mesh_instance.mesh.surface_get_material(surface) as StandardMaterial3D
			if source == null or source.albedo_texture != null:
				continue
			var key := source.resource_name.get_basename()  # "M_roca1.001" -> "M_roca1"
			if not ALBEDO.has(key):
				continue
			var texture := _texture(FOLDER + ALBEDO[key])
			if texture == null:
				var problem := "no se pudo cargar la textura %s" % ALBEDO[key]
				if not problems.has(problem):
					problems.append(problem)
				continue
			var material := source.duplicate() as StandardMaterial3D
			material.albedo_texture = texture
			if NORMAL.has(key):
				var normal := _texture(FOLDER + NORMAL[key])
				if normal != null:
					material.normal_enabled = true
					material.normal_texture = normal
			mesh_instance.set_surface_override_material(surface, material)
	for child in node.get_children():
		apply_textures(child)


## Textura desde un archivo de imagen. Primero la importada por Godot; si esa no sirve (una importación vieja
## que falló y quedó marcada como inválida), se lee el archivo directamente, sin pasar por la importación.
static func _texture(path: String) -> Texture2D:
	var imported := load(path) as Texture2D
	if imported != null:
		return imported
	if not FileAccess.file_exists(path):
		return null
	var image := Image.load_from_file(path)
	if image == null or image.is_empty():
		return null
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
