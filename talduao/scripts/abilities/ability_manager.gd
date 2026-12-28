class_name AbilityManager
extends Node
## Enfriamientos y costos. Hay uno por entidad (nunca global).

signal used(ability: Ability)

var _cooldowns: Dictionary = {}  # id -> segundos restantes


func remaining(ability: Ability) -> float:
	return _cooldowns.get(ability.id, 0.0)


func try_use(ability: Ability, caster: Actor, target: Actor, cooldown_override := -1.0) -> bool:
	if remaining(ability) > 0.0 or caster.stats.mana < ability.mana_cost:
		return false
	if not ability.execute(caster, target):
		return false
	caster.stats.spend_mana(ability.mana_cost)
	_cooldowns[ability.id] = cooldown_override if cooldown_override >= 0.0 else ability.cooldown
	used.emit(ability)
	return true


func _physics_process(delta: float) -> void:
	for id: StringName in _cooldowns.keys():
		_cooldowns[id] = maxf(_cooldowns[id] - delta, 0.0)
