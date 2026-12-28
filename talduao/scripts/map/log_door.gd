class_name LogDoor
extends Node3D
## Puerta de troncos (assets/models/puertadeTroncos.glb). Cierra el corredor que lleva al jefe final.
## El modelo mide 1,0 x 0,82 x 0,33, con el pivote en el centro de la base y el marco a lo largo de X.
## Se agranda para ocupar 3 casillas de ancho y unos 2,7 de alto (1,5 veces la primera versión).
## Se gira 90° sobre Y si el camino corre por X.

const MODEL := preload("res://assets/models/puertadeTroncos.glb")
const WIDTH := 3  ## casillas de ancho (las mismas que el corredor)
const HEIGHT_SCALE := 3.3  ## veces la altura del modelo (0,82): 1,5 veces la primera versión (2,2)
const THICKNESS_SCALE := 1.5

var cell := Vector2i.ZERO
var axis := "z"  ## eje por el que corre el camino: "z" o "x"
var is_open := false  ## ya terminó de abrirse (sus casillas están libres)
var is_opening := false  ## la animación de apertura está en curso
var _player: AnimationPlayer
var _animation: StringName = &""

signal opened  ## al terminar de abrirse (o enseguida si se abre sin animación)


func _ready() -> void:
	var model: Node3D = MODEL.instantiate()
	model.scale = Vector3(float(WIDTH), HEIGHT_SCALE, THICKNESS_SCALE)
	add_child(model)
	# En un camino que corre por Z el marco (a lo largo de X) queda cruzado: se coloca tal cual.
	rotation_degrees.y = 0.0 if axis == "z" else 90.0
	_player = _find_player(model)
	if _player != null:
		_animation = _player.get_animation_list()[0]
		_player.play(_animation)
		_player.seek(0.0, true)  # primer fotograma: cerrada
		_player.pause()


## Abre la puerta. Con animación (0,83 s) emite `opened` al terminar; sin animación (partida cargada
## con la puerta ya abierta) queda abierta de inmediato.
func open(animated := true) -> void:
	if is_open or is_opening:
		return
	if _player == null or not animated:
		if _player != null:
			_player.play(_animation)
			_player.seek(_player.get_animation(_animation).length, true)  # último fotograma: abierta
			_player.pause()
		_finish()
		return
	is_opening = true
	_player.animation_finished.connect(func(_name): _finish(), CONNECT_ONE_SHOT)
	_player.play(_animation)


func _finish() -> void:
	is_opening = false
	is_open = true
	opened.emit()


## Las casillas que ocupa la puerta, de lado a lado del corredor.
func cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var spread := Vector2i(1, 0) if axis == "z" else Vector2i(0, 1)
	for k in range(-(WIDTH / 2), WIDTH / 2 + 1):
		out.append(cell + spread * k)
	return out


func _find_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for child in node.get_children():
		var found := _find_player(child)
		if found != null:
			return found
	return null
