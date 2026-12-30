class_name Main
extends Node3D
## Arma la escena, traduce el input en órdenes y mueve la cámara.

const MAP_PATH := "res://data/maps/map_01.json"
const PICK_RADIUS := 0.6  # en unidades del mundo
const INTERACT_RANGE := 2.2
## Luz y ambiente: todos los valores juntos para equilibrar suelo, pasto y árboles.
const SUN_ANGLE := Vector2(-38, 35)
const SUN_COLOR := Color("ffe4be")
const SUN_ENERGY := 1.4
const AMBIENT_COLOR := Color("8da3c8")
const AMBIENT_ENERGY := 0.9
const EXPOSURE := 1.1
const CHEST_RADIUS := 0.45  ## círculo de colisión de un cofre
const CABIN_DOOR_RANGE := 3.0  ## distancia desde la que se abre o cierra la puerta de la casa
const CABIN_DOOR_CLEARANCE := 0.9  ## con alguien más cerca de la casilla de la puerta, no se cierra
const SAVE_PATH := "user://progreso_guerrero.json"  # hasta que exista el servidor
const EXPLORATION_PATH := "user://exploracion_guerrero.json"
const CAMP_SPOTS: Array[Vector2i] = [Vector2i(-2, 0), Vector2i(2, 0), Vector2i(0, -2), Vector2i(0, 2),
	Vector2i(-2, 2), Vector2i(2, -2), Vector2i(-2, -2), Vector2i(2, 2), Vector2i(-1, 3), Vector2i(1, -3)]

var map := IsoMap.new()
var _collision_view: MeshInstance3D  ## F3: casillas que bloquean el paso, dibujadas encima del mapa
var _collision_timer := 0.0
var player := Player.new()
var enemies: Array[Enemy] = []
var chests: Array[Chest] = []
var save_points: Array[SavePoint] = []
var active_point: SavePoint
var ability_keys := {}  # tecla -> Ability
var exploration := Exploration.new()
var fog := FogOfWar.new()
var dark_map := true
var light_radius := 7.0
var _exploration_timer := 0.0
var player_template: CharacterStats
var rules := {}
var potion_keys := {}  # tecla -> id de poción
var camera := Camera3D.new()
var hud := Hud.new()
var _enemy_labels: Dictionary = {}
var _click_held := false
var map_seed := 0  ## 0 = mapa fijo de la hoja Campamentos (solo pruebas); si no, semilla del mapa procedural
var _extra_camps: Array = []
var _extra_cells := {}
var door: LogDoor
var cabin: Cabin
var _cabin_problem := ""  ## por qué no hay casa (se muestra en pantalla al empezar)
var bosses_killed := {}  ## id de jefe → true. Se guarda con la semilla; una muerte alcanza aunque el jefe reaparezca
var _door_near := false
const DOOR_OPEN_RADIUS := 5.0  ## casillas desde el centro de la puerta
var map_data := {}  ## lo que devolvió MapGenerator (campamentos con profundidad, etc.)


func _ready() -> void:
	var data := GameData.new()
	if not data.load_all():
		return
	XpRules.configure(data.rules)
	rules = data.rules
	add_child(map)
	if get_tree().root.has_meta(&"mapa_fijo"):
		if not map.load_map(MAP_PATH):
			return
		map.safe_zones = data.zones
		map.player_spawn = data.spawn_cell
	elif not _build_procedural_map():
		return
	_build_environment(data.visual)
	Actor.player_brightness = float(data.visual.get("brillo_personajes", 1.0))
	Actor.enemy_brightness = float(data.visual.get("brillo_enemigos", 1.0))
	add_child(player)
	player_template = data.characters["guerrero"]
	player.setup(map, player_template, Color("2f6fd6"), 1.0)
	player.setup_abilities(data.abilities)
	for ability: Ability in data.abilities.values():
		if ability.key != "":
			ability_keys[OS.find_keycode_from_string(ability.key)] = ability
	player.setup_potions(data.potions)
	player.stats.regen_interval = float(data.rules.get("regen_vida_intervalo", 0))
	player.stats.regen_percent = float(data.rules.get("regen_vida_porcentaje", 0))
	player.rest_speed = float(data.rules.get("descanso_multiplicador", 2))
	player.potion_used.connect(_on_potion_used)
	for potion: Dictionary in data.potions:
		potion_keys[OS.find_keycode_from_string(String(potion.tecla))] = potion.id
	_spawn_cabin(data)  # antes que lo demás: bloquea sus casillas
	_spawn_grass()
	_spawn_save_points(data)
	player.position = _revive_position()
	player.damaged.connect(_on_damaged)
	player.avoided.connect(_on_avoided)
	player.stats.died.connect(_on_player_died)
	player.progression.leveled_up.connect(_on_level_up)
	_spawn_chests(data)
	_spawn_door()
	if map_seed == 0:
		_spawn_all(data)
	else:
		_spawn_procedural(data)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 11.0
	camera.rotation_degrees = Vector3(-35.264, 45.0, 0.0)  # isométrico real
	add_child(camera)
	light_radius = float(data.rules.get("radio_luz", 7))
	dark_map = str(data.rules.get("mapa_oscuro", "si")) == "si"
	exploration.setup(map.size, map_seed)
	if not get_tree().root.has_meta(&"sin_guardado"):
		exploration.load_file(EXPLORATION_PATH)
	if dark_map:
		add_child(fog)
		fog.soft_edge = float(data.visual.get("niebla_borde", 4.5))
		fog.setup(camera, exploration, light_radius)
	player.enemies = enemies
	_follow_camera()
	add_child(hud)
	hud.setup(player, map.map_name, ability_keys.values())
	hud.setup_map(map, exploration, chests, save_points)
	if _cabin_problem != "":
		hud.flash_message(_cabin_problem, 8.0)
	_explore()


func _spawn_save_points(data: GameData) -> void:
	var saved := _load_saved_point()
	for row: Dictionary in _extra_rows(data.save_points, data):
		var point := SavePoint.new()
		point.id = row.id
		point.display_name = row.nombre
		point.theme = row.tema
		point.message = String(row.get("mensaje", "") if row.get("mensaje") != null else "")
		point.cell = Vector2i(int(row.x), int(row.z))
		point.active = saved == point.id
		add_child(point)
		point.position = map.cell_to_world(point.cell)
		map.block_cell(point.cell)
		save_points.append(point)
		if point.active:
			active_point = point


## Casa abandonada del mapa procedural: bloquea sus paredes, la mesa y el hogar; la rampa, la puerta y el
## piso interior se caminan (la puerta cerrada bloquea su casilla). Adentro siempre hay un cofre.
func _spawn_cabin(data: GameData) -> void:
	if map_seed == 0 or map_data.get("cabin", {}).is_empty():
		return
	if Cabin.model_path() == "":
		var reason := "no está en assets/models" if Cabin.problems.is_empty() else ", ".join(Cabin.problems)
		_cabin_problem = "Sin casa: " + reason
		push_warning(_cabin_problem)
		return
	var info: Dictionary = map_data.cabin
	cabin = Cabin.new()
	cabin.rot = int(info.rot)
	cabin.anchor = Vector2i(int(info.x), int(info.y))
	add_child(cabin)
	if not Cabin.problems.is_empty():
		_cabin_problem = "Casa: " + ", ".join(Cabin.problems)
		push_warning(_cabin_problem)
	for cell in cabin.blocked_cells():
		map.block_path_cell(cell)
	map.block_path_cell(cabin.door_cell())  # empieza cerrada
	cabin.register_collisions(map)
	map.ground_height_source = cabin.ground_height
	cabin.door_changed.connect(_on_cabin_door_changed)
	var chest := Chest.new()
	chest.cell = cabin.chest_cell()
	chest.loot = Cabin.CHEST_LOOT.duplicate()
	add_child(chest)
	chest.position = cabin.chest_position()
	chest.rotation_degrees.y = cabin.chest_degrees()
	chests.append(chest)
	map.add_circle(chest.position.x, chest.position.z, CHEST_RADIUS)
	print("Casa en la casilla (%d, %d), con la puerta hacia %s" % [cabin.anchor.x, cabin.anchor.y, "+Z (diagonal abajo izquierda)" if cabin.rot == 0 else "+X (diagonal abajo derecha)"])


## La puerta de la casa se abrió o se cerró: su casilla deja de bloquear o vuelve a bloquear.
func _on_cabin_door_changed(open: bool) -> void:
	map.enable_box("casa_puerta", not open)
	if open:
		map.unblock_path_cell(cabin.door_cell())
	else:
		map.block_path_cell(cabin.door_cell())


## Clic sobre la puerta de la casa: abre o cierra, si estás cerca. No se cierra con alguien parado en la puerta.
func interact_cabin_door() -> void:
	var door := cabin.door_position()
	if Vector2(player.position.x, player.position.z).distance_to(Vector2(door.x, door.z)) > CABIN_DOOR_RANGE:
		hud.flash_message("Acercate a la puerta")
		return
	if cabin.is_open:
		var cell_center := map.cell_to_world(cabin.door_cell())
		for node in get_tree().get_nodes_in_group(&"actors"):
			var actor := node as Actor
			if actor.stats.is_alive() and Vector2(actor.position.x, actor.position.z).distance_to(Vector2(cell_center.x, cell_center.z)) < CABIN_DOOR_CLEARANCE:
				hud.flash_message("Hay alguien en la puerta")
				return
		cabin.close_door()
		hud.flash_message("Cerrás la puerta", 1.0)
	else:
		cabin.open_door()
		hud.flash_message("Abrís la puerta", 1.0)


## ¿El mouse apunta a la puerta de la casa?
func _door_under_mouse() -> bool:
	if cabin == null or Cabin.model_path() == "":
		return false
	var mouse := get_viewport().get_mouse_position()
	var origin := camera.project_ray_origin(mouse)
	var normal := camera.project_ray_normal(mouse)
	var center := cabin.door_position()
	var closest := origin + normal * (center - origin).dot(normal)
	return closest.distance_to(center) < 0.8


## Puerta de troncos del mapa procedural: cierra el único paso al jefe final.
func _spawn_door() -> void:
	if map_seed == 0 or not map_data.has("door"):
		return
	var info: Dictionary = map_data.door
	door = LogDoor.new()
	door.cell = Vector2i(int(info.x), int(info.y))
	door.axis = str(info.axis)
	add_child(door)
	door.position = map.cell_to_world(door.cell)
	for door_cell in door.cells():
		map.block_cell(door_cell)
	door.opened.connect(_on_door_opened)
	var progress := _read_progress()
	for id in progress.get("jefes_muertos", []):
		bosses_killed[str(id)] = true
	if progress.get("puerta_abierta", false):
		door.open(false)  # partida cargada con la puerta abierta: ya abierta, sin animación


func _on_door_opened() -> void:
	for door_cell in door.cells():
		map.unblock_cell(door_cell)
	_save_progress()


## La puerta se desbloquea cuando murieron, al menos una vez, los jefes intermedios de esta semilla.
func door_unlocked() -> bool:
	var ids: Array = map_data.get("intermediate_bosses", [])
	return not ids.is_empty() and ids.all(func(id): return bosses_killed.has(id))


func _killed_intermediates() -> int:
	var count := 0
	for id in map_data.get("intermediate_bosses", []):
		if bosses_killed.has(id):
			count += 1
	return count


## Se abre cuando el jugador está cerca y la puerta está desbloqueada; si no, avisa "Sellada (n/2)".
## Con el héroe bajo el techo de la casa (piso, puerta o porche), techo, paredes y puerta se ven transparentes.
func _update_cabin() -> void:
	if cabin != null:
		cabin.set_inside(cabin.is_roofed(player.position))


func _update_door() -> void:
	if door == null or door.is_open or door.is_opening:
		return
	var offset := player.position - door.position
	var near := Vector2(offset.x, offset.z).length() <= DOOR_OPEN_RADIUS
	if near:
		if door_unlocked():
			door.open()
		elif not _door_near:
			hud.flash_message("Sellada (%d/%d)" % [_killed_intermediates(), map_data.intermediate_bosses.size()])
	_door_near = near


func _spawn_chests(data: GameData) -> void:
	for row: Dictionary in _extra_rows(data.chests, data):
		var chest := Chest.new()
		chest.cell = Vector2i(int(row.x), int(row.z))
		for part in String(row.get("contenido", "") if row.get("contenido") != null else "").split(";", false):
			var pair := part.split(":")
			chest.loot[pair[0]] = int(pair[1])
		add_child(chest)
		chest.position = map.cell_to_world(chest.cell)
		chest.rotation_degrees.y = float(row.get("rotacion", 0))
		map.block_path_cell(chest.cell)
		map.add_circle(chest.position.x, chest.position.z, CHEST_RADIUS)
		chests.append(chest)


## Crea los monstruos de la hoja Campamentos. El nivel es al azar entre nivel_min y nivel_max,
## pero siempre el mismo (semilla fija).
func _spawn_all(data: GameData) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var taken := {}
	var per_camp := {}
	for row: Dictionary in data.camps:
		var center := Vector2i(int(row.x), int(row.z))
		var respawn: float = float(row.respawn) if row.get("respawn") != null else float(data.rules.get("respawn_segundos", 15))
		for i in int(row.cantidad):
			var index: int = per_camp.get(center, 0)
			per_camp[center] = index + 1
			var wanted := center if row.tipo == "jefe" else center + CAMP_SPOTS[index % CAMP_SPOTS.size()]
			var cell := map.nearest_free(wanted, taken)
			taken[cell] = true
			_spawn_enemy(data.monsters[row.monstruo], cell, rng.randi_range(int(row.nivel_min), int(row.nivel_max)), respawn)


## Monstruos del mapa procedural. Posiciones y tipos salen de la semilla; los datos de cada monstruo,
## de la hoja Monstruos. Cuanto más profundo el campamento, más fuerte el tipo y más alto el nivel.
func _spawn_procedural(data: GameData) -> void:
	var common := {}  # los monstruos que la hoja usa en campamentos; los de jefe quedan para los jefes
	for row: Dictionary in data.camps:
		if row.tipo != "jefe":
			common[row.monstruo] = true
	var pool: Array = []
	for id: String in common:
		pool.append(id)
	pool.sort_custom(func(a, b): return data.monsters[a].stats.base_hp < data.monsters[b].stats.base_hp)  # del más débil al más fuerte
	var rng := RandomNumberGenerator.new()
	rng.seed = map_seed + 7919  # corriente propia: agregar sistemas no cambia las partidas guardadas
	var respawn := float(data.rules.get("respawn_segundos", 15))
	var boss_respawn := respawn  # los jefes toman el respawn de sus filas de la hoja Campamentos
	var boss_type := ""
	for row: Dictionary in data.camps:
		if row.tipo == "jefe":
			boss_type = str(row.monstruo)
			if row.get("respawn") != null:
				boss_respawn = float(row.respawn)
	var taken := {}
	for cell in _extra_cells:
		taken[cell] = true
	if cabin != null:
		for cell in CabinLayout.footprint(cabin.anchor, cabin.rot):  # ningún monstruo nace dentro de la casa
			taken[cell] = true
	for camp: Dictionary in map_data.camps:
		var depth: float = camp.depth
		var base := MapGenerator.level_for_camp(depth, int(camp.steps), float(map_data.door.depth))
		var pick := clampf(depth + rng.randf_range(-0.3, 0.3), 0.0, 0.999)
		var index := int(pick * pool.size())
		var count := rng.randi_range(maxi(1, 4 - index - 1), maxi(1, 4 - index))
		var center := Vector2i(int(camp.x), int(camp.y))
		for i in count:
			var cell := map.nearest_free(center + CAMP_SPOTS[i % CAMP_SPOTS.size()], taken)
			taken[cell] = true
			var level := clampi(roundi(base) + rng.randi_range(-1, 1), 1, 10)
			_spawn_enemy(data.monsters[pool[index]], cell, level, respawn)
		if camp.has("boss_id") and boss_type != "":
			var boss_cell := map.nearest_free(center, taken)
			taken[boss_cell] = true
			var boss := _spawn_enemy(data.monsters[boss_type], boss_cell, clampi(roundi(base) + rng.randi_range(1, 2), 1, 10), boss_respawn)
			boss.boss_id = str(camp.boss_id)
	if boss_type != "":
		var final_cell := map.nearest_free(Vector2i(int(map_data.final_boss[0]), int(map_data.final_boss[1])), taken)
		var final_boss := _spawn_enemy(data.monsters[boss_type], final_cell, 10, boss_respawn)
		final_boss.boss_id = "jefe_final_%d" % map_seed
		final_boss.is_final_boss = true


func _spawn_enemy(type: Dictionary, cell: Vector2i, level: int, respawn: float) -> Enemy:
	var enemy := Enemy.new()
	add_child(enemy)
	enemy.setup(map, type["stats"], type["color"], type["scale"])
	enemy.stats.base.level = level
	enemy.stats.level = level
	enemy.stats.restore()
	enemy.position = map.cell_to_world(cell)
	enemy.home = enemy.position
	enemy.player = player
	enemy.respawn_seconds = respawn
	enemy.patrol_radius = type["patrol"]
	enemy.alert_radius = float(rules.get("aviso_radio", 8))
	enemy.search_time = float(rules.get("busqueda_segundos", 4))
	enemy.damaged.connect(_on_damaged)
	enemy.stats.died.connect(_on_enemy_died.bind(enemy))
	enemies.append(enemy)
	var label := _make_label(40)
	label.position = Vector3(0, 1.4 * type["scale"] + 0.25, 0)
	enemy.add_child(label)
	_enemy_labels[enemy] = label
	return enemy


func _process(delta: float) -> void:
	if not camera.is_inside_tree():
		return
	_follow_camera()
	_update_door()
	_update_cabin()
	_update_collision_view(delta)
	_explore()
	_exploration_timer += delta
	if _exploration_timer >= 3.0:
		_exploration_timer = 0.0
		_save_exploration()
	for enemy in enemies:
		# En la oscuridad no se ve a los hostiles: solo los que están dentro de la luz.
		enemy.visible = not dark_map or enemy.position.distance_to(player.position) <= light_radius - 0.75
		var label: Label3D = _enemy_labels[enemy]
		label.visible = enemy.stats.is_alive()
		label.text = "%s nv %d  %d/%d" % [enemy.stats.base.display_name, enemy.stats.level,
			ceili(enemy.stats.hp), enemy.stats.max_hp()]


## Descubre lo que ilumina el personaje y actualiza la capa oscura.
func _explore() -> void:
	var fresh := exploration.reveal(player.position, light_radius + 0.7)
	fog.mark(fresh)
	if dark_map:
		fog.follow(player.position)


func _save_exploration() -> void:
	if exploration.dirty and not get_tree().root.has_meta(&"sin_guardado"):
		exploration.save(EXPLORATION_PATH)


func _exit_tree() -> void:
	_save_exploration()


## Órdenes de teclado y mouse mantenidos.
func _physics_process(_delta: float) -> void:
	if not camera.is_inside_tree():
		return
	player.move_direction = _wasd_direction()
	if _click_held and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		var enemy := _enemy_under_mouse()
		if enemy:
			player.order_attack(enemy)
	if Input.is_physical_key_pressed(KEY_SPACE):
		player.aim_toward(_mouse_ground())
		player.order_free_attack()


## W/A/S/D son arriba/izquierda/abajo/derecha en la pantalla.
func _wasd_direction() -> Vector3:
	var x := float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
	var y := float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S))
	var right := camera.global_basis.x
	var up := Vector3(-camera.global_basis.z.x, 0.0, -camera.global_basis.z.z).normalized()
	return right * x + up * y


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_click_held = event.pressed
			if event.pressed:
				var enemy := _enemy_under_mouse()
				if enemy:
					player.order_attack(enemy)
				else:
					var chest := _pick(chests, 0.3) as Chest
					if chest:
						interact(chest)
					elif _door_under_mouse():
						interact_cabin_door()
					else:
						var point := _pick(save_points, 0.8) as SavePoint
						if point:
							interact_save_point(point)
		elif event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			player.aim_toward(_mouse_ground())
			player.order_power_strike(_enemy_under_mouse())
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			camera.size = maxf(camera.size - 1.0, 7.0)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			camera.size = minf(camera.size + 1.0, 18.0)
	elif event is InputEventKey and event.pressed and not event.echo:
		if potion_keys.has(event.physical_keycode):
			var reason := player.use_potion(potion_keys[event.physical_keycode])
			if reason != "":
				hud.flash_message(reason, 1.0)
			return
		if ability_keys.has(event.physical_keycode):
			var ability: Ability = ability_keys[event.physical_keycode]
			if player.stats.mana < ability.mana_cost and player.abilities.remaining(ability) <= 0.0:
				hud.flash_message("Sin maná", 1.0)
				return
			player.aim_toward(_mouse_ground())
			player.order_ability(ability, _enemy_under_mouse())
			return
		match event.physical_keycode:
			KEY_P:
				_toggle_rest()
			KEY_C:
				hud.toggle_stats()
			KEY_F3:
				_toggle_collision_view()
			KEY_M:
				hud.toggle_map()
			KEY_R:
				_revive_player()


## Pasto decorativo, salvo en la casa y a 2 casillas a su alrededor.
func _spawn_grass() -> void:
	var excluded := {}
	if cabin != null:
		for cell in CabinLayout.footprint(cabin.anchor, cabin.rot, 2):
			excluded[cell] = true
	map.build_grass(excluded)


func _toggle_collision_view() -> void:
	if _collision_view != null:
		_collision_view.queue_free()
		_collision_view = null
		hud.flash_message("Colisiones ocultas", 1.0)
		return
	_collision_view = MeshInstance3D.new()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.no_depth_test = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_collision_view.material_override = material
	add_child(_collision_view)
	_collision_timer = 0.0
	hud.flash_message("Colisiones visibles (naranja: árboles, rocas y cofres; rojo: casa; violeta: muros). F3 para ocultar", 2.5)


func _update_collision_view(delta: float) -> void:
	if _collision_view == null:
		return
	_collision_timer -= delta
	if _collision_timer <= 0.0:
		_collision_timer = 0.25
		_collision_view.mesh = map.build_collision_mesh(player.position, 24)


func _toggle_rest() -> void:
	var was := player.resting
	if player.toggle_rest():
		hud.flash_message("Descansando", 1.0)
	elif was:
		hud.flash_message("Te levantás", 1.0)


## Clic sobre un cofre: se abre si estás cerca.
func interact(chest: Chest) -> bool:
	if chest.opened:
		return false
	if player.position.distance_to(chest.position) > INTERACT_RANGE:
		hud.flash_message("Acercate al cofre")
		return false
	chest.open()
	player.pickup(chest.position)
	var lines: Array[String] = []
	for id: String in chest.loot:
		player.potions[id] = int(player.potions.get(id, 0)) + int(chest.loot[id])
		lines.append("+%d %s" % [chest.loot[id], player.potion_defs[id].nombre])
	if lines.is_empty():
		lines.append("El cofre está vacío")
	for line in lines:
		hud.log_loot(line)
	return true


## Clic sobre un punto de guardado: se activa si estás cerca.
func interact_save_point(point: SavePoint) -> bool:
	if player.position.distance_to(point.position) > INTERACT_RANGE:
		hud.flash_message("Acercate: " + point.display_name)
		return false
	if active_point != null:
		active_point.set_active(false)
	active_point = point
	point.set_active(true)
	player.pray(point.position)
	hud.flash_message(point.activation_message())
	_save_progress()
	return true


## Casilla donde aparece el jugador: el último punto activado o, si no hay, el inicio.
func _revive_position() -> Vector3:
	if active_point != null:
		return map.cell_to_world(map.nearest_free(active_point.cell, {}))
	return map.cell_to_world(map.player_spawn)


func _load_saved_point() -> String:
	return str(_read_progress().get("punto_guardado", ""))


func _read_progress() -> Dictionary:
	if get_tree().root.has_meta(&"sin_guardado") or not FileAccess.file_exists(SAVE_PATH):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	return parsed if parsed is Dictionary else {}


func _save_progress() -> void:
	if get_tree().root.has_meta(&"sin_guardado"):
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify({"semilla": map_seed, "punto_guardado": active_point.id if active_point else "",
				"jefes_muertos": bosses_killed.keys(), "puerta_abierta": door != null and door.is_open}))


## Mapa procedural. La semilla sale (en orden) de la prueba, del guardado o es nueva; una partida
## nueva (sin guardado, o guardado sin semilla) usa una semilla nueva y la guarda enseguida.
func _build_procedural_map() -> bool:
	var forced: Variant = get_tree().root.get_meta(&"semilla_prueba", 0)
	map_seed = int(forced)
	if map_seed <= 0:
		map_seed = int(_read_progress().get("semilla", 0))
	if map_seed <= 0:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		map_seed = rng.randi_range(1, 2000000000)
		_save_progress()
	map_data = MapGenerator.new().generate(map_seed)
	if not map.load_data(map_data):
		return false
	var zone: Array = map_data.safe_zone
	var safe: Array[Rect2i] = [Rect2i(int(zone[0]), int(zone[1]), int(zone[2]), int(zone[3]))]
	map.safe_zones = safe
	map.player_spawn = Vector2i(int(map_data.player_spawn[0]), int(map_data.player_spawn[1]))
	return true


## Santuarios y cofres de la hoja. En el mapa fijo van donde dice la hoja. En el procedural, los
## que están en la zona de inicio van junto al inicio nuevo (misma posición relativa) y los demás
## junto a un campamento de profundidad parecida. Provisorio hasta que haya pueblo y santuarios por semilla.
func _extra_rows(rows: Array, data: GameData) -> Array:
	if map_seed == 0:
		return rows
	var start_zone: Rect2i
	for zone: Rect2i in data.zones:
		if zone.has_point(data.spawn_cell):
			start_zone = zone
	var origin := start_zone.position + start_zone.size / 2
	var farthest := 1.0
	for row: Dictionary in data.save_points + data.chests:
		farthest = maxf(farthest, Vector2(int(row.x), int(row.z)).distance_to(Vector2(origin)))
	var camps: Array = map_data.camps.filter(func(c): return not c.behind)  # nada detrás de la puerta cerrada
	var out := []
	for row: Dictionary in rows:
		var moved: Dictionary = row.duplicate()
		var cell := Vector2i(int(row.x), int(row.z))
		var wanted: Vector2i
		if start_zone.has_point(cell):
			wanted = map.player_spawn + (cell - origin)
		else:
			var depth := Vector2(cell).distance_to(Vector2(origin)) / farthest
			var best: Dictionary = camps[0]
			for camp: Dictionary in camps:
				if absf(camp.depth - depth) < absf(best.depth - depth) and not _extra_camps.has(camp):
					best = camp
			_extra_camps.append(best)
			wanted = Vector2i(int(best.x), int(best.y)) + Vector2i(0, -3)
		var free := map.nearest_free(wanted, _extra_cells)
		_extra_cells[free] = true
		moved.x = free.x
		moved.z = free.y
		out.append(moved)
	return out


## El objeto de la lista más cercano al rayo del mouse (height = altura del centro a apuntar).
func _pick(nodes: Array, height: float) -> Node3D:
	var mouse := get_viewport().get_mouse_position()
	var origin := camera.project_ray_origin(mouse)
	var normal := camera.project_ray_normal(mouse)
	for node: Node3D in nodes:
		var center := node.position + Vector3(0, height, 0)
		var closest := origin + normal * (center - origin).dot(normal)
		if closest.distance_to(center) < 0.7:
			return node
	return null


func _mouse_ground() -> Vector3:
	var mouse := get_viewport().get_mouse_position()
	var hit: Variant = Plane(Vector3.UP, 0.0).intersects_ray(
		camera.project_ray_origin(mouse), camera.project_ray_normal(mouse))
	return hit if hit != null else player.position


func _enemy_under_mouse() -> Enemy:
	var mouse := get_viewport().get_mouse_position()
	var origin := camera.project_ray_origin(mouse)
	var normal := camera.project_ray_normal(mouse)
	var best: Enemy = null
	var best_distance := PICK_RADIUS
	for enemy in enemies:
		if not enemy.stats.is_alive() or not enemy.visible:
			continue
		var center := enemy.position + Vector3(0, 0.6 * enemy.model.scale.y, 0)
		var closest := origin + normal * (center - origin).dot(normal)
		var distance := closest.distance_to(center) / enemy.model.scale.y
		if distance < best_distance:
			best = enemy
			best_distance = distance
	return best


func _follow_camera() -> void:
	# La cámara sigue al héroe sobre el suelo: al subir la rampa no se corre sola, el héroe sube en pantalla.
	camera.position = Vector3(player.position.x, 0.0, player.position.z) + camera.transform.basis.z * 25.0


func _on_damaged(actor: Actor, amount: int, crit: bool, boosted: bool) -> void:
	var look := damage_look(actor == player, amount, crit, boosted)
	_float_text(look.text, actor.position + Vector3(0, 1.5, 0), look.color, look.size)


func _on_avoided(actor: Actor, kind: StringName) -> void:
	var blocked := kind == &"bloqueo"
	_float_text("Bloqueo" if blocked else "Evasión", actor.position + Vector3(0, 2.0, 0),
		Color("9fd0ff") if blocked else Color("d8d8d8"), 44)


## Cómo se ve un número de daño.
## Al jugador: rojo, y si es crítico con "!!". Al enemigo: blanco si es solo daño base;
## amarillo con "!" si fue crítico o tuvo multiplicador (por ejemplo Golpe poderoso).
static func damage_look(on_player: bool, amount: int, crit: bool, boosted: bool) -> Dictionary:
	if on_player:
		return {"text": str(amount) + ("!!" if crit else ""), "color": Color("ff6b5e"), "size": 64 if crit else 48}
	if crit or boosted:
		return {"text": str(amount) + "!", "color": Color("ffd23f"), "size": 64}
	return {"text": str(amount), "color": Color.WHITE, "size": 48}


func _float_text(text: String, at: Vector3, color: Color, font_size: int) -> void:
	var label := _make_label(font_size)
	label.text = text
	label.modulate = color
	label.position = at
	add_child(label)
	var tween := label.create_tween()
	tween.tween_property(label, "position:y", at.y + 0.9, 0.7)
	tween.tween_callback(label.queue_free)


func _on_enemy_died(enemy: Enemy) -> void:
	var amount := XpRules.reward(player.stats.level, enemy.stats.base)
	player.progression.add_xp(amount)
	_float_text("+%d XP" % amount, enemy.position + Vector3(0, 2.2, 0), Color("b48cff"), 48)
	if enemy.boss_id != "" and not bosses_killed.has(enemy.boss_id):
		bosses_killed[enemy.boss_id] = true
		_save_progress()
		if door != null and not door.is_open and not enemy.is_final_boss:
			var text := "Jefe derrotado (%d/%d)" % [_killed_intermediates(), map_data.intermediate_bosses.size()]
			hud.flash_message(text + "\nLa puerta de troncos se desbloqueó" if door_unlocked() else text)


func _on_potion_used(_id: String, amount: float, is_life: bool) -> void:
	_float_text("+%d" % roundi(amount), player.position + Vector3(0, 1.7, 0), Color("62d96b") if is_life else Color("5aa9ff"), 52)


func _on_level_up(level: int) -> void:
	hud.flash_message("¡Nivel %d!" % level)


func _on_player_died() -> void:
	var lost := player.progression.apply_death_penalty()
	var place := active_point.display_name if active_point else "el inicio"
	hud.show_message("Has muerto\nPerdiste %d XP\nPresioná R para revivir en %s" % [lost, place])


## Revivir conserva el nivel. Solo funciona si el personaje murió.
func _revive_player() -> void:
	if player.stats.is_alive():
		return
	player.revive(_revive_position())
	hud.show_message("")


func _make_label(font_size: int) -> Label3D:
	var label := Label3D.new()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = font_size
	label.outline_size = 12
	label.pixel_size = 0.006
	return label


## Luz y ambiente. `v` es la hoja Visual del Excel; lo que falte usa los valores por defecto de arriba.
func _build_environment(v: Dictionary) -> void:
	# Sol cálido en ángulo más bajo para dar volumen y sombras marcadas
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(float(v.get("sol_angulo_x", SUN_ANGLE.x)), float(v.get("sol_angulo_y", SUN_ANGLE.y)), 0)
	sun.light_color = Color(str(v.get("sol_color", SUN_COLOR.to_html(false))))
	sun.light_energy = float(v.get("sol_energia", SUN_ENERGY))
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.72
	sun.shadow_blur = 1.5
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 1.5
	# Modo ortogonal: aprovecha mejor el mapa de sombras con la cámara isométrica
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 45.0
	add_child(sun)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("10151c")
	# Ambiente frío para que las sombras tengan contraste real
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(str(v.get("ambiente_color", AMBIENT_COLOR.to_html(false))))
	env.ambient_light_energy = float(v.get("ambiente_energia", AMBIENT_ENERGY))
	# Tone mapping y corrección sutil de color (compatible con gl_compatibility)
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = float(v.get("exposicion", EXPOSURE))
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = float(v.get("contraste", 1.08))
	env.adjustment_saturation = float(v.get("saturacion", 0.9))
	# Glow muy sutil (resalta bolas de fuego y santuarios sin quemar blancos)
	env.glow_enabled = true
	env.glow_intensity = float(v.get("glow_intensidad", 0.35))
	env.glow_strength = 0.85
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.15
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
