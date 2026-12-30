class_name Player
extends Actor
## Personaje del jugador. Recibe órdenes; no lee el teclado directamente
## (así las mismas órdenes podrán viajar al servidor).

const FRONT_ARC := 70.0  # grados a cada lado en el ataque libre
const FACE_LOCK := 0.25  # tiempo que sigue mirando hacia donde atacó
const HIT_FRONT := 60.0  # grados: un golpe de más adelante que esto es "de frente"
const HIT_BEHIND := 110.0  # grados: de más atrás que esto es "por la espalda"

var basic_attack: Ability
var power_strike: Ability
var skills := {}  # id -> Ability (todas las de data/habilidades)
signal potion_used(id: String, amount: float, is_life: bool)

var enemies: Array[Enemy] = []
var potion_defs := {}  # id -> fila de la hoja Pociones
var potions := {}  # id -> cantidad
var _potion_cd := {}
var progression := Progression.new()
var move_direction := Vector3.ZERO  ## dirección pedida con WASD, en el plano
var hero: HeroModel
var resting := false  ## sentado descansando (tecla P)
var rest_speed := 2.0  ## cuántas veces más rápido regenera la vida al descansar
var _face_lock := 0.0


func setup_abilities(defs: Dictionary) -> void:
	skills = defs
	power_strike = defs[&"golpe_poderoso"]
	# El ataque básico no está en la hoja Habilidades: sale del personaje (daño, rango, cooldown y crítico).
	var basic := MeleeAbility.new()
	basic.id = &"basic_attack"
	basic.display_name = "Ataque básico"
	basic.can_miss = true
	basic.cooldown = stats.get_stat(&"attack_cooldown")
	basic_attack = basic


func setup_potions(defs: Array) -> void:
	for row: Dictionary in defs:
		potion_defs[row.id] = row
		potions[row.id] = int(row.inicial)


func potion_cooldown(id: String) -> float:
	return _potion_cd.get(id, 0.0)


## Devuelve "" si se bebió; si no, el motivo.
func use_potion(id: String) -> String:
	if not stats.is_alive() or not potion_defs.has(id):
		return "No podés usar pociones"
	var def: Dictionary = potion_defs[id]
	if int(potions.get(id, 0)) <= 0:
		return "Sin " + String(def.nombre).to_lower() + "s"
	if potion_cooldown(id) > 0.0:
		return "Poción en espera"
	var is_life: bool = def.recurso == "vida"
	var maximum := stats.max_hp() if is_life else stats.max_mana()
	if (stats.hp if is_life else stats.mana) >= maximum:
		return "Vida llena" if is_life else "Maná lleno"
	var amount := float(def.valor) * (maximum / 100.0 if def.porcentaje == "si" else 1.0)
	var gained := stats.heal(amount) if is_life else stats.restore_mana(amount)
	potions[id] = int(potions[id]) - 1
	_potion_cd[id] = float(def.enfriamiento)
	potion_used.emit(id, gained, is_life)
	return ""


## En la zona segura no se recibe daño.
func take_damage(amount: int, crit := false, boosted := false, source: Actor = null) -> void:
	if map.is_safe(position):
		return
	stop_rest()  # recibir un golpe lo levanta
	super(amount, crit, boosted, source)


## Anima el golpe recibido según de dónde vino (adelante, atrás o un costado) y su fuerza.
func _on_hit(source: Actor, strong: bool) -> void:
	var angle := 0.0  # grados; positivo = a su izquierda
	if source != null:
		var forward := Vector3(sin(model.rotation.y), 0.0, cos(model.rotation.y))
		var to_source := source.position - position
		to_source.y = 0.0
		if to_source.length_squared() > 0.0001:
			angle = rad_to_deg(forward.signed_angle_to(to_source, Vector3.UP))
	var behind := absf(angle) > HIT_BEHIND
	var front := absf(angle) < HIT_FRONT
	var animation: StringName
	if strong:
		var left := randf() < 0.5 if (behind or front) else angle > 0.0  # de frente o por la espalda: al azar
		animation = &"Golpe_fuerte_izquierda" if left else &"Golpe_fuerte_derecha"
	elif behind:
		animation = &"Golpe_atras"
	elif front:
		animation = &"Golpe_frente" if randf() < 0.5 else &"Golpeado"
	else:
		animation = &"Golpeado"
	hero.hurt(animation, strong)


func _ready() -> void:
	progression.setup(stats)
	add_child(progression)


func avoid(kind: StringName) -> void:
	if map.is_safe(position) or not stats.is_alive():
		return
	super(kind)
	stop_rest()
	hero.defend(&"Defender" if kind == &"bloqueo" else &"Esquivar")


## Mira hacia un punto (el mouse) y mantiene la mirada un instante.
func aim_toward(point: Vector3) -> void:
	if _can_act():
		face(point)
		_face_lock = FACE_LOCK


## Ataque a un objetivo concreto (clic). Fuera de rango no hace nada.
func order_attack(enemy: Actor) -> void:
	if _can_act() and enemy and enemy.stats.is_alive() and in_attack_range(enemy):
		_strike(basic_attack, enemy)


## Ataque libre (barra espaciadora): pega al enemigo de enfrente o al aire.
func order_free_attack() -> void:
	if _can_act():
		_strike(basic_attack, enemy_in_front())


func order_power_strike(enemy: Actor) -> void:
	order_ability(power_strike, enemy)


## Lanza una habilidad (golpe o magia) sobre el objetivo, o sobre el enemigo de enfrente.
func order_ability(ability: Ability, enemy: Actor) -> void:
	if not _can_act():
		return
	var reach := ability.reach(self)
	if enemy == null:
		enemy = enemy_in_front(reach)
	if enemy and enemy.stats.is_alive() and distance_to(enemy) <= reach + 0.05:
		if _strike(ability, enemy):
			flash(Color("ffd23f") if ability is MeleeAbility else Color("b48cff"), 0.3)


## El enemigo más cercano dentro del arco frontal y de la distancia (por omisión, el alcance del arma).
func enemy_in_front(reach := -1.0) -> Enemy:
	var forward := Vector3(sin(model.rotation.y), 0.0, cos(model.rotation.y))
	var best: Enemy = null
	for enemy in enemies:
		if not enemy.stats.is_alive():
			continue
		if reach < 0.0:
			if not in_attack_range(enemy):
				continue
		elif distance_to(enemy) > reach or not map.has_clear_line(position, enemy.position, 0.05):
			continue
		if forward.angle_to(enemy.position - position) > deg_to_rad(FRONT_ARC):
			continue
		if best == null or distance_to(enemy) < distance_to(best):
			best = enemy
	return best


func _can_act() -> bool:
	return stats.is_alive() and stagger <= 0.0


func _strike(ability: Ability, enemy: Actor) -> bool:
	if abilities.remaining(basic_attack) > 0.0 and ability == basic_attack:
		return false
	var wait := stats.get_stat(&"attack_cooldown") if ability == basic_attack else -1.0
	var previous := model.rotation.y
	if enemy:
		face(enemy.position)
	if not abilities.try_use(ability, self, enemy, wait):
		model.rotation.y = previous
		return false
	_face_lock = FACE_LOCK
	return true


func _brightness() -> float:
	return Actor.player_brightness


func _build_model() -> void:
	hero = HeroModel.new()
	hero.brightness = Actor.player_brightness
	model.add_child(hero)


func flash(color: Color, time: float) -> void:
	hero.flash(color, time)


## Sentarse a descansar o levantarse. Devuelve true si quedó sentado.
func toggle_rest() -> bool:
	if resting:
		stop_rest()
	elif _can_act() and move_direction == Vector3.ZERO:
		resting = true
		stats.regen_speed = rest_speed
		hero.sit()
	return resting


func stop_rest() -> void:
	if not resting:
		return
	resting = false
	stats.regen_speed = 1.0
	hero.stand(move_direction != Vector3.ZERO)


func swing(magic := false) -> void:
	stop_rest()
	hero.act(&"Magia" if magic else &"Atacar")


## Agacharse a recoger algo (por ejemplo, el contenido de un cofre).
func pickup(at: Vector3) -> void:
	if _can_act():
		stop_rest()
		face(at)
		_face_lock = FACE_LOCK
		hero.act(&"Recoger")


## Animación de rezo al activar un santuario.
func pray(at: Vector3) -> void:
	if _can_act():
		stop_rest()
		face(at)
		_face_lock = FACE_LOCK
		hero.act(&"Rezar")


func _on_died() -> void:
	stop_rest()
	stop()
	hero.die()
	_death_tween = create_tween()
	_death_tween.tween_interval(3.0)
	_death_tween.tween_callback(model.hide)


func revive(at: Vector3) -> void:
	super(at)
	hero.reset()


func _physics_process(delta: float) -> void:
	var from := position
	_move(delta)
	hero.update(delta, from.distance_to(position) / delta)


func _move(delta: float) -> void:
	_face_lock -= delta
	for id: String in _potion_cd.keys():
		_potion_cd[id] = maxf(_potion_cd[id] - delta, 0.0)
	if not stats.is_alive():
		return
	if stagger > 0.0:
		stagger -= delta
		return
	if move_direction != Vector3.ZERO:
		stop_rest()
		var direction := move_direction.normalized()
		var step := direction * stats.get_stat(&"move_speed") * delta
		for part: Vector3 in [step, Vector3(step.x, 0.0, 0.0), Vector3(0.0, 0.0, step.z)]:
			var target := map.slide(position, part, BODY_RADIUS)
			if can_step(target):
				position = target
				break
		if _face_lock <= 0.0:
			face(position + direction)
