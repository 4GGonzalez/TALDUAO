class_name MeleeAbility
extends Ability
## Golpe cuerpo a cuerpo. Con can_miss se puede lanzar al aire.

@export var damage_multiplier := 1.0
@export var can_miss := false


func execute(caster: Actor, target: Actor) -> bool:
	if target == null:
		if can_miss:
			caster.swing()
		return can_miss
	if not target.stats.is_alive() or not caster.in_attack_range(target):
		return false
	caster.swing()
	var hit := DamageCalculator.roll(caster.stats, target.stats, damage_multiplier)
	if hit.evaded:
		target.avoid(&"evasion")
		return true
	if hit.blocked:
		target.avoid(&"bloqueo")
		if hit.amount <= 0:
			return true
	target.take_damage(hit.amount, hit.crit, not is_equal_approx(damage_multiplier, 1.0), caster)
	return true
