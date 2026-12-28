class_name Chest
extends Node3D
## Cofre 3D (assets/models/cofre.glb). Se abre una sola vez con su animación.

const MODEL: PackedScene = preload("res://assets/models/cofre.glb")

## El piso interior del modelo está pegado a su base: se levanta unos centímetros
## para que el terreno no lo tape.
const LIFT := 0.05

var opened := false
var cell := Vector2i.ZERO
var loot := {}  # id de poción -> cantidad
var _anim: AnimationPlayer


func _ready() -> void:
	var model := MODEL.instantiate()
	add_child(model)
	model.position.y += LIFT - lowest_point()
	var players := model.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty():
		_anim = players[0]


## Punto más bajo del modelo respecto del origen del cofre.
func lowest_point() -> float:
	var lowest := INF
	for node in find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		var local := global_transform.affine_inverse() * mesh.global_transform
		lowest = minf(lowest, (local * mesh.get_aabb()).position.y)
	return 0.0 if lowest == INF else lowest


func open() -> bool:
	if opened:
		return false
	opened = true
	if _anim:
		for animation_name in _anim.get_animation_list():
			if animation_name != &"RESET":
				_anim.play(animation_name)
				break
	return true
