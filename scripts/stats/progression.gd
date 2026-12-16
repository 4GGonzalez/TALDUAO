class_name Progression
extends Node
## Experiencia y nivel. El crecimiento por nivel es fijo y sale de la plantilla.

signal changed
signal leveled_up(level: int)

var stats: StatsComponent
var xp := 0


func setup(stats_component: StatsComponent) -> void:
	stats = stats_component


## XP necesaria para pasar del nivel actual al siguiente.
func xp_to_next() -> int:
	return XpRules.to_next(stats.level)


## Puede subir varios niveles de una vez.
func add_xp(amount: int) -> void:
	xp += amount
	var gained := false
	while xp >= xp_to_next():
		xp -= xp_to_next()
		stats.level += 1
		gained = true
	if gained:
		stats.restore()
		leveled_up.emit(stats.level)
	changed.emit()


## Pierde XP del nivel actual; nunca baja de nivel. Devuelve lo perdido.
func apply_death_penalty() -> int:
	var lost := mini(XpRules.death_loss(stats.level), xp)
	xp -= lost
	changed.emit()
	return lost
