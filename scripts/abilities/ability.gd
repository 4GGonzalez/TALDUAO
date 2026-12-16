class_name Ability
extends Resource
## Datos de una habilidad. Cada tipo nuevo hereda y redefine execute().

@export var id: StringName
@export var display_name := "Habilidad"
@export var cooldown := 1.0
@export var mana_cost := 0.0
@export var key := ""  ## tecla que la lanza (vacío = ninguna)


func execute(_caster: Actor, _target: Actor) -> bool:
	return false


## Distancia máxima a la que se puede lanzar sobre un objetivo.
func reach(caster: Actor) -> float:
	return caster.stats.get_stat(&"attack_range")
