extends SceneTree
## La frontera entre las dos zonas es infranqueable: con la puerta de troncos cerrada, un cuerpo de radio 0,28
## no puede cruzar de un lado al otro de la franja de árboles. Se recorre la franja con una malla de 0,2.
## Uso: godot --headless --path . --script res://tests/test_frontera.gd   (SEMILLAS=n para cambiar la cantidad)

const BODY := 0.28
const STEP := 0.2
var failures := 0


func _initialize() -> void:
	var count := int(OS.get_environment("SEMILLAS")) if OS.get_environment("SEMILLAS") != "" else 12
	for n in count:
		_check(100 + n * 37)
	print("fronteras probadas: %d | fallas: %d" % [count, failures])
	quit(1 if failures > 0 else 0)


func _check(seed_value: int) -> void:
	var data := MapGenerator.new().generate(seed_value)
	var map := IsoMap.new()
	map.load_data(data)
	var visible_items: int = data.barrier.trees.size() + data.barrier.rocks.size()
	if visible_items > 160:  # antes eran ~500 árboles en la frontera
		failures += 1
		print("FALLA semilla %d: la frontera dibuja %d árboles y rocas (máximo 160)" % [seed_value, visible_items])
	var door: Dictionary = data.door
	var horizontal := str(door.axis) == "z"
	var band := int(door.y) if horizontal else int(door.x)
	var along_door := int(door.x) if horizontal else int(door.y)
	var limit := 100
	for cell in map.size.x * map.size.y:
		var c := Vector2i(cell % map.size.x, cell / map.size.x)
		var along := c.x if horizontal else c.y
		var across := c.y if horizontal else c.x
		if absi(across - band) <= 2 and absi(along - along_door) <= int(door.width) / 2:
			map.block_cell(c)  # la puerta de troncos cerrada
	var lo := band - 5.0
	var hi := band + 6.0
	var steps_along := int((limit - 2.0) / STEP)
	var steps_across := int((hi - lo) / STEP)
	var seen := PackedByteArray()
	seen.resize(steps_along * steps_across)
	var stack: Array[Vector2i] = []
	for i in steps_along:
		stack.append(Vector2i(i, 0))
		seen[i] = 1
	var crossed := false
	var leak := Vector2.ZERO
	while not stack.is_empty() and not crossed:
		var node: Vector2i = stack.pop_back()
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n := node + d
			if n.x < 0 or n.y < 0 or n.x >= steps_along or n.y >= steps_across or seen[n.y * steps_along + n.x] == 1:
				continue
			seen[n.y * steps_along + n.x] = 1
			var a := 1.0 + n.x * STEP
			var b := lo + n.y * STEP
			var pos := Vector3(a, 0.0, b) if not horizontal else Vector3(a, 0.0, b)
			if not horizontal:
				pos = Vector3(b, 0.0, a)
			if not map.fits(pos, BODY):
				continue
			if n.y >= steps_across - 2:
				crossed = true
				leak = Vector2(pos.x, pos.z)
				break
			stack.append(n)
	if crossed:
		failures += 1
		print("FALLA semilla %d: se cruza la frontera cerca de (%.1f, %.1f)" % [seed_value, leak.x, leak.y])
	map.free()
