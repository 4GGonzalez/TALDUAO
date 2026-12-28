class_name SpellAbility
extends Ability
## Magia: daño fijo (no resta la defensa), crítico propio opcional y efectos secundarios opcionales.
## Cada magia se escribe en su archivo data/habilidades/<id>.json (lo genera tools/excel_a_datos.py).

@export var damage := 10.0
@export var spell_range := 6.0
@export var crit_chance := 0.0  ## 0 a 1. Con 0 nunca hay crítico
@export var crit_damage := 50.0  ## % de daño EXTRA en un crítico (150 = x2,5)
## Cada efecto: {"tipo": "area_dano", "probabilidad": 0 a 1, "valor": % del daño de la magia,
## "radio": casillas, "duracion": segundos (0 = de golpe)}. Cada uno se sortea por separado.
var effects: Array = []


func reach(_caster: Actor) -> float:
	return spell_range


func execute(caster: Actor, target: Actor) -> bool:
	if target == null or not target.stats.is_alive():
		return false
	if caster.distance_to(target) > spell_range or not caster.map.has_clear_line(caster.position, target.position, 0.05):
		return false
	caster.swing(true)
	var hit := DamageCalculator.apply_crit(damage, crit_chance, crit_damage)
	var amount := maxi(roundi(hit.amount), 0)
	target.take_damage(amount, hit.crit, false, caster)
	for effect: Dictionary in effects:
		if randf() < float(effect.probabilidad):
			_apply_effect(caster, target, effect, amount)
	return true


func _apply_effect(caster: Actor, target: Actor, effect: Dictionary, amount: int) -> void:
	if effect.tipo != "area_dano" or not caster is Player:
		return
	var victims: Array[Actor] = []
	for node in caster.get_tree().get_nodes_in_group(&"enemies"):
		var other := node as Actor
		if other != target and other.stats.is_alive() and other.position.distance_to(target.position) <= float(effect.radio):
			victims.append(other)
	var total := amount * float(effect.valor) / 100.0
	var seconds := float(effect.get("duracion", 0))
	var ticks := maxi(ceili(seconds), 1)
	for tick in ticks:
		if tick == 0:
			_hit_all(victims, total / ticks)
		else:
			caster.get_tree().create_timer(float(tick)).timeout.connect(_hit_all.bind(victims, total / ticks))


func _hit_all(victims: Array[Actor], each: float) -> void:
	for victim in victims:
		if is_instance_valid(victim) and victim.stats.is_alive():
			victim.take_damage(maxi(roundi(each), 0), false)
