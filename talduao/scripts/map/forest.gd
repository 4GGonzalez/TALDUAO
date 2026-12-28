class_name Forest
extends RefCounted
## Bosque: agrupa las casillas de árbol ("T") en pocos árboles grandes. Cada árbol tapa un cuadrado de
## (2 * COVER + 1) casillas de lado alrededor de su tronco, así que el bosque se ve igual de cerrado con
## unos 800 modelos en todo el mapa en lugar de uno por casilla. Las casillas de árbol siguen bloqueando
## igual que antes: esto solo decide dónde se dibuja cada modelo.

## Radio (en casillas, medido como cuadrado) que tapa cada árbol: 1 = un cuadrado de 3 x 3.
const COVER := 1


## Casillas donde va el tronco de cada árbol. Recorre el mapa de arriba abajo y, ante la primera casilla
## de árbol sin cubrir, planta el árbol (sobre una casilla de árbol vecina) que tape más casillas sin cubrir.
## Todas las casillas de árbol quedan tapadas por algún árbol.
static func spots(rows: Array, cover := COVER) -> Array[Vector2i]:
	var height := rows.size()
	var width: int = String(rows[0]).length()
	var covered := PackedByteArray()
	covered.resize(width * height)
	var result: Array[Vector2i] = []
	for y in height:
		for x in width:
			if rows[y][x] != "T" or covered[y * width + x] == 1:
				continue
			var best := Vector2i(x, y)
			var best_count := -1
			for dy in range(-cover, cover + 1):
				for dx in range(-cover, cover + 1):
					var candidate := Vector2i(x + dx, y + dy)
					if not _is_tree(rows, candidate, width, height):
						continue
					var count := _uncovered_around(rows, covered, candidate, cover, width, height)
					if count > best_count:
						best_count = count
						best = candidate
			for wy in range(-cover, cover + 1):
				for wx in range(-cover, cover + 1):
					var cell := best + Vector2i(wx, wy)
					if cell.x >= 0 and cell.y >= 0 and cell.x < width and cell.y < height:
						covered[cell.y * width + cell.x] = 1
			result.append(best)
	return result


static func _is_tree(rows: Array, cell: Vector2i, width: int, height: int) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < width and cell.y < height and rows[cell.y][cell.x] == "T"


static func _uncovered_around(rows: Array, covered: PackedByteArray, center: Vector2i, cover: int, width: int, height: int) -> int:
	var count := 0
	for wy in range(-cover, cover + 1):
		for wx in range(-cover, cover + 1):
			var cell := center + Vector2i(wx, wy)
			if _is_tree(rows, cell, width, height) and covered[cell.y * width + cell.x] == 0:
				count += 1
	return count
