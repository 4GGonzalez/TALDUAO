class_name GameData
extends RefCounted
## Datos de balance. Salen de balance.xlsx (se convierten con tools/excel_a_datos.py).

const DIR := "res://data/balance/"
const ABILITY_DIR := "res://data/habilidades/"

var rules := {}
var monsters := {}  # id -> {"stats": CharacterStats, "color": Color, "scale": float}
var characters := {}  # id -> CharacterStats
var potions: Array = []
var camps: Array = []
var chests: Array = []
var zones: Array[Rect2i] = []
var abilities := {}  # id -> Ability (una por archivo de data/habilidades)
var save_points: Array = []
var visual := {}  # luz y ambiente (hoja Visual); si falta, el juego usa sus valores por defecto
var spawn_cell := Vector2i.ZERO


func load_all() -> bool:
	var raw_rules: Variant = _read("reglas")
	var raw_monsters: Variant = _read("monstruos")
	var raw_zones: Variant = _read("zonas")
	var raw_camps: Variant = _read("campamentos")
	var raw_chests: Variant = _read("cofres")
	var raw_characters: Variant = _read("personajes")
	var raw_potions: Variant = _read("pociones")
	var raw_save_points: Variant = _read("puntos_guardado")
	if raw_rules == null or raw_monsters == null or raw_zones == null or raw_camps == null or raw_chests == null or raw_characters == null or raw_potions == null or raw_save_points == null:
		return false
	rules = raw_rules
	if FileAccess.file_exists(DIR + "visual.json"):
		var raw_visual: Variant = _read("visual")
		if raw_visual is Dictionary:
			visual = raw_visual
	for row: Dictionary in raw_monsters:
		monsters[row.id] = _monster(row)
	for row: Dictionary in raw_characters:
		characters[row.id] = _character(row)
	if not characters.has("guerrero"):
		push_error("Falta el personaje guerrero en la hoja Personajes")
		return false
	potions = raw_potions
	save_points = raw_save_points
	if not _load_abilities():
		return false
	camps = raw_camps
	chests = raw_chests
	for zone: Dictionary in raw_zones:
		var center := Vector2i(int(zone.x), int(zone.z))
		var half := int(zone.mitad)
		zones.append(Rect2i(center.x - half, center.y - half, half * 2 + 1, half * 2 + 1))
		if str(zone.get("inicio", "no")) == "si":
			spawn_cell = center
	for camp: Dictionary in camps:
		if not monsters.has(camp.monstruo):
			push_error("Campamento %s usa un monstruo que no existe: %s" % [camp.id, camp.monstruo])
			return false
	return true


func _character(row: Dictionary) -> CharacterStats:
	var stats := CharacterStats.new()
	stats.display_name = row.nombre
	stats.level = int(row.nivel)
	stats.base_hp = float(row.vida)
	stats.hp_per_level = float(row.vida_por_nivel)
	stats.base_mana = float(row.mana)
	stats.mana_per_level = float(row.mana_por_nivel)
	stats.damage_min = float(row.dano_min)
	stats.damage_max = float(row.dano_max)
	stats.damage_per_level = float(row.dano_por_nivel)
	stats.armor = float(row.armadura)
	stats.crit_chance = float(row.critico)
	stats.crit_per_level = float(row.critico_por_nivel)
	stats.crit_damage = float(row.critico_dano)
	stats.crit_damage_per_level = float(row.critico_dano_por_nivel)
	stats.attack_range = float(row.rango)
	stats.attack_cooldown = float(row.cooldown)
	stats.move_speed = float(row.velocidad)
	stats.mana_regen = float(row.regen_mana)
	stats.block_chance = float(row.get("bloqueo", 0))
	stats.block_amount = float(row.get("bloqueo_dano", 100))
	stats.evasion = float(row.get("evasion", 0))
	return stats


func _monster(row: Dictionary) -> Dictionary:
	var stats := CharacterStats.new()
	stats.display_name = row.nombre
	stats.level = int(row.nivel)
	stats.tier = int(row.tier)
	stats.own_xp = int(row.xp_propia)
	stats.base_hp = float(row.vida)
	stats.hp_per_level = float(row.vida_por_nivel)
	stats.damage_min = float(row.dano_min)
	stats.damage_max = float(row.dano_max)
	stats.damage_per_level = float(row.dano_por_nivel)
	stats.armor = float(row.armadura)
	stats.crit_chance = float(row.critico)
	stats.crit_damage = float(row.critico_dano)
	stats.attack_range = float(row.rango)
	stats.attack_cooldown = float(row.cooldown)
	stats.move_speed = float(row.velocidad)
	stats.aggro_radius = float(row.aggro)
	stats.base_mana = 26.0
	return {"stats": stats, "color": Color(str(row.color)), "scale": float(row.escala), "patrol": float(row.get("patrulla_radio", 0))}


## Lee un archivo por habilidad de data/habilidades.
func _load_abilities() -> bool:
	var dir := DirAccess.open(ABILITY_DIR)
	if dir == null:
		push_error("Falta la carpeta " + ABILITY_DIR + ". Corré tools/actualizar_datos.bat")
		return false
	for file in dir.get_files():
		if not file.ends_with(".json"):
			continue
		var row: Variant = JSON.parse_string(FileAccess.get_file_as_string(ABILITY_DIR + file))
		if row == null:
			push_error("No se pudo leer " + ABILITY_DIR + file)
			return false
		abilities[StringName(row.id)] = _ability(row)
	if not abilities.has(&"golpe_poderoso"):
		push_error("Falta la habilidad golpe_poderoso en la hoja Habilidades")
		return false
	return true


func _ability(row: Dictionary) -> Ability:
	var ability: Ability
	if row.tipo == "magia":
		var spell := SpellAbility.new()
		spell.damage = float(row.dano)
		spell.spell_range = float(row.alcance)
		spell.crit_chance = float(row.critico)
		spell.crit_damage = float(row.critico_dano)
		spell.effects = row.efectos
		ability = spell
	else:
		var melee := MeleeAbility.new()
		melee.damage_multiplier = float(row.multiplicador)
		melee.can_miss = str(row.puede_fallar) == "si"
		ability = melee
	ability.id = StringName(row.id)
	ability.display_name = row.nombre
	ability.cooldown = float(row.enfriamiento)
	ability.mana_cost = float(row.mana)
	ability.key = str(row.tecla)
	return ability


func _read(file: String) -> Variant:
	var path := DIR + file + ".json"
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed == null:
		push_error("No se pudo leer " + path + ". Corré tools/actualizar_datos.bat")
	return parsed
