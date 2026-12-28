class_name Cabin
extends Node3D
## Casa abandonada (assets/models/casa_abandonada_lite.glb). En el modelo el frente (porche con rampa y
## puerta) mira a +X. Se carga al armar el mapa (no con preload) para que, si falta el archivo, el juego
## arranque igual sin casa.

const MODEL := "res://assets/models/casa_abandonada_lite.glb"
## Posición del modelo dentro del nodo, para que el centro de lo que bloquea (cuerpo + porche, sin la rampa)
## quede justo sobre la casilla ancla: ese centro está a 0,5 de +Z en el modelo.
const MODEL_OFFSET := Vector3(0.0, 0.0, -0.5)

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

var rot := 0  ## cuartos de vuelta; con 0 el frente (puerta) mira a +Z, con 1 a +X (igual que MapGenerator.cabin_cells)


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
	model.position = MODEL_OFFSET
	add_child(model)
	rotation_degrees.y = 90.0 * (rot - 1)  # el modelo mira a +X: con rot 1 no gira, con rot 0 gira -90 grados a +Z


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
