# Optimización de rendimiento (TALDUAO)

> Hallazgos de una revisión externa de `actor.gd`, `enemy.gd` e `iso_map.gd` (Godot 4, juego 3D
> isométrico, mapa 80×80, ~100+ enemigos). Verificalos contra el código actual y aplicalos de a uno,
> **sin cambiar mecánicas, stats ni balance**. Antes de cada cambio, medir (Depurador > Monitores:
> draw calls, objetos, primitivas dibujadas, FPS; y Profiler) y comparar después.
>
> No se midió nada en el juego real: son hallazgos por lectura de código. Verificar con el Profiler.

## Qué NO es el problema

Los árboles, rocas, muros y suelo ya se dibujan con `MultiMesh` (agrupados en `_flush_batches`):
son unos pocos draw calls. No hay que tocar eso.

## A) Actores (`actor.gd` / `enemy.gd`): mayor impacto en CPU

1. **`Actor.can_step()` recorre todos los actores** del grupo `"actors"` en cada movimiento.
   `follow_path` lo llama 1 vez y `_free_step` hasta 5 veces, por enemigo y por frame; además
   `get_nodes_in_group()` crea un array nuevo cada vez. Costo cuadrático.
   ```gdscript
   static var all: Array[Actor] = []
   # en setup(): all.append(self)
   func _exit_tree() -> void:
   	all.erase(self)

   func can_step(target: Vector3) -> bool:
   	var mine := body_radius()
   	for other in all:
   		if other == self:
   			continue
   		if absf(other.position.x - target.x) > 2.0 or absf(other.position.z - target.z) > 2.0:
   			continue  # lejos: ni mirar
   		if not other.stats.is_alive():
   			continue
   		if ghost > 0.0 and other is Enemy:
   			continue
   		var gap := target.distance_to(other.position)
   		if gap < mine + other.body_radius() and gap < position.distance_to(other.position):
   			return false
   	return true
   ```
   Subir el `2.0` solo si hay jefes con escala muy grande.
2. **Dormir enemigos lejanos** (`enemy.gd`, en `_physics_process` justo después del chequeo de `is_alive()`):
   ```gdscript
   const SLEEP_DISTANCE := 30.0  # ajustar
   if state == &"idle" and position.distance_squared_to(player.position) > SLEEP_DISTANCE * SLEEP_DISTANCE:
   	return
   ```
   El respawn sigue funcionando (se atiende antes).
3. Si el punto 1 no alcanza: **grilla espacial** (hash por celda) para `can_step`.
4. `Enemy._sees_player()` hace un raycast (`map.has_clear_line`) cada frame: espaciarlo a 5 o 10 veces por segundo.
5. Cada enemigo en `chase` llama `map.find_path()` cada 0,3 s: escalonar las llamadas entre frames
   (que no repathen todos en el mismo frame) o usar un mapa de distancias compartido hacia el jugador.
6. `Actor._build_model` crea 4 meshes y 5 materiales por actor: compartirlos con variables estáticas y
   dejar único solo el material del cuerpo (el del `flash`).

## B) Mapa (`iso_map.gd`)

7. **Conos de árboles** (en `_flush_batches`, rama `key[0]`): `CylinderMesh` usa 64 segmentos y 4 anillos
   por defecto, así que miles de árboles son cientos de miles de triángulos.
   ```gdscript
   cone.radial_segments = 8
   cone.rings = 1
   cone.cap_top = false
   ```
8. **`is_walkable()` es lento** y se llama constantemente (`has_clear_line`, `fits`, `find_path`): busca
   texto en `_rows`, `BLOCKING.has()` y `_blocked.has()` en cada llamada. Crear
   `var _walk := PackedByteArray()` (`size.x * size.y` bytes, 1 = caminable). Llenarla en
   `_build_astar()` a partir de `BLOCKING` (sin llamar a `is_walkable`), actualizarla en `block_cell()`, y:
   ```gdscript
   func is_walkable(cell: Vector2i) -> bool:
   	if cell.x < 0 or cell.y < 0 or cell.x >= size.x or cell.y >= size.y:
   		return false
   	return _walk[cell.y * size.x + cell.x] == 1
   ```
   Redimensionarla y llenarla **en cada llamada a `_build_astar()`** (necesario para regenerar el mapa;
   ver `MAPA_PROCEDURAL.md`).
9. **Suavizado de `find_path`** cuadrático: limitar la búsqueda hacia adelante.
   ```gdscript
   const SMOOTH_LOOKAHEAD := 10
   for j in range(mini(points.size() - 1, index + SMOOTH_LOOKAHEAD), index, -1):
   ```
10. `has_clear_line` muestrea cada 0.2 unidades (las celdas miden 1.0): probar 0.33 y verificar que no se corte en esquinas.
11. Opcional: los boxes de suelo (`Vector3(1, 0.2, 1)`) no necesitan proyectar sombra:
    `node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF`.

## Orden sugerido

7, 8, 1, 2, 9, 4, 5, 6, 10, 11, 3. Después de cada paso, decir qué métrica debería haber cambiado.

## Niebla de guerra y exploración (revisadas)

- `FogOfWar` es una capa a pantalla completa con un shader liviano. Su costo depende de la resolución,
  no del mapa ni de los enemigos. Confirmar ocultándola (`_quad.visible = false`) y comparando FPS.
- `FogOfWar.mark()` sube una textura de 80×80 bytes solo cuando se descubren casillas: costo despreciable.
- `Exploration.reveal()` recorre unas 225 casillas (radio 7) cada vez que se llama. Si el script del
  jugador lo llama en cada frame, conviene llamarlo solo cuando el jugador cambia de casilla
  (`map.world_to_cell(position)` distinto de la anterior). No se vio el script que lo llama: verificar.
- `Exploration.explored_count()` recorre las 6400 casillas. Si se llama en cada frame (por ejemplo desde
  el HUD), guardar un contador que suba en `reveal()` en lugar de recalcularlo.
- Con mapas aleatorios hay dos cambios **obligatorios** (no de rendimiento): ver `MAPA_PROCEDURAL.md`,
  sección "Niebla de guerra y exploración".
