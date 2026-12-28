class_name StatsComponent
extends Node
## Stats en tiempo de ejecución de una entidad.

signal changed
signal died

var base: CharacterStats
var level := 1
var hp := 0.0
var mana := 0.0
var regen_interval := 0.0  ## segundos entre recuperaciones (0 = no regenera)
var regen_percent := 0.0  ## % de la vida máxima por recuperación
var regen_speed := 1.0  ## multiplica la rapidez de la recuperación (descansando)
var _regen_timer := 0.0
var _modifiers: Dictionary = {}  # id -> StatModifier
var _timers: Dictionary = {}  # id -> segundos restantes


func setup(template: CharacterStats) -> void:
	base = template.duplicate(true)  # copia propia: nunca se toca la plantilla
	level = base.level
	hp = max_hp()
	mana = max_mana()


func get_stat(stat: StringName) -> float:
	var value: float = float(base.get(stat))
	var multiplier := 1.0
	for mod: StatModifier in _modifiers.values():
		if mod.stat != stat:
			continue
		if mod.type == StatModifier.Type.ADDITIVE:
			value += mod.value
		else:
			multiplier *= mod.value
	return value * multiplier


func max_hp() -> float:
	return maxf(get_stat(&"base_hp") + base.hp_per_level * (level - 1), 1.0)


func max_mana() -> float:
	return maxf(get_stat(&"base_mana") + base.mana_per_level * (level - 1), 0.0)


func crit_chance() -> float:
	return clampf(get_stat(&"crit_chance") + base.crit_per_level * (level - 1), 0.0, 1.0)


## % de daño extra de un golpe crítico (150 = el golpe vale 2,5 veces).
func crit_damage() -> float:
	return maxf(get_stat(&"crit_damage") + base.crit_damage_per_level * (level - 1), 0.0)


func is_alive() -> bool:
	return hp > 0.0


## Vida y maná al máximo (subir de nivel o revivir).
func restore() -> void:
	hp = max_hp()
	mana = max_mana()
	changed.emit()


func apply_modifier(mod: StatModifier) -> void:
	_modifiers[mod.id] = mod
	if mod.duration > 0.0:
		_timers[mod.id] = mod.duration
	changed.emit()


func remove_modifier(id: StringName) -> void:
	_modifiers.erase(id)
	_timers.erase(id)
	hp = minf(hp, max_hp())
	mana = minf(mana, max_mana())
	changed.emit()


func damage(amount: float) -> void:
	if not is_alive():
		return
	hp = maxf(hp - amount, 0.0)
	changed.emit()
	if not is_alive():
		died.emit()


## Devuelve lo que realmente curó.
func heal(amount: float) -> float:
	var gained := minf(amount, max_hp() - hp)
	hp += gained
	changed.emit()
	return gained


func restore_mana(amount: float) -> float:
	var gained := minf(amount, max_mana() - mana)
	mana += gained
	changed.emit()
	return gained


func spend_mana(amount: float) -> bool:
	if mana < amount:
		return false
	mana -= amount
	changed.emit()
	return true


func _physics_process(delta: float) -> void:
	if base == null or not is_alive():
		return
	for id: StringName in _timers.keys():
		_timers[id] -= delta
		if _timers[id] <= 0.0:
			remove_modifier(id)
	if regen_interval > 0.0 and hp < max_hp():
		_regen_timer += delta
		if _regen_timer >= regen_interval / maxf(regen_speed, 0.01):
			_regen_timer = 0.0
			heal(max_hp() * regen_percent / 100.0)
	else:
		_regen_timer = 0.0
	if mana < max_mana():
		mana = minf(mana + base.mana_regen * delta, max_mana())
		changed.emit()
