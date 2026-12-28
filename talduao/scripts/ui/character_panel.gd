class_name CharacterPanel
extends PanelContainer
## Ventana de personaje (tecla C). Solo muestra datos.

var _player: Player
var _text := Label.new()


func setup(player: Player) -> void:
	_player = player
	position = Vector2(16, 100)
	visible = false
	_text.custom_minimum_size = Vector2(250, 0)
	add_child(_text)


func _process(_delta: float) -> void:
	if not visible or _player == null:
		return
	var s := _player.stats
	var progression := _player.progression
	var damage := DamageCalculator.damage_range(s)
	_text.text = "%s  nivel %d\nXP %d / %d\n\nVida %d\nManá %d\nGolpe %d a %d\nArmadura %d\nCrítico %.1f %%\nDaño crítico +%d %%\nVelocidad %.1f\nEvasión %d %%\nBloqueo %d %% (quita %d %%)" % [
		s.base.display_name, s.level, progression.xp, progression.xp_to_next(),
		s.max_hp(), s.max_mana(), damage.x, damage.y, s.get_stat(&"armor"),
		s.crit_chance() * 100.0, roundi(s.crit_damage()), s.get_stat(&"move_speed"),
		roundi(s.get_stat(&"evasion")), roundi(s.get_stat(&"block_chance")), roundi(s.get_stat(&"block_amount"))]
