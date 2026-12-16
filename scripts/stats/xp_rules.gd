class_name XpRules
extends RefCounted
## Reglas de experiencia. Los valores vienen de balance.xlsx (hoja Reglas);
## estos son los de respaldo. El servidor Python deberá usar las mismas reglas.

static var base_xp := 30.0
static var xp_exponent := 1.6
static var xp_factor := 1.6  # XP del monstruo = xp_propia x factor ^ (nivel - 1)
static var player_ahead: Array = [1.0, 0.75, 0.5, 0.25, 0.15, 0.10, 0.0]  # índice = niveles de ventaja
static var monster_ahead: Array = [1.0, 0.90, 0.75, 0.50, 0.25]
static var death_penalty := 0.05


static func configure(rules: Dictionary) -> void:
	base_xp = float(rules.get("xp_base", base_xp))
	xp_exponent = float(rules.get("xp_exponente", xp_exponent))
	death_penalty = float(rules.get("penalizacion_muerte", death_penalty))
	xp_factor = float(rules.get("xp_factor_nivel", xp_factor))
	player_ahead = rules.get("reductor_jugador_delante", player_ahead)
	monster_ahead = rules.get("reductor_monstruo_delante", monster_ahead)


static func to_next(level: int) -> int:
	return roundi(base_xp * pow(level, xp_exponent))


static func monster_xp(monster: CharacterStats) -> float:
	return monster.own_xp * pow(xp_factor, monster.level - 1)


static func level_factor(player_level: int, monster_level: int) -> float:
	var difference := player_level - monster_level
	var table := player_ahead if difference >= 0 else monster_ahead
	return float(table[mini(absi(difference), table.size() - 1)])


static func reward(player_level: int, monster: CharacterStats) -> int:
	return roundi(monster_xp(monster) * level_factor(player_level, monster.level))


static func death_loss(level: int) -> int:
	return roundi(to_next(level) * death_penalty)
