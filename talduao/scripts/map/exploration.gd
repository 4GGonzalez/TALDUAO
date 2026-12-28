class_name Exploration
extends RefCounted
## Casillas que el personaje ya descubrió. Se guarda por personaje (hoy en un archivo local;
## cuando exista el servidor, en su base de datos).

var size := Vector2i.ZERO
var map_seed := 0  ## semilla del mapa; lo explorado solo vale para esa semilla (0 = mapa fijo)
var dirty := false
var revision := 0  ## sube cada vez que se descubren casillas (el mapa M se redibuja solo si cambió)
var _cells := PackedByteArray()


func setup(map_size: Vector2i, seed_value := 0) -> void:
	size = map_size
	map_seed = seed_value
	_cells = PackedByteArray()
	_cells.resize(size.x * size.y)
	dirty = false


func is_explored(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < size.x and cell.y < size.y and _cells[cell.y * size.x + cell.x] == 1


func explored_count() -> int:
	var total := 0
	for value in _cells:
		total += value
	return total


## Descubre las casillas cuyo centro está a menos de `radius` del punto (en el mundo).
## Devuelve las casillas nuevas.
func reveal(center: Vector3, radius: float) -> Array[Vector2i]:
	var fresh: Array[Vector2i] = []
	var min_x := maxi(floori(center.x - radius), 0)
	var max_x := mini(ceili(center.x + radius), size.x - 1)
	var min_y := maxi(floori(center.z - radius), 0)
	var max_y := mini(ceili(center.z + radius), size.y - 1)
	for y in range(min_y, max_y + 1):
		for x in range(min_x, max_x + 1):
			var index := y * size.x + x
			if _cells[index] == 0 and Vector2(x + 0.5, y + 0.5).distance_to(Vector2(center.x, center.z)) <= radius:
				_cells[index] = 1
				fresh.append(Vector2i(x, y))
	if not fresh.is_empty():
		dirty = true
		revision += 1
	return fresh


func save(path: String) -> bool:
	var rows: Array[String] = []
	for y in size.y:
		var row := ""
		for x in size.x:
			row += "1" if _cells[y * size.x + x] == 1 else "0"
		rows.append(row)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify({"semilla": map_seed, "filas": rows}))
	dirty = false
	return true


## Lee el archivo. Si no existe, no coincide con el tamaño o es de otra semilla, deja todo sin explorar.
func load_file(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary or not parsed.get("filas") is Array:
		return false
	if int(parsed.get("semilla", 0)) != map_seed:
		return false  # exploración de otro mapa
	var rows: Array = parsed.filas
	if rows.size() != size.y:
		return false
	for y in size.y:
		if str(rows[y]).length() != size.x:
			return false
	for y in size.y:
		for x in size.x:
			_cells[y * size.x + x] = 1 if str(rows[y])[x] == "1" else 0
	dirty = false
	revision += 1
	return true
