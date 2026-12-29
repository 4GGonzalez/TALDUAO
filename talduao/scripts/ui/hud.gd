class_name Hud
extends CanvasLayer
## Interfaz: solo muestra datos, no decide nada.

var _hp_bar: ProgressBar
var _mana_bar: ProgressBar
var _hp_label := Label.new()
var _mana_label := Label.new()
var _skill_label := Label.new()
var _loot_box := VBoxContainer.new()  # lo obtenido, abajo a la izquierda
var _panel := CharacterPanel.new()
var _xp_label := Label.new()
var _xp_bar: ProgressBar
var _message := Label.new()
var _player: Player
var _map_view := MapView.new()
var _abilities: Array = []


func setup(player: Player, map_name: String, abilities: Array) -> void:
	_player = player
	_abilities = abilities
	_abilities.sort_custom(func(a: Ability, b: Ability): return a.key < b.key)
	var title := Label.new()
	title.text = "TalduAO v%s   %s" % [ProjectSettings.get_setting("application/config/version", "?"), map_name] + "\nWASD: mover    Clic: atacar    Espacio: atacar hacia el mouse    Clic derecho: Golpe poderoso\nClic sobre un santuario cercano: guardar    M: mapa    F3: colisiones    C: personaje    P: descansar    Rueda: zoom    R: revivir"
	title.position = Vector2(16, 12)
	add_child(title)

	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	box.offset_left = 16
	box.offset_top = -200
	box.offset_bottom = -16
	add_child(box)
	_hp_bar = _bar(box, Color("b3261e"), _hp_label)
	_mana_bar = _bar(box, Color("2457c5"), _mana_label)
	_xp_bar = _bar(box, Color("8a6d1d"), _xp_label)
	box.add_child(_skill_label)

	_loot_box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_loot_box.offset_left = 16
	_loot_box.offset_top = -330
	_loot_box.offset_bottom = -210
	_loot_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_loot_box.alignment = BoxContainer.ALIGNMENT_END
	_loot_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_loot_box)
	add_child(_panel)
	_panel.setup(player)

	_message.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_message.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.add_theme_font_size_override("font_size", 32)
	add_child(_message)


func setup_map(map: IsoMap, exploration: Exploration, chests: Array, points: Array) -> void:
	add_child(_map_view)
	_map_view.setup(map, exploration, _player, chests, points)


func toggle_map() -> void:
	_map_view.visible = not _map_view.visible
	_map_view.queue_redraw()


func show_message(text: String) -> void:
	_message.text = text


## Línea chica de lo obtenido (se desvanece sola).
func log_loot(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.modulate = Color("ffe9a8")
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 4)
	_loot_box.add_child(label)
	while _loot_box.get_child_count() > 6:
		_loot_box.get_child(0).queue_free()
		_loot_box.remove_child(_loot_box.get_child(0))
	var tween := label.create_tween()
	tween.tween_interval(4.0)
	tween.tween_property(label, "modulate:a", 0.0, 1.0)
	tween.tween_callback(label.queue_free)


## Mensaje que se borra solo.
func flash_message(text: String, seconds := 2.5) -> void:
	show_message(text)
	get_tree().create_timer(seconds).timeout.connect(
		func():
			if _message.text == text:
				show_message(""))


func toggle_stats() -> void:
	_panel.visible = not _panel.visible


func _bar(parent: Control, color: Color, label: Label) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(260, 24)
	bar.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	bar.add_theme_stylebox_override("fill", fill)
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bar.add_child(label)
	parent.add_child(bar)
	return bar


func _process(_delta: float) -> void:
	if _player == null:
		return
	var s := _player.stats
	_hp_bar.max_value = s.max_hp()
	_hp_bar.value = s.hp
	_hp_label.text = "Vida %d / %d" % [ceili(s.hp), s.max_hp()]
	_mana_bar.max_value = s.max_mana()
	_mana_bar.value = s.mana
	_mana_label.text = "Maná %d / %d" % [floori(s.mana), s.max_mana()]
	var lines: Array[String] = []
	for skill: Ability in _abilities:
		var wait := _player.abilities.remaining(skill)
		lines.append("[%s] %s (%d maná): %s" % [skill.key, skill.display_name, skill.mana_cost,
			"lista" if wait <= 0.0 else "%.1f s" % wait])
	for id: String in _player.potion_defs:
		var potion: Dictionary = _player.potion_defs[id]
		var cooldown := _player.potion_cooldown(id)
		lines.append("[%s] %s x%d: %s" % [String(potion.tecla).to_upper(), potion.nombre,
			_player.potions.get(id, 0), "lista" if cooldown <= 0.0 else "%.1f s" % cooldown])
	_skill_label.text = "\n".join(lines)
	var progression := _player.progression
	_xp_bar.max_value = progression.xp_to_next()
	_xp_bar.value = progression.xp
	_xp_label.text = "Nivel %d   XP %d / %d" % [s.level, progression.xp, progression.xp_to_next()]
