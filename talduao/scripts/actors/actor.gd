class_name Actor
extends Node3D
## Base común del jugador y los enemigos: movimiento, vida y dibujo provisorio.

signal damaged(actor: Actor, amount: int, crit: bool, boosted: bool)  # boosted: golpe con multiplicador
signal avoided(actor: Actor, kind: StringName)  # &"evasion" o &"bloqueo"

const BODY_RADIUS := 0.28
const GROUND_FOLLOW_SPEED := 4.0  # unidades por segundo al subir o bajar el suelo
const STAGGER_TIME := 0.25
const STAGGER_THRESHOLD := 0.15  # fracción de la vida máxima

var stats := StatsComponent.new()
var abilities := AbilityManager.new()
var map: IsoMap
var stagger := 0.0
var blocked_time := 0.0  ## segundos seguidos sin poder avanzar por el camino
var ghost := 0.0  ## mientras es mayor que 0, atraviesa a otros hostiles (rompe los atascos)
var path := PackedVector3Array()
var model := Node3D.new()
var _death_tween: Tween
## Cuánta luz reflejan los personajes (hoja Visual del Excel): 1 = normal. Baja el brillo que les da el sol.
static var enemy_brightness := 1.0
static var player_brightness := 1.0
var _body_material := StandardMaterial3D.new()
var _color := Color.WHITE
var _weapon := Node3D.new()  # pivote del arma, para animar el golpe


func setup(iso_map: IsoMap, template: CharacterStats, color: Color, scale_factor: float) -> void:
	map = iso_map
	add_to_group(&"actors")
	_color = color
	stats.setup(template)
	add_child(stats)
	add_child(abilities)
	add_child(model)
	model.scale = Vector3.ONE * scale_factor
	_build_model()
	stats.died.connect(_on_died)


## source: quien pegó (puede ser null, por ejemplo en un daño por área).
func take_damage(amount: int, crit := false, boosted := false, source: Actor = null) -> void:
	if not stats.is_alive():
		return
	var strong := amount >= stats.max_hp() * STAGGER_THRESHOLD
	if strong:
		stagger = STAGGER_TIME
	damaged.emit(self, amount, crit, boosted)
	stats.damage(amount)
	if stats.is_alive():
		flash(Color.WHITE, 0.15)
		_on_hit(source, strong)


## El cuerpo sigue la altura del suelo (rampa y piso de la casa), con un pequeño suavizado.
func _process(delta: float) -> void:
	if map != null:
		position.y = move_toward(position.y, map.ground_height(position), GROUND_FOLLOW_SPEED * delta)


## Reacción al golpe recibido (el jugador anima su personaje). strong: golpe fuerte (aturde).
func _on_hit(_source: Actor, _strong: bool) -> void:
	pass


## Evadió o bloqueó un golpe.
func avoid(kind: StringName) -> void:
	if stats.is_alive():
		avoided.emit(self, kind)


func flash(color: Color, time: float) -> void:
	_body_material.albedo_color = color
	create_tween().tween_property(_body_material, "albedo_color", _lit(_color), time)


## magic: el golpe es una magia (solo cambia la animación).
func swing(_magic := false) -> void:
	_weapon.rotation.y = -1.4
	create_tween().tween_property(_weapon, "rotation:y", 0.0, 0.22)


func distance_to(other: Actor) -> float:
	return position.distance_to(other.position)


func in_attack_range(other: Actor) -> bool:
	return distance_to(other) <= stats.get_stat(&"attack_range") + 0.05 \
		and map.has_clear_line(position, other.position, 0.05)


func body_radius() -> float:
	return BODY_RADIUS * model.scale.x


## No se puede avanzar hacia dentro de otro cuerpo vivo (sí alejarse).
func can_step(target: Vector3) -> bool:
	var mine := body_radius()
	for node in get_tree().get_nodes_in_group(&"actors"):
		var other := node as Actor
		if other == self or not other.stats.is_alive():
			continue
		if ghost > 0.0 and other is Enemy:
			continue
		var gap := target.distance_to(other.position)
		if gap < mine + other.body_radius() and gap < position.distance_to(other.position):
			return false
	return true


func move_to(destination: Vector3) -> void:
	path = map.find_path(position, destination)


func stop() -> void:
	path = PackedVector3Array()


func face(point: Vector3) -> void:
	var dir := point - position
	if dir.length_squared() > 0.001:
		model.rotation.y = atan2(dir.x, dir.z)


## Avanza por el camino. Si algo le tapa el paso, rodea el obstáculo. Devuelve true si se movió.
func follow_path(delta: float, speed_factor := 1.0) -> bool:
	var step := stats.get_stat(&"move_speed") * delta * speed_factor
	var moved := false
	while step > 0.0 and not path.is_empty():
		var to := path[0] - position
		var dist := to.length()
		face(path[0])
		if dist <= step:
			if not can_step(path[0]):
				break
			position = path[0]
			path.remove_at(0)
			step -= dist
			moved = true
		else:
			var next: Variant = _free_step(to / dist, step)
			if next == null:
				break
			position = next
			moved = true
			step = 0.0
	blocked_time = 0.0 if moved else blocked_time + delta
	return moved


## Paso hacia la dirección pedida o, si está tapado, hacia los costados (sin atravesar muros).
## Cada cuerpo elige un lado distinto según su id, para que dos que se cruzan no se traben iguales.
func _free_step(direction: Vector3, step: float) -> Variant:
	var side := 1.0 if get_instance_id() % 2 == 0 else -1.0
	for angle: float in [0.0, 0.6, -0.6, 1.2, -1.2]:
		var candidate := position + direction.rotated(Vector3.UP, angle * side) * step
		if angle == 0.0:
			if can_step(candidate):
				return candidate
		elif map.fits(candidate, BODY_RADIUS) and can_step(candidate):
			return candidate
	return null


func _on_died() -> void:
	stop()
	_death_tween = create_tween()
	_death_tween.tween_property(model, "rotation:x", -PI / 2.0, 0.35)
	_death_tween.tween_interval(3.0)
	_death_tween.tween_callback(model.hide)


## Vuelve a la vida en la posición indicada.
func revive(at: Vector3) -> void:
	if _death_tween:
		_death_tween.kill()
	position = at
	model.rotation = Vector3.ZERO
	model.show()
	stagger = 0.0
	stop()
	stats.restore()


## El color de un personaje con su brillo aplicado.
func _lit(color: Color) -> Color:
	var factor := _brightness()
	return Color(color.r * factor, color.g * factor, color.b * factor, color.a)


func _brightness() -> float:
	return enemy_brightness


func _build_model() -> void:
	_body_material.albedo_color = _lit(_color)
	var body := CapsuleMesh.new()
	body.radius = 0.25
	body.height = 0.9
	_part(body, Vector3(0, 0.45, 0), _body_material)
	var head := SphereMesh.new()
	head.radius = 0.18
	head.height = 0.36
	_part(head, Vector3(0, 1.02, 0), _plain(Color("e0b48c")))
	var nose := BoxMesh.new()  # marca hacia dónde mira
	nose.size = Vector3(0.08, 0.08, 0.12)
	_part(nose, Vector3(0, 1.02, 0.18), _plain(Color("b8875f")))
	var weapon := BoxMesh.new()
	weapon.size = Vector3(0.08, 0.08, 0.75)
	model.add_child(_weapon)
	var blade := MeshInstance3D.new()
	blade.mesh = weapon
	blade.position = Vector3(0.33, 0.55, 0.3)
	blade.material_override = _plain(Color("cfd3da"))
	_weapon.add_child(blade)


func _plain(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = _lit(color)
	return mat


func _part(mesh: Mesh, pos: Vector3, material: Material) -> void:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = pos
	node.material_override = material
	model.add_child(node)
