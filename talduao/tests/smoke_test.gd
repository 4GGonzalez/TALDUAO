extends SceneTree
## godot --headless --script res://tests/smoke_test.gd

var _main: Node
var _frames := 0
var _failed := false
var _step := 0
var _hits_taken := 0


func _initialize() -> void:
	root.set_meta(&"mapa_fijo", true)  # mapa de la hoja Campamentos
	root.set_meta(&"sin_guardado", true)  # la prueba no escribe el archivo de guardado
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)


func check(ok: bool, text: String) -> void:
	print(("OK    " if ok else "FALLA ") + text)
	_failed = _failed or not ok


func _physics_process(_delta: float) -> bool:
	_frames += 1
	var player: Player = _main.player
	var map: IsoMap = _main.map
	if _frames == 2:
		check(FileAccess.file_exists("res://data/balance/monstruos.json"), "datos de balance generados desde el Excel")
		check(_main.enemies.size() >= 60, "más de 60 monstruos en campamentos")
		check(map.is_safe(player.position), "la partida empieza en zona segura")
		check(_main.enemies.map(func(e): return e.stats.level).max() > 5, "hay monstruos de distintos niveles")
		check(map.size == Vector2i(80, 80), "mapa 80x80")
		for y in map.size.y:
			check_row(map, y)
		var path := map.find_path(player.position, _main.enemies[1].position)
		check(not path.is_empty(), "hay camino hasta el bruto")
		var prev := player.position
		var clear := true
		for p in path:
			clear = clear and map.has_clear_line(prev, p)
			prev = p
		check(clear, "el camino no atraviesa obstáculos")
		player.stats.base.base_hp = 5000.0  # inmortal para la prueba
		player.stats.hp = player.stats.max_hp()
		player.damaged.connect(func(_a, _b, _c, _d): _hits_taken += 1)
		check(is_equal_approx(player.stats.get_stat(&"evasion"), float(_main.player_template.evasion)), "evasión cargada del personaje")
		player.stats.base.evasion = 0.0  # sin azar en el resto de las pruebas
		player.stats.base.block_chance = 0.0
		_check_avoid(player)
		_check_rest(player)
		_check_controls(player, map)
		_check_ai(player, map)
		_check_exploration(player, map)
		_check_crowd(player, map)
		_check_damage_rules(player)
		_check_spells(player)
		_check_hero(player)
		_check_hits(player)
		_check_save_points(player, map)
		var inside := player.stats.hp
		player.take_damage(50)
		check(player.stats.hp == inside, "sin daño en zona segura")
		for other in _main.enemies.slice(2):
			other.process_mode = Node.PROCESS_MODE_DISABLED  # solo pelean el goblin y el bruto de la prueba
		_stand_next_to(player, 0)
	if _frames > 2 and _step < 2:
		var enemy: Enemy = _main.enemies[_step]
		if not enemy.stats.is_alive():
			check(true, "%s derrotado" % enemy.stats.base.display_name)
			_step += 1
			if _step < 2:
				_stand_next_to(player, _step)
		elif _step == 0:
			player.order_attack(enemy)
		else:
			player.face(enemy.position)
			player.order_free_attack()
			player.order_power_strike(enemy)
	if _step == 2:
		check(_hits_taken > 0, "los enemigos hacen daño")
		_check_progression(player)
		_step = 3
	if _step == 3:
		# El jugador espera junto al origen del goblin: debe reaparecer igual.
		player.position = _main.enemies[0].home + Vector3(-2.0, 0, 0)
		if _main.enemies.all(func(e): return e.stats.is_alive()):
			check(true, "los enemigos reaparecen con el jugador cerca")
			var xp := player.progression.xp
			player.stats.damage(1.0e9)
			check(xp - player.progression.xp == 9, "morir en nivel 3 quita 9 XP")
			player.progression.xp = 3
			player.progression.apply_death_penalty()
			check(player.progression.xp == 0 and player.stats.level == 3, "nunca baja de nivel")
			_main._revive_player()
			check(player.stats.is_alive(), "revivir")
			return _end()
	if _frames > 6000:
		check(false, "tiempo agotado en el paso %d" % _step)
		return _end()
	return false


func _check_progression(player: Player) -> void:
	var p := player.progression
	# Goblin nv1: 12 x 1,6^0 = 12. Bruto nv3: 70 x 1,6^2 = 179,2; x 75 % = 134. Total 146.
	check(player.stats.level == 3 and p.xp == 25, "146 XP: nivel 3 y sobran 25")
	var goblin4 := CharacterStats.new()  # caso reportado: goblin nv 4 (base 12) y jugador nv 7
	goblin4.own_xp = 12
	goblin4.level = 4
	check(XpRules.reward(7, goblin4) == 12, "goblin nv 4 vs jugador nv 7: 12 x 1,6^3 = 49, x 25 % = 12 XP")
	var lv5 := CharacterStats.new()
	lv5.own_xp = 12
	lv5.level = 5
	check(is_equal_approx(XpRules.monster_xp(lv5), 12.0 * pow(1.6, 4)), "XP del monstruo = base x 1,6^(nivel-1)")
	var curve := [1, 3, 5, 10, 15, 20].map(func(l): return XpRules.to_next(l))
	check(curve == [30, 174, 394, 1194, 2285, 3621], "curva de XP")
	var ahead := [1, 2, 3, 4, 5, 6, 7, 20].map(func(l): return XpRules.level_factor(l, 1))
	check(ahead == [1.0, 0.75, 0.5, 0.25, 0.15, 0.1, 0.0, 0.0], "reductor con jugador por delante")
	var behind := [2, 3, 4, 5, 6, 20].map(func(l): return XpRules.level_factor(1, l))
	check(behind == [0.9, 0.75, 0.5, 0.25, 0.25, 0.25], "reductor con monstruo por delante")
	var template: CharacterStats = _main.player_template
	check(player.stats.max_hp() == player.stats.base.base_hp + 10 and player.stats.max_mana() == template.base_mana + 6, "vida +5 y maná +3 por nivel")
	check(DamageCalculator.damage_range(player.stats) == Vector2(19, 23), "golpe +2 por nivel")
	check(template.base_hp == 130.0, "la plantilla no se modifica")


## IA hostil: aviso, búsqueda en la última posición, vuelta al origen y patrulla.
func _check_ai(player: Player, map: IsoMap) -> void:
	var first: Enemy = _main.enemies[0]
	var second: Enemy = _main.enemies[1]
	var spawn_position := player.position
	player.position = first.position + Vector3(-1.5, 0, 0)
	first._physics_process(0.016)
	check(first.state == &"chase" and second.state == &"chase", "al ver al jugador, avisa a los hostiles cercanos")
	player.position = spawn_position  # el jugador desaparece (zona segura)
	var seen := {}
	for i in 900:
		first._physics_process(0.1)
		seen[first.state] = true
		if first.state == &"idle":
			break
	check(seen.has(&"search") and seen.has(&"return") and first.state == &"idle", "pierde al jugador: busca, vuelve al origen y queda tranquilo")
	check(first.position.distance_to(first.home) < 0.3, "terminó en su origen")
	var patroller: Enemy = _main.enemies[2]
	patroller._patrol_wait = 0.0
	var moved := 0.0
	for i in 120:
		patroller._physics_process(0.1)
		moved = maxf(moved, patroller.position.distance_to(patroller.home))
	check(moved > 0.5 and moved <= patroller.patrol_radius + 1.5, "patrulla cerca de su origen")
	for enemy in [first, second, patroller]:
		enemy.position = enemy.home
		enemy.state = &"idle"
		enemy.stop()
		enemy._windup = 0.0


## v1.3: mapa oscuro y exploración.
func _check_exploration(player: Player, map: IsoMap) -> void:
	var ex: Exploration = _main.exploration
	check(_main.dark_map and _main.light_radius == 7.0, "mapa oscuro con radio de luz 7 (hoja Reglas)")
	check(ex.is_explored(map.world_to_cell(player.position)) and not ex.is_explored(Vector2i(70, 8)), "se descubre lo cercano y no lo lejano")
	var count := ex.explored_count()
	check(count > 100 and count < 250, "el radio de luz descubre unas 150 casillas (%d)" % count)
	var far: Enemy = _main.enemies[0]
	for enemy in _main.enemies:
		if enemy.position.distance_to(player.position) > far.position.distance_to(player.position):
			far = enemy
	check(not far.visible, "un hostil lejano, en la oscuridad, no se ve")
	var shown: Array = _main.enemies.filter(func(e): return e.position.distance_to(player.position) <= 6.0)
	check(shown.all(func(e): return e.visible), "los hostiles dentro de la luz se ven")
	var moved := ex.reveal(player.position + Vector3(10, 0, 0), 7.0)
	check(not moved.is_empty() and ex.dirty, "al moverse se descubren casillas nuevas")
	var copy_path := "user://prueba_exploracion.json"
	check(ex.save(copy_path), "guarda la exploración")
	var loaded := Exploration.new()
	loaded.setup(map.size)
	check(loaded.load_file(copy_path) and loaded.explored_count() == ex.explored_count(), "la exploración guardada se recupera igual")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(copy_path))
	var other := Exploration.new()
	other.setup(Vector2i(10, 10))
	check(not other.load_file("user://no_existe.json"), "sin archivo: todo sin explorar")
	var view: MapView = _main.hud._map_view
	var top := view.to_panel(Vector2(0, 0))
	var east := view.to_panel(Vector2(map.size.x, 0))
	var south := view.to_panel(Vector2(map.size))
	var west := view.to_panel(Vector2(0, map.size.y))
	check(top.y < east.y and top.y < west.y and south.y > east.y and south.y > west.y, "el mapa M es un rombo: (0,0) arriba y el sur abajo")
	check(east.x > top.x and west.x < top.x and is_equal_approx(top.x, south.x), "el este queda a la derecha y el oeste a la izquierda")
	check(is_equal_approx(east.y, west.y), "los lados del rombo son simétricos")
	var look := Main.damage_look(false, 12, false, false)
	check(look.text == "12" and look.color == Color.WHITE, "daño base al enemigo: blanco")
	look = Main.damage_look(false, 36, true, false)
	check(look.text == "36!" and look.color == Color("ffd23f"), "crítico al enemigo: amarillo con !")
	look = Main.damage_look(false, 38, false, true)
	check(look.text == "38!" and look.color == Color("ffd23f"), "con multiplicador (golpe poderoso): amarillo con !")
	look = Main.damage_look(true, 7, false, false)
	check(look.text == "7" and look.color == Color("ff6b5e"), "daño al jugador: rojo")
	look = Main.damage_look(true, 36, true, false)
	check(look.text == "36!!" and look.color == Color("ff6b5e"), "crítico al jugador: rojo con !!")
	_main.hud.toggle_map()
	check(_main.hud._map_view.visible, "la tecla M abre el mapa")
	_main.hud.toggle_map()
	check(not _main.hud._map_view.visible, "la tecla M cierra el mapa")


## v1.2.2: muchos hostiles juntos no se traban.
func _check_crowd(player: Player, map: IsoMap) -> void:
	var a: Enemy = _main.enemies[0]
	var b: Enemy = _main.enemies[1]
	var spawn := map.cell_to_world(Vector2i(6, 71))
	a.position = spawn
	b.position = spawn + Vector3(0.7, 0, 0)  # tapa el paso justo delante
	var goal := spawn + Vector3(4.0, 0, 0)
	a.path = PackedVector3Array([goal])
	var moved := false
	for i in 120:
		moved = a.follow_path(0.05) or moved
	check(moved and a.position.x > b.position.x + 0.4, "rodea a otro hostil que le tapa el paso")
	b.state = &"return"
	a.state = &"chase"
	a._give_up()
	check(a.state == &"return" and a._return_lock > 0.0, "al rendirse por la distancia, ignora un rato al jugador")
	a.hear_alert(player.position)
	check(a.state == &"return", "en pausa de retorno no vuelve a perseguir por un aviso")
	a.take_damage(1)
	check(a.state == &"chase" and a._return_lock == 0.0, "si lo golpean, vuelve a pelear")
	a.blocked_time = Enemy.STUCK_TIME
	a._physics_process(0.016)
	check(a.ghost > 0.0, "atascado: atraviesa a otros hostiles un instante")
	for enemy in [a, b]:
		enemy.position = enemy.home
		enemy.state = &"idle"
		enemy.ghost = 0.0
		enemy.blocked_time = 0.0
		enemy.stop()
		enemy._windup = 0.0
		enemy.stats.restore()


## v1.2: el crítico se aplica primero y después se resta la defensa; defensa inicial 0.
func _check_damage_rules(player: Player) -> void:
	check(player.stats.get_stat(&"armor") == 0.0, "el guerrero empieza con 0 de defensa")
	check(player.stats.crit_damage() == 50.0, "daño crítico del guerrero: +50 %")
	var attacker := StatsComponent.new()
	var defender := StatsComponent.new()
	var template := CharacterStats.new()
	template.damage_min = 20.0
	template.damage_max = 20.0
	template.crit_chance = 0.0
	template.crit_damage = 150.0
	template.armor = 5.0
	attacker.setup(template)
	defender.setup(template)
	check(DamageCalculator.roll(attacker, defender).amount == 15, "sin crítico: 20 de daño - 5 de defensa = 15")
	attacker.base.crit_chance = 1.0
	var hit := DamageCalculator.roll(attacker, defender)
	check(hit.crit and hit.amount == 45, "crítico +150 %: 20 x 2,5 = 50, después se resta la defensa = 45")
	template.damage_min = 10.0
	template.damage_max = 10.0
	attacker.setup(template)
	attacker.base.crit_chance = 1.0
	attacker.base.crit_damage = 50.0
	defender.base.armor = 1.0
	check(DamageCalculator.roll(attacker, defender).amount == 14, "daño 10, +50 %, defensa 1: 15 - 1 = 14")
	defender.base.armor = 40.0
	check(DamageCalculator.roll(attacker, defender).amount == 0, "defensa mayor que el daño: 0")
	attacker.free()
	defender.free()


func _check_spells(player: Player) -> void:
	var fireball: SpellAbility = player.skills[&"bola_de_fuego"]
	check(fireball != null and fireball.damage == 25.0 and fireball.effects.size() == 2, "la bola de fuego sale de su archivo, con 2 efectos")
	check(_main.ability_keys.has(KEY_2) and _main.ability_keys[KEY_2] == fireball, "tecla 2 = bola de fuego")
	var target: Enemy = _main.enemies[0]
	var neighbour: Enemy = _main.enemies[1]
	var armored: float = target.stats.get_stat(&"armor")
	check(armored > 0.0, "el objetivo tiene defensa")
	var saved := [fireball.crit_chance, fireball.effects]
	fireball.crit_chance = 0.0
	fireball.effects = []
	player.position = target.position + Vector3(-3.0, 0, 0)
	player.stats.restore()
	var hp := target.stats.hp
	check(fireball.execute(player, target), "la magia llega a 3 casillas")
	check(is_equal_approx(hp - target.stats.hp, 25.0), "daño fijo de 25 y la magia ignora la defensa")
	fireball.crit_chance = 1.0
	target.stats.restore()
	hp = target.stats.hp
	fireball.execute(player, target)
	check(is_equal_approx(hp - target.stats.hp, 50.0), "crítico de la magia: +100 % sobre 25 = 50")
	fireball.crit_chance = 0.0
	player.position = target.position + Vector3(-9.0, 0, 0)
	check(not fireball.execute(player, target), "fuera de alcance no se lanza")
	player.position = target.position + Vector3(-3.0, 0, 0)
	target.stats.restore()
	fireball.effects = [{"tipo": "area_dano", "probabilidad": 1.0, "valor": 40.0, "radio": 8.0, "duracion": 0.0}]
	var neighbour_hp := neighbour.stats.hp
	target.stats.hp = target.stats.max_hp()
	fireball.execute(player, target)
	check(neighbour.stats.hp < neighbour_hp and is_equal_approx(neighbour_hp - neighbour.stats.hp, 10.0), "efecto de área: 40 % de 25 = 10 a los cercanos")
	fireball.effects = [{"tipo": "area_dano", "probabilidad": 0.0, "valor": 50.0, "radio": 8.0, "duracion": 0.0}]
	neighbour_hp = neighbour.stats.hp
	fireball.execute(player, target)
	check(neighbour.stats.hp == neighbour_hp, "probabilidad 0: no hay efecto")
	fireball.crit_chance = saved[0]
	fireball.effects = saved[1]
	for enemy in [target, neighbour]:
		enemy.stats.restore()
	player.abilities._cooldowns.clear()
	check(player.stats.max_mana() >= fireball.mana_cost, "alcanza el maná para la magia")
	player.position = _main.map.cell_to_world(_main.map.player_spawn)


func _check_avoid(player: Player) -> void:
	var goblin: Enemy = _main.enemies[0]
	var s := player.stats.base
	s.evasion = 100.0
	check(DamageCalculator.roll(goblin.stats, player.stats).evaded, "evasión 100 %: el golpe no entra")
	s.evasion = 0.0
	s.block_chance = 100.0
	var full := DamageCalculator.roll(goblin.stats, player.stats)
	check(full.blocked and full.amount == 0, "bloqueo que quita el 100 %: sin daño")
	s.block_amount = 0.0
	check(DamageCalculator.roll(goblin.stats, player.stats).amount > 0, "bloqueo que quita 0 %: entra el daño")
	s.block_amount = 100.0
	s.block_chance = 0.0


func _check_rest(player: Player) -> void:
	check(player.toggle_rest() and player.hero.current() == &"sentarse", "P: se sienta a descansar")
	check(is_equal_approx(player.stats.regen_speed, player.rest_speed), "descansando regenera más rápido")
	player.hero.update(0.1, 0.0)
	check(player.hero.current() == &"sentarse", "sigue sentado si no se mueve")
	check(not player.toggle_rest() and is_equal_approx(player.stats.regen_speed, 1.0), "P otra vez: se levanta")
	check(player.hero.current() == &"levantarse", "al levantarse hace la animación de levantarse")
	player.toggle_rest()
	player.swing()
	check(not player.resting, "atacar lo levanta")
	player.hero.reset()


func _check_hero(player: Player) -> void:
	var hero := player.hero
	hero.reset()
	hero.update(0.1, 3.15)
	check(hero.current() == &"Caminar_sin_arma", "guerrero: camina al moverse")
	check(hero._anim.speed_scale > 2.0, "guerrero: al ir rápido acelera la caminata")
	hero.update(0.1, 0.0)
	check(hero.current() == &"Quieto", "guerrero: quieto sin moverse")
	player.swing()
	var first: StringName = hero.current()
	hero.update(0.1, 3.15)
	check(first in [&"Atacar", &"Ataque_comun"] and hero.current() == first, "guerrero: animación de ataque (no se corta al moverse)")
	player.swing()
	check(hero.current() != first and hero.current() in [&"Atacar", &"Ataque_comun"], "guerrero: el ataque alterna las dos variantes")
	player.swing(true)
	check(hero.current() == &"Ataque_comun", "guerrero: animación de magia")
	hero.reset()
	hero.defend(&"Defender")
	check(hero.current() == &"Bloqueo_escudo_impacto", "guerrero: animación de bloqueo")
	hero.reset()
	hero.defend(&"Esquivar")
	check(hero._dodge_tween != null and hero._dodge_tween.is_valid(), "guerrero: la esquiva da un paso al costado")
	hero.reset()
	hero.act(&"Rezar")
	check(hero.current() == &"Rezar", "guerrero: el rezo empieza agachándose")
	hero._anim.seek(3.5, true)
	hero._process(0.0)
	check(hero.current() == &"Rezar_2", "guerrero: el rezo sigue con Rezar_2 (se concatenan)")
	hero.update(0.1, 3.15)
	check(hero.current() == &"Caminar_sin_arma", "guerrero: moverse corta el rezo")
	hero.act(&"Recoger")
	check(hero.current() == &"Recoger", "guerrero: agarra algo del piso")
	hero.reset()
	for animation: StringName in [&"Golpeado", &"Golpe_frente", &"Golpe_atras", &"Golpe_fuerte_derecha", &"Golpe_fuerte_izquierda"]:
		hero.hurt(animation, true)
		check(hero.current() == animation, "guerrero: reacción " + String(animation))
	hero.reset()
	hero.update(0.1, 3.15)
	hero.hurt(&"Golpeado", false)
	check(hero.current() == &"Caminar_sin_arma", "un golpe leve no frena al que camina")
	hero.hurt(&"Golpeado", true)
	check(hero.current() == &"Golpeado", "un golpe fuerte sí")
	hero.reset()
	hero.act(&"Atacar")
	hero.hurt(&"Golpeado", true)
	check(hero.current() in [&"Atacar", &"Ataque_comun"], "un golpe no corta el ataque en curso")
	hero.die()
	hero.update(0.1, 0.0)
	check(hero.current() == &"Muerte_caida1", "guerrero: animación de muerte")
	hero.reset()
	check(HeroModel.VARIANTS.size() >= 10, "variantes de espera de pie")
	for animation: StringName in HeroModel.VARIANTS:
		check(hero._anim.has_animation(animation), "existe la variante " + String(animation))
	hero.play_variant()
	check(hero.current() in HeroModel.VARIANTS, "variante parado")
	hero.update(0.1, 3.15)
	check(hero.current() == &"Caminar_sin_arma", "moverse corta la variante")
	hero.sit()
	check(hero.current() == &"sentarse", "se sienta")
	hero._anim.seek(3.4, true)
	hero._process(0.0)
	check(hero.current() == &"Sentado_quieto", "sentarse sigue con Sentado_quieto (se concatenan)")
	hero.stand()
	check(hero.current() == &"levantarse", "al levantarse hace la animación de levantarse")
	hero.update(0.1, 0.0)
	check(hero.current() == &"levantarse", "no se corta si sigue quieto")
	hero.update(0.1, 3.15)
	check(hero.current() == &"Caminar_sin_arma", "caminar corta el levantarse")
	hero.reset()
	hero.sit()
	hero.stand(true)
	check(hero.current() == &"levantarse" and hero._anim.current_animation_position >= 2.3, "levantarse rápido si ya se mueve")


func _check_hits(player: Player) -> void:
	var hero := player.hero
	var goblin := Actor.new()
	goblin.position = player.position + Vector3(0, 0, 1)
	player.model.rotation.y = 0.0  # mira hacia +Z: el goblin está de frente
	hero.reset()
	player._on_hit(goblin, false)
	check(hero.current() in [&"Golpe_frente", &"Golpeado"], "golpe leve de frente")
	hero.reset()
	goblin.position = player.position + Vector3(0, 0, -1)
	player._on_hit(goblin, false)
	check(hero.current() == &"Golpe_atras", "golpe leve por la espalda")
	hero.reset()
	goblin.position = player.position + Vector3(1, 0, 0)
	player._on_hit(goblin, true)
	check(hero.current() == &"Golpe_fuerte_izquierda", "golpe fuerte desde su izquierda (+X)")
	hero.reset()
	goblin.position = player.position + Vector3(-1, 0, 0)
	player._on_hit(goblin, true)
	check(hero.current() == &"Golpe_fuerte_derecha", "golpe fuerte desde su derecha (-X)")
	hero.reset()
	goblin.free()


func _check_save_points(player: Player, map: IsoMap) -> void:
	check(_main.save_points.size() == 3 and not map.is_walkable(_main.save_points[0].cell), "3 santuarios que bloquean el paso")
	var point: SavePoint = _main.save_points[1]
	check(_main.active_point == null and _main._revive_position() == map.cell_to_world(map.player_spawn), "sin santuario activo: revive en el inicio")
	check(not _main.interact_save_point(point) and not point.active, "santuario lejos: no se activa")
	player.position = point.position + Vector3(-1.0, 0, 0)
	check(_main.interact_save_point(point) and point.active and _main.active_point == point, "santuario cerca: se activa")
	check(point.activation_message() == "Has rezado en el santuario", "mensaje del santuario")
	var other: SavePoint = _main.save_points[2]
	player.position = other.position + Vector3(-1.0, 0, 0)
	_main.interact_save_point(other)
	check(other.active and not point.active, "solo uno activo a la vez")
	var revive_at: Vector3 = _main._revive_position()
	check(revive_at.distance_to(other.position) < 2.0 and map.is_walkable(map.world_to_cell(revive_at)), "revive junto al último santuario activado")
	player.stats.damage(1.0e9)
	_main._revive_player()
	check(player.stats.is_alive() and player.position.distance_to(other.position) < 2.0, "tras morir aparece en el santuario")
	_main.active_point.set_active(false)
	_main.active_point = null
	player.position = map.cell_to_world(map.player_spawn)
	player.stats.base.base_hp = 5000.0
	player.stats.restore()


func _stand_next_to(player: Player, index: int) -> void:
	player.position = _main.enemies[index].position + Vector3(-0.9, 0, 0)


func _check_controls(player: Player, map: IsoMap) -> void:
	var start := player.position
	var enemy: Enemy = _main.enemies[0]
	var hp := enemy.stats.hp
	player.order_attack(enemy)
	check(player.position == start and enemy.stats.hp == hp, "clic fuera de rango no mueve ni pega")
	player.order_free_attack()
	check(player.abilities.remaining(player.basic_attack) > 0.0, "ataque libre sin objetivo")
	check(not player.skills.has(&"ataque_basico") and is_equal_approx(player.basic_attack.cooldown, 0.8), "el ataque básico sale de Personajes (cooldown 0,8), no de Habilidades")
	var pos := map.cell_to_world(Vector2i(1, 5))
	for i in 120:
		pos = map.slide(pos, Vector3(-0.05, 0, 0), Actor.BODY_RADIUS)
	check(map.fits(pos, Actor.BODY_RADIUS) and pos.x < 1.4, "WASD frena en el muro")
	check(player.can_step(player.position) and not player.can_step(enemy.position), "no se atraviesa al enemigo")
	player.aim_toward(player.position + Vector3(1, 0, 0))
	check(is_equal_approx(player.model.rotation.y, PI / 2.0), "apunta hacia el mouse")
	var kinds := {}
	for e in _main.enemies:
		kinds[e.stats.base.display_name] = true
	check(kinds.has("Jefe") and kinds.has("Goblin") and kinds.has("Bruto"), "hay goblins, brutos y jefes")
	check(_main.chests.size() == 3 and not map.is_walkable(_main.chests[0].cell), "3 cofres que bloquean el paso")
	var chest: Chest = _main.chests[0]
	check(not _main.interact(chest) and not chest.opened, "cofre lejos: no se abre")
	player.position = chest.position + Vector3(-1.0, 0, 0)
	var potions_before: int = player.potions["pocion_vida"]
	check(_main.interact(chest) and chest.opened and not _main.interact(chest), "cofre cerca: se abre una sola vez")
	check(chest._anim != null and chest._anim.is_playing(), "el cofre reproduce su animación")
	check(player.potions["pocion_vida"] == potions_before + 2, "el cofre da 2 pociones de vida")
	check(absf(chest.lowest_point() - Chest.LIFT) < 0.01, "el cofre apoya sobre el terreno, sin pegar el piso al suelo")
	player.stats.hp = 10.0
	var low := player.stats.hp
	check(player.use_potion("pocion_vida") == "" and player.stats.hp > low, "poción de vida cura")
	check(player.use_potion("pocion_vida") != "", "poción en espera")
	player.stats.hp = 10.0
	player.stats._physics_process(19.0)
	check(player.stats.hp == 10.0, "la vida no se regenera antes de 20 s")
	player.stats._physics_process(1.0)
	check(is_equal_approx(player.stats.hp, 10.0 + player.stats.max_hp() * 0.08), "regeneración: 8 % de la vida cada 20 s")
	player.stats.mana = 0.0
	check(player.use_potion("pocion_mana") == "" and player.stats.mana > 0.0, "poción de maná")
	player.stats.restore()
	check(player.use_potion("pocion_mana") != "", "no se bebe con el maná lleno")


func check_row(map: IsoMap, y: int) -> void:
	if map._rows[y].length() != map.size.x:
		check(false, "fila %d con largo distinto" % y)


func _end() -> bool:
	quit(1 if _failed else 0)
	return true
