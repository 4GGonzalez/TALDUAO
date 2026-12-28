class_name IdleVariants
extends RefCounted
## Arma en código las variantes de espera (parado y sentado) a partir de una pose del modelo,
## girando algunos huesos. No modifica el archivo .glb.
##
## Cada variante: [segundos, {hueso: [eje x, eje y, eje z en grados, vaivenes]}].
## Ejes del personaje (mira hacia +Z, su izquierda es +X):
##   x+ inclina hacia adelante (en un brazo que cuelga, x- lo levanta al frente)
##   y+ gira hacia su izquierda
##   z+ separa el brazo izquierdo del cuerpo (z- separa el derecho)
## vaivenes = 0: va a la pose, la sostiene y vuelve. Con 1 o más: oscila esa cantidad de veces.

const LIBRARY := &"var"
const STEPS := 24

const STANDING := [
	[2.8, {"spine.006": [0, 45, 0, 0], "spine.004": [0, 18, 0, 0]}],  # mira a la izquierda
	[2.8, {"spine.006": [0, -45, 0, 0], "spine.004": [0, -18, 0, 0]}],  # mira a la derecha
	[3.0, {"spine.006": [-28, 0, 0, 0], "spine.003": [-8, 0, 0, 0]}],  # mira el cielo
	[2.6, {"spine.006": [32, 0, 0, 0], "spine.004": [10, 0, 0, 0]}],  # mira el suelo
	[3.2, {"upper_arm.L": [0, 0, 70, 0], "upper_arm.R": [0, 0, -70, 0], "spine.003": [-10, 0, 0, 0]}],  # se estira
	[2.0, {"shoulder.L": [0, 0, 18, 2], "shoulder.R": [0, 0, -18, 2]}],  # mueve los hombros
	[3.4, {"spine.001": [0, 28, 0, 1], "spine.006": [0, 15, 0, 1]}],  # gira el torso a un lado y al otro
	[3.0, {"upper_arm.R": [-35, 0, -10, 0], "forearm.R": [-70, 0, 0, 0], "spine.006": [22, -20, 0, 0]}],  # revisa la espada
	[2.4, {"spine.006": [0, 0, 20, 2]}],  # ladea el cuello
	[3.0, {"spine.001": [0, 0, 6, 1], "upper_arm.R": [20, 0, 0, 2], "upper_arm.L": [-20, 0, 0, 2]}],  # balancea los brazos
]

const SITTING := [
	[3.0, {"spine.006": [0, 45, 0, 0], "spine.004": [0, 15, 0, 0]}],  # mira a la izquierda
	[3.0, {"spine.006": [0, -45, 0, 0], "spine.004": [0, -15, 0, 0]}],  # mira a la derecha
	[3.2, {"spine.006": [-30, 0, 0, 0], "spine.003": [-10, 0, 0, 0]}],  # mira el cielo
	[3.6, {"spine.006": [30, 0, 8, 0], "spine.003": [14, 0, 0, 0]}],  # cabecea de sueño
	[3.4, {"upper_arm.R": [-60, 0, -60, 0], "spine.003": [-10, 0, 0, 0], "spine.006": [-12, 0, 0, 0]}],  # estira un brazo
	[2.6, {"upper_arm.R": [-105, 0, -30, 0], "forearm.R": [-95, 0, 0, 3], "spine.006": [10, 0, -10, 0]}],  # se rasca
	[3.0, {"spine.001": [18, 0, 0, 0], "spine.006": [-10, 0, 0, 0]}],  # se inclina hacia adelante
	[2.4, {"spine.006": [12, 0, 0, 3]}],  # asiente
	[3.0, {"thigh.R": [0, 0, -16, 2], "shin.R": [10, 0, 0, 2]}],  # mueve una pierna
	[2.8, {"shoulder.L": [0, 0, 16, 0], "shoulder.R": [0, 0, -16, 0], "spine.003": [-9, 0, 0, 0]}],  # suspira
]

## Respiración suave mientras está sentado sin hacer otra cosa.
const BREATH := [3.0, {"spine.003": [3, 0, 0, 1], "spine.006": [-2, 0, 0, 1]}]


static func standing_name(index: int) -> StringName:
	return StringName("%s/parado_%d" % [LIBRARY, index + 1])


static func sitting_name(index: int) -> StringName:
	return StringName("%s/sentado_%d" % [LIBRARY, index + 1])


static func sitting_base() -> StringName:
	return StringName("%s/sentado" % LIBRARY)


## Crea las animaciones y las agrega al reproductor.
static func install(player: AnimationPlayer, skeleton: Skeleton3D) -> void:
	var standing := player.get_animation(&"Quieto")
	var sitting := player.get_animation(&"Sentarse")
	var library := AnimationLibrary.new()
	for i in STANDING.size():
		library.add_animation("parado_%d" % (i + 1), _build(standing, 0.0, skeleton, STANDING[i]))
	for i in SITTING.size():
		library.add_animation("sentado_%d" % (i + 1), _build(sitting, sitting.length, skeleton, SITTING[i]))
	var breath := _build(sitting, sitting.length, skeleton, BREATH)
	breath.loop_mode = Animation.LOOP_LINEAR
	library.add_animation("sentado", breath)
	player.add_animation_library(LIBRARY, library)


## Congela la pose de base en el segundo "at" y le suma los giros de la variante.
static func _build(base: Animation, at: float, skeleton: Skeleton3D, data: Array) -> Animation:
	var animation := Animation.new()
	animation.length = data[0]
	var pose := _pose(base, at, skeleton)
	var moves: Dictionary = data[1]
	for track in base.get_track_count():
		var type := base.track_get_type(track)
		if type != Animation.TYPE_POSITION_3D and type != Animation.TYPE_ROTATION_3D and type != Animation.TYPE_SCALE_3D:
			continue
		var path := base.track_get_path(track)
		var added := animation.add_track(type)
		animation.track_set_path(added, path)
		if type == Animation.TYPE_POSITION_3D:
			animation.position_track_insert_key(added, 0.0, base.position_track_interpolate(track, at))
		elif type == Animation.TYPE_SCALE_3D:
			animation.scale_track_insert_key(added, 0.0, base.scale_track_interpolate(track, at))
		else:
			var start := base.rotation_track_interpolate(track, at)
			var bone := String(path.get_concatenated_subnames())
			if not moves.has(bone):
				animation.rotation_track_insert_key(added, 0.0, start)
				continue
			var move: Array = moves[bone]
			var parent := _global_rotation(pose, skeleton, skeleton.get_bone_parent(skeleton.find_bone(bone)))
			for step in STEPS + 1:
				var t := float(step) / STEPS
				var amount := _weight(t, int(move[3]))
				var turn := Quaternion.from_euler(Vector3(move[0], move[1], move[2]) * (PI / 180.0) * amount)
				animation.rotation_track_insert_key(added, t * animation.length, parent.inverse() * turn * parent * start)
	return animation


static func _weight(t: float, swings: int) -> float:
	if swings > 0:
		return sin(t * TAU * swings) * minf(sin(t * PI) * 2.0, 1.0)
	return smoothstep(0.0, 0.3, t) * (1.0 - smoothstep(0.7, 1.0, t))


## Rotación local de cada hueso en la pose de base.
static func _pose(base: Animation, at: float, skeleton: Skeleton3D) -> Array[Quaternion]:
	var pose: Array[Quaternion] = []
	for bone in skeleton.get_bone_count():
		pose.append(skeleton.get_bone_rest(bone).basis.get_rotation_quaternion())
	for track in base.get_track_count():
		if base.track_get_type(track) != Animation.TYPE_ROTATION_3D:
			continue
		var bone := skeleton.find_bone(String(base.track_get_path(track).get_concatenated_subnames()))
		if bone >= 0:
			pose[bone] = base.rotation_track_interpolate(track, at)
	return pose


static func _global_rotation(pose: Array[Quaternion], skeleton: Skeleton3D, bone: int) -> Quaternion:
	var total := Quaternion.IDENTITY
	while bone >= 0:
		total = pose[bone] * total
		bone = skeleton.get_bone_parent(bone)
	return total
