extends SceneTree
## Prueba del mapa procedural dentro del juego (monstruos, santuarios, cofres).
##   godot --headless --path . --script res://tests/test_procedural.gd
## Sale con código 1 si algo falla.

const SEEDS := [3, 42, 777, 12345, 99999]
var failures := 0
var _seeds_left: Array = SEEDS.duplicate()
var _main: Node
var _frames := 0


func check(ok: bool, text: String) -> void:
	if not ok:
		failures += 1
		print("FALLA " + text)


func _initialize() -> void:
	root.set_meta(&"sin_guardado", true)
	_next()


func _next() -> void:
	if _main != null:
		_main.queue_free()
	root.set_meta(&"semilla_prueba", _seeds_left.pop_front())
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	_frames = 0


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 3:
		return false
	var m: Main = _main
	var map: IsoMap = m.map
	var seed_value: int = m.map_seed
	check(m.enemies.size() >= 40, "semilla %d: pocos monstruos (%d)" % [seed_value, m.enemies.size()])
	var low := 0.0
	var high := 0.0
	var near_start := 0
	for e: Enemy in m.enemies:
		var cell := map.world_to_cell(e.position)
		check(map.is_walkable(cell), "semilla %d: monstruo en casilla bloqueada %s" % [seed_value, cell])
		check(not map.is_safe(e.position), "semilla %d: monstruo en la zona segura" % seed_value)
		check(e.stats.level >= 1 and e.stats.level <= 10, "semilla %d: nivel fuera de 1-10" % seed_value)
		if Vector2(cell).distance_to(Vector2(map.player_spawn)) < 18.0:
			check(e.stats.level <= 4, "semilla %d: monstruo de nivel %d pegado al inicio" % [seed_value, e.stats.level])
		if Vector2(cell).distance_to(Vector2(map.player_spawn)) < 30.0:
			near_start += 1
			low += e.stats.level
	var far := m.enemies.filter(func(e): return Vector2(map.world_to_cell(e.position)).distance_to(Vector2(map.player_spawn)) > 60.0)
	for e: Enemy in far:
		high += e.stats.level
	check(near_start > 0 and (far.is_empty() or high / far.size() > low / near_start + 2.0), "semilla %d: el nivel no sube con la distancia (cerca %.1f, lejos %.1f)" % [seed_value, low / maxf(near_start, 1), high / maxf(far.size(), 1)])
	check(map.is_safe(m.player.position), "semilla %d: el jugador no empieza en zona segura" % seed_value)
	for chest: Chest in m.chests:
		check(map.terrain_at(chest.cell) != "#" and _reachable(map, chest.cell), "semilla %d: cofre inalcanzable en %s" % [seed_value, chest.cell])
	for point: SavePoint in m.save_points:
		check(_reachable(map, point.cell), "semilla %d: santuario inalcanzable en %s" % [seed_value, point.cell])
	check(m.door != null and not map.is_walkable(m.door.cell), "semilla %d: falta la puerta o no bloquea" % seed_value)
	var behind_camp: Dictionary = m.map_data.camps.filter(func(c): return c.behind)[0]
	check(not _arrives(map, Vector2i(behind_camp.x, behind_camp.y)), "semilla %d: se llega detrás de la puerta cerrada" % seed_value)
	var door_cells: Array[Vector2i] = m.door.cells()
	check(door_cells.size() == 3 and door_cells.all(func(c): return not map.is_walkable(c)), "semilla %d: la puerta no bloquea sus 3 casillas" % seed_value)
	for door_cell in door_cells:
		map.unblock_cell(door_cell)
	check(_arrives(map, Vector2i(behind_camp.x, behind_camp.y)), "semilla %d: con la puerta abierta no se llega detrás" % seed_value)
	for door_cell in door_cells:
		map.block_cell(door_cell)
	check((Cabin.model_path() == "" or m.cabin != null) and (m.cabin == null or m.cabin.blocked_cells().all(func(c): return not map.is_walkable(c)) and not map.is_walkable(m.cabin.door_cell())), "semilla %d: falta la cabaña o no bloquea sus casillas" % seed_value)
	var bosses: Array = m.enemies.filter(func(e): return e.boss_id != "")
	var finals: Array = bosses.filter(func(e): return e.is_final_boss)
	check(bosses.size() == 3 and finals.size() == 1, "semilla %d: debe haber 3 jefes (2 intermedios y el final), hay %d" % [seed_value, bosses.size()])
	for boss: Enemy in bosses:
		var boss_cell := map.world_to_cell(boss.position)
		if boss.is_final_boss:
			check(boss.stats.level == 10 and not _arrives(map, boss_cell), "semilla %d: el jefe final debe ser nivel 10 y estar detrás de la puerta cerrada" % seed_value)
		else:
			check(_arrives(map, boss_cell) and boss.stats.level >= 2, "semilla %d: jefe intermedio inalcanzable o de nivel bajo (%d)" % [seed_value, boss.stats.level])
	check(m.chests.size() == (4 if m.cabin != null else 3) and m.save_points.size() == 3, "semilla %d: faltan cofres o santuarios" % seed_value)
	_check_door_flow(m, map, behind_camp, seed_value)  # al final: abre la puerta
	if _seeds_left.is_empty():
		print("mapas procedurales probados: %d | fallas: %d" % [SEEDS.size(), failures])
		quit(1 if failures > 0 else 0)
		return true
	_next()
	return false


## Alguna casilla vecina caminable se alcanza desde el inicio (los cofres y santuarios bloquean su casilla).
func _reachable(map: IsoMap, cell: Vector2i) -> bool:
	for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var n := cell + d
		if map.is_walkable(n) and not map.find_path(map.cell_to_world(map.player_spawn), map.cell_to_world(n)).is_empty():
			return true
	return false


## El camino llega de verdad a la casilla (find_path devuelve un camino parcial si no se puede llegar).
func _arrives(map: IsoMap, goal: Vector2i) -> bool:
	var path := map.find_path(map.cell_to_world(map.player_spawn), map.cell_to_world(goal))
	return not path.is_empty() and map.world_to_cell(path[path.size() - 1]) == goal


## Etapa 5: la puerta se abre solo cuando murieron los 2 jefes intermedios y el jugador se acerca.
func _check_door_flow(m: Main, map: IsoMap, behind_camp: Dictionary, seed_value: int) -> void:
	var door: LogDoor = m.door
	var intermediates: Array = m.enemies.filter(func(e): return e.boss_id != "" and not e.is_final_boss)
	check(not m.door_unlocked(), "semilla %d: la puerta empieza desbloqueada" % seed_value)
	m.player.position = door.position + Vector3(2.0, 0.0, 2.0)
	m._update_door()
	check(not door.is_open and not door.is_opening, "semilla %d: la puerta se abrió sin desbloquear" % seed_value)
	intermediates[0].stats.died.emit()
	check(not m.door_unlocked() and m._killed_intermediates() == 1, "semilla %d: con 1 jefe la puerta no debe desbloquearse" % seed_value)
	m.player.position = door.position + Vector3(20.0, 0.0, 20.0)
	m._update_door()
	intermediates[1].stats.died.emit()
	check(m.door_unlocked(), "semilla %d: con los 2 jefes la puerta debe desbloquearse" % seed_value)
	m.player.position = door.position + Vector3(20.0, 0.0, 20.0)
	m._update_door()
	check(not door.is_opening and not door.is_open, "semilla %d: la puerta se abrió con el jugador lejos" % seed_value)
	m.player.position = door.position + Vector3(4.0, 0.0, 0.0)
	m._update_door()
	check(door.is_opening or door.is_open, "semilla %d: la puerta no empezó a abrirse a 4 casillas" % seed_value)
	check(not _arrives(map, Vector2i(behind_camp.x, behind_camp.y)) or door.is_open, "semilla %d: pasa antes de terminar de abrirse" % seed_value)
	if door.is_opening:
		door._finish()  # la animación real dura 0,83 s; el fin se simula
	check(door.is_open and _arrives(map, Vector2i(behind_camp.x, behind_camp.y)), "semilla %d: abierta, no se llega detrás" % seed_value)
	var saved := {"jefes_muertos": m.bosses_killed.keys(), "puerta_abierta": door.is_open}
	check(saved.jefes_muertos.size() == 2 and saved.puerta_abierta, "semilla %d: el guardado no tiene los jefes o la puerta" % seed_value)
