class_name DamageCalculator
extends RefCounted
## Toda la matemática de daño vive acá (después se replica en el servidor).
##
## Daño crítico = daño x (1 + % / 100). Ej.: 20 con 150 % -> 50.
## Orden en un ataque físico: daño del golpe -> crítico -> se resta la defensa (mínimo 0).
## Las magias tienen daño fijo y no restan la defensa.


## Golpe mínimo (x) y máximo (y), con el crecimiento por nivel.
static func damage_range(attacker: StatsComponent) -> Vector2:
	var growth := attacker.base.damage_per_level * (attacker.level - 1)
	return Vector2(attacker.get_stat(&"damage_min") + growth, attacker.get_stat(&"damage_max") + growth)


## Sortea el crítico. chance va de 0 a 1; crit_damage es el % de daño EXTRA (150 = x2,5).
## Devuelve {"amount": float, "crit": bool}.
static func apply_crit(amount: float, chance: float, crit_damage: float) -> Dictionary:
	var crit := chance > 0.0 and randf() < chance
	return {"amount": amount * (1.0 + crit_damage / 100.0) if crit else amount, "crit": crit}


## Ataque físico. Devuelve {"amount": int, "crit": bool}
static func roll(attacker: StatsComponent, defender: StatsComponent, multiplier := 1.0) -> Dictionary:
	var limits := damage_range(attacker)
	var raw := randf_range(limits.x, limits.y) * multiplier
	var hit := apply_crit(raw, attacker.crit_chance(), attacker.crit_damage())
	var defense := maxf(defender.get_stat(&"armor"), 0.0)
	return {"amount": maxi(roundi(hit.amount - defense), 0), "crit": hit.crit}
