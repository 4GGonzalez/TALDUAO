class_name StatModifier
extends Resource
## Bono temporal o de equipo. El id permite reemplazarlo o quitarlo.

enum Type { ADDITIVE, MULTIPLICATIVE }

@export var id: StringName
@export var stat: StringName
@export var type := Type.ADDITIVE
@export var value := 0.0
@export var duration := 0.0  ## 0 = permanente
