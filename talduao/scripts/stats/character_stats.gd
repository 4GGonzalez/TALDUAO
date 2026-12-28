class_name CharacterStats
extends Resource
## Plantilla de stats. Se edita en los .tres de data/stats.

@export var display_name := "Sin nombre"
@export var level := 1
@export_group("Combate")
@export var damage_min := 7.0
@export var damage_max := 9.0
@export var armor := 0.0
@export_range(0.0, 1.0) var crit_chance := 0.05
@export var crit_damage := 50.0  ## % de daño EXTRA en un crítico (150 = el golpe vale 2,5 veces)
@export var attack_range := 1.2
@export var attack_cooldown := 1.0
@export_group("Defensa (en %)")
@export_range(0.0, 100.0) var block_chance := 0.0  ## probabilidad de bloquear con escudo
@export_range(0.0, 100.0) var block_amount := 100.0  ## % del daño que quita un bloqueo (100 = todo)
@export_range(0.0, 100.0) var evasion := 0.0  ## probabilidad de evadir el golpe
@export_group("Movimiento e IA")
@export var move_speed := 3.5
@export var aggro_radius := 6.0
@export_group("Recursos")
@export var base_hp := 50.0
@export var base_mana := 20.0
@export var mana_regen := 2.0
@export_group("Crecimiento por nivel")
@export var hp_per_level := 0.0
@export var mana_per_level := 0.0
@export var damage_per_level := 0.0
@export var crit_per_level := 0.0  ## 0.003 = +0,3 %
@export var crit_damage_per_level := 0.0  ## puntos de % de daño crítico por nivel
@export_group("Experiencia (solo monstruos)")
@export var own_xp := 0
@export_range(1, 5) var tier := 1
