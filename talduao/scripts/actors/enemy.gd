class_name Enemy
extends Actor
## IA hostil. Estados: idle (patrulla cerca de su origen), chase (persigue y ataca),
## search (va a donde vio por última vez al jugador y espera) y return (vuelve al origen).
## Si ve o recibe daño, avisa a los hostiles cercanos.

const WINDUP := 0.4
const LEASH := 11.0  # distancia máxima al origen al perseguir
const LOSE_SIGHT_TIME := 1.5  # segundos sin ver al jugador antes de buscarlo
const KEEP_SIGHT_FACTOR := 1.6  # una vez que te vio, te sigue viendo más lejos
const PATROL_SPEED := 0.5
const STUCK_TIME := 1.0  # segundos sin avanzar antes de atravesar a otros hostiles
const GHOST_TIME := 0.7
const RETURN_LOCK := 3.0  # después de rendirse por la distancia, ignora avisos y al jugador este tiempo

var player: Player
var attack := MeleeAbility.new()  ## golpe básico de los monstruos (el cooldown sale de su fila del Excel)

var state: StringName = &"idle"
var home := Vector3.ZERO
var respawn_seconds := 15.0
var boss_id := ""  ## no vacío = jefe; el id es estable por semilla (la puerta lo usa en la etapa 5)
var is_final_boss := false
var patrol_radius := 0.0  ## 0 = se queda quieto
var alert_radius := 8.0
var search_time := 4.0
var _dead_time := 0.0
var _windup := 0.0
var _repath := 0.0
var _patrol_wait := 1.0
var _lost := 0.0
var _search_left := 0.0
var _last_seen := Vector3.ZERO
var _return_lock := 0.0


func _init() -> void:
	attack.id = &"basic_attack"
	attack.can_miss = true


func _ready() -> void:
	add_to_group(&"enemies")


func _physics_process(delta: float) -> void:
	if not stats.is_alive():
		_wait_respawn(delta)
		return
	if stagger > 0.0:
		stagger -= delta
		_windup = 0.0  # un golpe fuerte interrumpe su ataque
		return
	_return_lock = maxf(_return_lock - delta, 0.0)
	ghost = maxf(ghost - delta, 0.0)
	if blocked_time >= STUCK_TIME and ghost <= 0.0:
		ghost = GHOST_TIME  # atascado contra otros: pasa a través para no quedar trabado
		blocked_time = 0.0
	match state:
		&"idle":
			if _sees_player(1.0) and _return_lock <= 0.0:
				_start_chase(true)
			else:
				_patrol(delta)
		&"chase":
			_chase(delta)
		&"search":
			_search(delta)
		&"return":
			if _return_lock <= 0.0 and position.distance_to(home) < LEASH - 2.0 and _sees_player(1.0):
				_start_chase(true)
				return
			follow_path(delta)
			if path.is_empty():
				state = &"idle"


func take_damage(amount: int, crit := false, boosted := false, source: Actor = null) -> void:
	super(amount, crit, boosted, source)
	if stats.is_alive() and state != &"chase":
		_return_lock = 0.0  # si lo golpean, vuelve a pelear
		_start_chase(true)


## Otro hostil cercano vio al jugador: va hacia donde está.
func hear_alert(at: Vector3) -> void:
	if stats.is_alive() and _return_lock <= 0.0 and (state == &"idle" or state == &"return" or state == &"search"):
		_last_seen = at
		_start_chase(false)


## Reaparece siempre, esté o no el jugador cerca.
func _wait_respawn(delta: float) -> void:
	_dead_time += delta
	if _dead_time < respawn_seconds:
		return
	_dead_time = 0.0
	_windup = 0.0
	_lost = 0.0
	state = &"idle"
	revive(home)


func _sees_player(range_factor: float) -> bool:
	return player.stats.is_alive() and not map.is_safe(player.position) \
		and distance_to(player) <= stats.get_stat(&"aggro_radius") * range_factor \
		and map.has_clear_line(position, player.position, 0.05)


func _start_chase(alert_others: bool) -> void:
	state = &"chase"
	blocked_time = 0.0
	_lost = 0.0
	_repath = 0.0
	if _sees_player(KEEP_SIGHT_FACTOR):
		_last_seen = player.position
	if not alert_others:
		return
	for node in get_tree().get_nodes_in_group(&"enemies"):
		var other := node as Enemy
		if other != self and position.distance_to(other.position) <= alert_radius:
			other.hear_alert(_last_seen)


func _patrol(delta: float) -> void:
	if patrol_radius <= 0.0:
		return
	if not path.is_empty():
		follow_path(delta, PATROL_SPEED)
		return
	blocked_time = 0.0
	_patrol_wait -= delta
	if _patrol_wait > 0.0:
		return
	_patrol_wait = randf_range(2.0, 5.0)
	var angle := randf() * TAU
	var target := home + Vector3(cos(angle), 0.0, sin(angle)) * randf_range(1.0, patrol_radius)
	if map.is_walkable(map.world_to_cell(target)):
		move_to(target)


func _search(delta: float) -> void:
	if _sees_player(1.0):
		_start_chase(true)
		return
	if not path.is_empty():
		follow_path(delta)
		return
	blocked_time = 0.0
	_search_left -= delta
	if _search_left <= 0.0:
		state = &"return"
		move_to(home)


func _chase(delta: float) -> void:
	if not player.stats.is_alive() or position.distance_to(home) > LEASH:
		_give_up()
		return
	var seeing := _sees_player(KEEP_SIGHT_FACTOR)
	if seeing:
		_last_seen = player.position
		_lost = 0.0
	else:
		_lost += delta
		if _lost >= LOSE_SIGHT_TIME:
			state = &"search"
			_search_left = search_time
			_windup = 0.0
			move_to(_last_seen)
			return
	if _windup > 0.0:
		blocked_time = 0.0
		_windup -= delta
		if _windup <= 0.0:
			abilities.try_use(attack, self, player, stats.get_stat(&"attack_cooldown"))
	elif seeing and in_attack_range(player):
		blocked_time = 0.0
		stop()
		face(player.position)
		if abilities.remaining(attack) <= 0.0:
			_windup = WINDUP
			flash(Color("ff3b30"), WINDUP)
	else:
		_repath -= delta
		if _repath <= 0.0 or path.is_empty():
			move_to(player.position if seeing else _last_seen)
			_repath = 0.3
		follow_path(delta)


func _give_up() -> void:
	state = &"return"
	_return_lock = RETURN_LOCK
	_windup = 0.0
	move_to(home)
