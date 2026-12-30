class_name HeroModel
extends Node3D
## Modelo 3D del guerrero (Personaje_v2.glb) y sus animaciones. Solo dibuja: no decide nada del juego.
##
## Las acciones se arman con "segmentos": un pedazo de una animación del archivo
## (desde un segundo hasta otro, a cierta velocidad). Una acción es una lista de segmentos
## que se reproducen uno detrás del otro (por ejemplo, Rezar + Rezar_2).

const SCENE := preload("res://assets/models/Personaje_v2.glb")
const SIZE := 1.5  # el modelo mide 1 unidad de alto
const BLEND := 0.15  # segundos de mezcla entre animaciones

const IDLE := &"Quieto"
const WALK := &"Caminar_sin_arma"
const SIT_LOOP := &"Sentado_quieto"
const BLOCK := &"Bloqueo_escudo_impacto"
const DEATH := &"Muerte_caida1"
const LOOPS := [IDLE, WALK, SIT_LOOP]

## Variantes de espera de pie: cada tanto sale una al azar, sin repetir la anterior.
const VARIANTS := [
	&"Quieto_desarmado", &"Quieto_desarmado_2", &"Quieto_enano", &"Quieto_enano_2",
	&"Quieto_espada_escudo", &"Quieto_espada_escudo_2", &"Quieto_espadon",
	&"Quieto_feliz", &"Quieto_guerrero", &"Quieto_neutral", &"Quieto_triste",
]
## Segundos entre una variante de espera y la siguiente (al azar entre los dos).
const VARIANT_WAIT := Vector2(4.0, 8.0)

## Velocidad (casillas por segundo) a la que los pies no patinan al caminar, ya con el tamaño aplicado.
const WALK_SPEED := 1.12
## El modelo no trae animación de correr: al ir rápido se acelera la caminata (hasta este múltiplo)
## y el cuerpo se inclina un poco hacia adelante.
const MAX_WALK_SCALE := 3.0
const LEAN_FROM := 1.8  # múltiplo de la caminata desde el cual se inclina
const LEAN := 8.0  # grados

const SHIELD := preload("res://assets/models/EscudoMaderaDeteriorado.glb")
const SHIELD_HEIGHT := 0.48  # en unidades del modelo (mide 1 de alto)
const SHIELD_SIDE := 55.0  # grados hacia la izquierda cuando no está defendiendo

const DODGE_STEP := 0.3  # paso al costado de la esquiva, en unidades del modelo
const DODGE_LEAN := 12.0  # grados

## Segmentos: "anim" = animación del archivo, "from"/"to" = segundos (to -1 = hasta el final,
## INF = se queda ahí para siempre), "speed" = velocidad.
## Ataque básico: dos variantes que se alternan. Arrancan después de la preparación para que
## el golpe coincida con el daño.
const SWINGS := [
	[{"anim": &"Atacar", "from": 0.65, "to": 1.85, "speed": 1.5}],
	[{"anim": &"Ataque_comun", "from": 0.6, "to": 1.95, "speed": 1.5}],
]
const ACTIONS := {
	&"Magia": [{"anim": &"Ataque_comun", "from": 0.55, "to": 1.9, "speed": 1.3}],
	# Se agacha y reza (Rezar) y sigue rezando hasta levantarse (Rezar_2).
	&"Rezar": [
		{"anim": &"Rezar", "from": 0.0, "to": 3.3, "speed": 1.25},
		{"anim": &"Rezar_2", "from": 0.2, "to": -1.0, "speed": 1.25},
	],
	&"Recoger": [{"anim": &"Recoger", "from": 0.0, "to": -1.0, "speed": 1.2}],
	&"Defender": [{"anim": BLOCK, "from": 0.0, "to": -1.0, "speed": 1.0}],
	&"Sentarse": [
		{"anim": &"sentarse", "from": 0.0, "to": -1.0, "speed": 1.0},
		{"anim": SIT_LOOP, "from": 0.0, "to": INF, "speed": 1.0},
	],
	&"Levantarse": [{"anim": &"levantarse", "from": 0.0, "to": -1.0, "speed": 1.0}],
	# Si el jugador ya se está moviendo: solo el tramo final, más rápido.
	&"LevantarseRapido": [{"anim": &"levantarse", "from": 2.3, "to": -1.0, "speed": 2.0}],
	# Golpes recibidos.
	&"Golpeado": [{"anim": &"Golpeado", "from": 0.0, "to": -1.0, "speed": 1.0}],
	&"Golpe_frente": [{"anim": &"Golpe_frente", "from": 0.0, "to": -1.0, "speed": 1.0}],
	&"Golpe_atras": [{"anim": &"Golpe_atras", "from": 0.0, "to": -1.0, "speed": 1.0}],
	&"Golpe_fuerte_derecha": [{"anim": &"Golpe_fuerte_derecha", "from": 0.0, "to": -1.0, "speed": 1.4}],
	&"Golpe_fuerte_izquierda": [{"anim": &"Golpe_fuerte_izquierda", "from": 0.0, "to": -1.0, "speed": 1.0}],
}
## Estas acciones no se cortan al moverse ni con un golpe. Las demás sí.
const COMMITTED := [&"Atacar", &"Magia", &"Defender", &"LevantarseRapido"]

var _anim: AnimationPlayer
var _model: Node3D
var _skeleton: Skeleton3D
var _shield: Node3D
var _shield_yaw := deg_to_rad(SHIELD_SIDE)
var brightness := 1.0  ## cuánta luz refleja el modelo (hoja Visual): oscurece sus colores
var _meshes: Array[Node] = []
var _overlay := StandardMaterial3D.new()
var _flash_tween: Tween
var _dodge_tween: Tween
var _action := &""  # acción en curso (clave de ACTIONS, o &"Atacar")
var _queue: Array = []  # segmentos que faltan de la acción
var _running := false  # hay un segmento en curso
var _segment_end := 0.0  # segundo de la animación en que termina el segmento
var _swing_index := 0
var _dead := false
var _sitting := false
var _moving := false
var _idle_time := 0.0
var _next_variant := 5.0
var _variant := &""  # variante de espera en curso
var _last_variant := -1


func _ready() -> void:
	var instance: Node3D = SCENE.instantiate()
	instance.scale = Vector3.ONE * SIZE
	add_child(instance)
	_anim = instance.find_children("*", "AnimationPlayer", true, false)[0]
	_model = instance
	_skeleton = instance.find_children("*", "Skeleton3D", true, false)[0]
	_add_shield(instance.find_child("Escudo", true, false))
	_meshes = instance.find_children("*", "MeshInstance3D", true, false)
	_apply_brightness()
	for animation in LOOPS:
		_anim.get_animation(animation).loop_mode = Animation.LOOP_LINEAR
	_anim.animation_finished.connect(_on_finished)
	_overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	reset()


## Copia los materiales del modelo con el color multiplicado por `brightness` (el original queda intacto).
func _apply_brightness() -> void:
	if is_equal_approx(brightness, 1.0):
		return
	for node in _meshes:
		var mesh := node as MeshInstance3D
		if mesh == null or mesh.mesh == null:
			continue
		for surface in mesh.mesh.get_surface_count():
			var material := mesh.get_active_material(surface) as StandardMaterial3D
			if material == null:
				continue
			var darker := material.duplicate() as StandardMaterial3D
			darker.albedo_color = Color(material.albedo_color.r * brightness, material.albedo_color.g * brightness, material.albedo_color.b * brightness, material.albedo_color.a)
			mesh.set_surface_override_material(surface, darker)


## Reemplaza el escudo que trae el modelo por el Escudo de Madera Deteriorado.
func _add_shield(original: Node3D) -> void:
	if original:
		original.hide()
	_shield = SHIELD.instantiate()
	_skeleton.add_child(_shield)
	_skeleton.skeleton_updated.connect(_place_shield)


## El escudo va en el antebrazo izquierdo y se mantiene derecho respecto del torso
## (si el personaje cae, cae con él). Al defender queda de frente.
func _place_shield() -> void:
	var elbow := _skeleton.get_bone_global_pose(_skeleton.find_bone("forearm.L")).origin
	var hand := _skeleton.get_bone_global_pose(_skeleton.find_bone("hand.L")).origin
	var chest := _skeleton.find_bone("chest")
	var tilt := (_skeleton.get_bone_global_pose(chest).basis
		* _skeleton.get_bone_global_rest(chest).basis.inverse()).orthonormalized()
	var facing := tilt * Basis(Vector3.UP, _shield_yaw)
	var size := Basis.from_scale(Vector3.ONE * SHIELD_HEIGHT)
	var center := elbow.lerp(hand, 0.6) + facing * Vector3(0.0, 0.0, 0.06)
	# el origen del archivo está en la base del escudo
	_shield.transform = Transform3D(facing * size, center - facing * Vector3(0.0, SHIELD_HEIGHT * 0.5, 0.0))


func _process(delta: float) -> void:
	var target := 0.0 if current() == BLOCK else deg_to_rad(SHIELD_SIDE)
	_shield_yaw = lerp_angle(_shield_yaw, target, minf(delta * 12.0, 1.0))
	var fast := current() == WALK and _anim.speed_scale > LEAN_FROM
	_model.rotation.x = lerp_angle(_model.rotation.x, deg_to_rad(LEAN) if fast else 0.0, minf(delta * 8.0, 1.0))
	if _running and (not _anim.is_playing() or _anim.current_animation_position >= _segment_end - 0.001):
		_next_segment()


func current() -> StringName:
	return _anim.assigned_animation


## Elige la animación según cuánto se movió el personaje. speed en casillas por segundo.
func update(delta: float, speed: float) -> void:
	if _dead:
		return
	var moving := speed > 0.1
	_moving = moving
	if _sitting:
		if not moving:
			return  # la secuencia de sentarse se encarga sola
		_sitting = false
		_cut()
	if _action != &"":
		if not moving or COMMITTED.has(_action):
			return
		_cut()  # caminar corta el rezo, un golpe recibido, etc.
	if moving:
		_idle_time = 0.0
		_variant = &""
		_play(WALK, minf(speed / WALK_SPEED, MAX_WALK_SCALE))
		return
	_idle(delta)


## Quieto y, cada tanto, una variante al azar.
func _idle(delta: float) -> void:
	if _variant != &"":
		return
	_play(IDLE, 1.0)
	_idle_time += delta
	if _idle_time >= _next_variant:
		play_variant()


## Una de las variantes de espera, sin repetir la anterior.
func play_variant() -> void:
	var index := randi_range(0, VARIANTS.size() - 2)
	if index >= _last_variant and _last_variant >= 0:
		index += 1
	_last_variant = index
	_idle_time = 0.0
	_next_variant = randf_range(VARIANT_WAIT.x, VARIANT_WAIT.y)
	_variant = VARIANTS[index]
	_anim.speed_scale = 1.0
	_anim.play(_variant, 0.3)


## Bloqueo o evasión. No corta un ataque ni una magia en curso.
func defend(animation: StringName) -> void:
	if _action == &"Atacar" or _action == &"Magia":
		return
	if animation == &"Esquivar":
		_dodge()
	else:
		act(&"Defender")


## Golpe recibido. Uno leve no interrumpe al personaje si se está moviendo.
func hurt(animation: StringName, strong: bool) -> void:
	if _dead or COMMITTED.has(_action) or (_moving and not strong):
		return
	act(animation)


func sit() -> void:
	if _dead:
		return
	act(&"Sentarse")
	_sitting = true


## Se levanta. quick: ya se está moviendo, hace solo el tramo final.
func stand(quick := false) -> void:
	_variant = &""
	if _sitting:
		act(&"LevantarseRapido" if quick else &"Levantarse")


## Atacar, Magia, Rezar, Recoger, etc.: se reproduce una vez y vuelve a Quieto o a caminar.
func act(kind: StringName) -> void:
	if _dead:
		return
	_sitting = false
	_variant = &""
	_idle_time = 0.0
	_action = kind
	if kind == &"Atacar":
		_queue = SWINGS[_swing_index % SWINGS.size()].duplicate()
		_swing_index += 1
	else:
		_queue = ACTIONS[kind].duplicate()
	_next_segment()


func die() -> void:
	_variant = &""
	_dead = true
	_cut()
	_anim.speed_scale = 1.0
	_anim.play(DEATH, BLEND)


func reset() -> void:
	_variant = &""
	_dead = false
	_sitting = false
	_moving = false
	_cut()
	_idle_time = 0.0
	_anim.speed_scale = 1.0
	_anim.play(IDLE)


## Tiñe todo el modelo un instante (daño recibido o habilidad usada).
func flash(color: Color, time: float) -> void:
	if _flash_tween:
		_flash_tween.kill()
	_overlay.albedo_color = Color(color, 0.7)
	_set_overlay(_overlay)
	_flash_tween = create_tween()
	_flash_tween.tween_property(_overlay, "albedo_color:a", 0.0, time)
	_flash_tween.tween_callback(_set_overlay.bind(null))


func _set_overlay(material: Material) -> void:
	for mesh: MeshInstance3D in _meshes:
		mesh.material_overlay = material


## Paso rápido al costado (no hay animación de esquivar en el modelo).
func _dodge() -> void:
	if _dead:
		return
	if _dodge_tween:
		_dodge_tween.kill()
	var side := 1.0 if randf() < 0.5 else -1.0
	_dodge_tween = create_tween()
	_dodge_tween.tween_property(_model, "position:x", side * DODGE_STEP, 0.1).set_ease(Tween.EASE_OUT)
	_dodge_tween.parallel().tween_property(_model, "rotation:z", -side * deg_to_rad(DODGE_LEAN), 0.1)
	_dodge_tween.tween_property(_model, "position:x", 0.0, 0.22)
	_dodge_tween.parallel().tween_property(_model, "rotation:z", 0.0, 0.22)


## Empieza el próximo segmento de la acción; si no quedan, la acción termina.
func _next_segment() -> void:
	if _queue.is_empty():
		_running = false
		_action = &""
		return
	var segment: Dictionary = _queue.pop_front()
	var animation: StringName = segment.anim
	var length := _anim.get_animation(animation).length
	_segment_end = float(segment.to) if float(segment.to) >= 0.0 else length
	_anim.speed_scale = 1.0
	_anim.play(animation, BLEND, float(segment.speed))
	_anim.seek(float(segment.from), true)
	_running = true


## Corta la acción en curso.
func _cut() -> void:
	_action = &""
	_queue.clear()
	_running = false


func _play(animation: StringName, speed: float) -> void:
	if _anim.current_animation != animation:
		_anim.play(animation, BLEND)
	_anim.speed_scale = speed


func _on_finished(animation: StringName) -> void:
	if animation == _variant:
		_variant = &""
