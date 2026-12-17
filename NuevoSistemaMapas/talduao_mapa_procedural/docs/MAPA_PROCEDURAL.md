# Generación procedural del mapa (TALDUAO)

> Documento de referencia. Lo preparó otra conversación de Claude que no tiene acceso al repo completo:
> vio `actor.gd`, `enemy.gd`, `iso_map.gd`, `exploration.gd` y `fog_of_war.gd`, y **no vio** el script que
> carga el mapa y coloca al jugador y a los monstruos. Verificá todo contra el código actual antes de aplicarlo.

## Objetivo

Cada partida nueva genera un mapa distinto (semilla nueva). Guardar solo la semilla permite
regenerar el mismo mapa al continuar una partida.

## Archivos del paquete

| Archivo | Para qué |
|---|---|
| `scripts/map/map_generator.gd` | Clase `MapGenerator`. Devuelve un `Dictionary` con el mapa. |
| `tests/test_map_generator.gd` | Prueba con 300 semillas (conectividad, determinismo, tamaño). |
| `docs/MAPA_PROCEDURAL.md` | Este documento. |
| `docs/OPTIMIZACION.md` | Hallazgos de rendimiento (independientes del generador). |

## Uso

```gdscript
var data := MapGenerator.new().generate()        # semilla nueva cada vez
var data := MapGenerator.new().generate(12345)   # misma semilla = mismo mapa
map.load_data(data)                              # requiere el parche de IsoMap (abajo)
```

`generate(0)` (o sin argumento) elige una semilla aleatoria (nunca 0). La semilla usada queda en `data.seed`.

## Formato del `Dictionary` devuelto

| Clave | Tipo | Contenido |
|---|---|---|
| `name` | String | Nombre del mapa (`"Tierras de campamentos"`). |
| `seed` | int | Semilla usada. Guardarla en la partida. |
| `rows` | Array de String | 80 filas de 80 caracteres. **Mismo formato que el JSON actual**: `#` muro, `T` árbol, `R` roca, `.` pasto, `,` tierra. |
| `player_spawn` | `[x, y]` | Casilla de inicio del jugador (siempre caminable). |
| `safe_zone` | `[x, y, w, h]` | Rectángulo 7×7 alrededor del inicio, para `IsoMap.safe_zones`. |
| `camps` | Array de `{x, y, zone}` | Centro de cada campamento (siempre caminable y alcanzable desde el inicio). `zone` va de 0 (cerca del inicio) a 4 (lejos). |

Coordenadas en casillas (1 casilla = 1 unidad). Para pasar a mundo: `IsoMap.cell_to_world(Vector2i(x, y))`.

## Parche necesario en `scripts/map/iso_map.gd`

Hoy `load_map(path)` lee un JSON. Hay que separarlo en `load_map` + `load_data(data)` para cargar un
mapa en memoria, y poder **regenerar** sin dejar basura del mapa anterior.

**No reemplazar el archivo entero:** `iso_map.gd` puede estar siendo modificado por la optimización
(ver `OPTIMIZACION.md`). Aplicar solo estos cambios:

1. Agregar la variable (junto a `_batches`):
   ```gdscript
   var _visual_nodes: Array[Node] = []  # lo que dibuja el mapa, para poder regenerarlo
   ```
2. Reemplazar `load_map` por estas dos funciones:
   ```gdscript
   func load_map(path: String) -> bool:
   	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
   	if typeof(data) != TYPE_DICTIONARY:
   		push_error("Mapa inválido: " + path)
   		return false
   	return load_data(data)


   ## Carga un mapa ya armado en memoria (por ejemplo, el de MapGenerator).
   ## Se puede llamar varias veces: borra el mapa anterior.
   func load_data(data: Dictionary) -> bool:
   	for node in _visual_nodes:
   		node.queue_free()
   	_visual_nodes.clear()
   	_blocked.clear()
   	_batches.clear()
   	map_name = data.name
   	_rows = data.rows
   	size = Vector2i(_rows[0].length(), _rows.size())
   	if data.has("player_spawn"):
   		player_spawn = Vector2i(data.player_spawn[0], data.player_spawn[1])
   	if data.has("safe_zone"):
   		var z: Array = data.safe_zone
   		safe_zones = [Rect2i(z[0], z[1], z[2], z[3])]
   	_build_astar()
   	_build_visuals()
   	return true
   ```
3. En `_flush_batches`, justo después de `add_child(node)`, agregar:
   ```gdscript
   		_visual_nodes.append(node)
   ```

Verificado: cargar dos mapas seguidos deja solo los nodos del último y el punto de inicio resulta caminable.

**Si se aplicó la tabla `_walk` (ver `OPTIMIZACION.md`, punto 8):** debe llenarse y redimensionarse
dentro de `_build_astar()` (que `load_data` llama cada vez), no una sola vez al inicio. Si no, al regenerar
el mapa quedaría la tabla del anterior.

## Niebla de guerra y exploración (obligatorio con mapas aleatorios)

Revisados `exploration.gd` y `fog_of_war.gd`. Con un mapa fijo funcionan bien; con mapas aleatorios
hay dos problemas reales:

**1. Lo explorado se guarda por personaje y no sabe de qué mapa es.** `Exploration.load_file` acepta
cualquier archivo con el mismo tamaño (80×80), así que al empezar una partida con otro mapa cargaría
casillas "descubiertas" del mapa anterior, y la niebla mostraría zonas que el jugador nunca visitó.
Solución: guardar la semilla dentro del archivo y exigir que coincida.

En `exploration.gd`:
```gdscript
var map_seed := 0  ## semilla del mapa al que pertenece lo explorado (0 = mapa fijo)

func setup(map_size: Vector2i, seed_value := 0) -> void:
	size = map_size
	map_seed = seed_value
	# ... (el resto igual)

# en save():
file.store_string(JSON.stringify({"semilla": map_seed, "filas": rows}))

# en load_file(), justo antes de `var rows: Array = parsed.filas`:
if int(parsed.get("semilla", 0)) != map_seed:
	return false  # es de otro mapa
```
Uso: `exploration.setup(map.size, data.seed)`. Partida nueva: no llamar a `load_file` (empieza sin explorar).
Continuar: `generate(saved_seed)`, `setup(map.size, saved_seed)` y `load_file(...)`.
Los archivos viejos (sin `semilla`) siguen cargando para mapas fijos, porque se leen como semilla 0.

**2. `FogOfWar.setup` agrega la capa de niebla a la cámara y nunca la quita.** Si se llama otra vez al
generar un mapa nuevo, quedan dos capas apiladas; y liberar el nodo `FogOfWar` no borra la capa, porque
cuelga de la cámara. Solución en `fog_of_war.gd`:
```gdscript
var _quad: MeshInstance3D   # (junto a las otras variables)

# al principio de setup():
if _quad != null and is_instance_valid(_quad):
	_quad.queue_free()  # setup repetido (mapa nuevo): quitar la capa anterior

# en setup(), reemplazar la variable local `quad` por `_quad` en todas sus líneas:
_quad = MeshInstance3D.new()
_quad.mesh = QuadMesh.new()
(_quad.mesh as QuadMesh).size = Vector2(2, 2)
_quad.material_override = _material
_quad.extra_cull_margin = 16384.0
camera.add_child(_quad)

func _exit_tree() -> void:
	if _quad != null and is_instance_valid(_quad):
		_quad.queue_free()
```

Verificado en Godot 4.4.1 sin interfaz: misma semilla recarga lo explorado, otra semilla no; un archivo
viejo sin semilla sigue sirviendo para mapas fijos; tras dos `setup` seguidos la cámara tiene 1 capa (no 2),
y 0 al liberar la niebla.

**Rendimiento de la niebla:** el shader es una capa a pantalla completa con pocas lecturas de textura;
su costo depende de la resolución de pantalla, no del tamaño del mapa ni de la cantidad de enemigos, y no
es un cuello de botella por lectura de código. Para confirmarlo, ocultar la capa un momento
(`_quad.visible = false`) y comparar los FPS.

## Pendiente: conectar con el resto del juego (lo que esta conversación no pudo ver)

El script que hoy llama a `load_map`, ubica al jugador y crea los monstruos y cofres. Hay que:

1. Reemplazar la carga del JSON fijo por `map.load_data(MapGenerator.new().generate())` al empezar una partida nueva.
2. Colocar al jugador en `map.cell_to_world(map.player_spawn)`.
3. Crear un grupo de monstruos por cada entrada de `data.camps`, ubicados con `map.nearest_free(...)` alrededor del centro.
4. Escalar nivel, stats y XP de esos monstruos según `camp.zone` (0 a 4). Si ya existe un escalado por zona (por ejemplo `enemy_area_scaler`), usar `zone` como entrada.
5. Si el juego guarda partidas: guardar `data.seed` y, al continuar, usar `MapGenerator.new().generate(saved_seed)`. No hace falta guardar el mapa. Pasar la misma semilla a `Exploration.setup` (ver sección anterior).
6. Llamar de nuevo a `FogOfWar.setup(camera, exploration, radius)` con la `Exploration` del mapa nuevo (con el cambio de la sección anterior no deja capas duplicadas).
7. Revisar cualquier lugar que dependa de coordenadas fijas del mapa viejo (cofres, puntos de guardado, jefes). Con mapas aleatorios hay que ubicarlos a partir de `camps` o de casillas libres.

## Parámetros de `MapGenerator` (propiedades, se cambian antes de `generate`)

| Propiedad | Defecto | Efecto |
|---|---|---|
| `width`, `height` | 80, 80 | Tamaño del mapa. |
| `camp_count` | 14 | Cantidad de campamentos. |
| `camp_min_gap` | 12.0 | Distancia mínima entre campamentos. |
| `spawn_min_gap` | 14.0 | Distancia mínima del inicio al primer campamento. |
| `forest_threshold` | 0.0 | Más bajo = más bosque. 0.05 → ~41% de árboles, 0.0 → ~49%, −0.05 → ~57%. |
| `tree_scatter` | 0.04 | Árboles sueltos fuera de los bosques. |
| `rock_chance` | 0.015 | Probabilidad de roca en cada casilla libre. |
| `extra_links` | 3 | Caminos extra entre campamentos (rutas alternativas). |
| `zone_count` | 5 | Cantidad de zonas de dificultad. |

**Importante:** si ya hay partidas guardadas con semilla, cambiar estos valores (o el algoritmo) hace
que la misma semilla produzca otro mapa. Elegir los valores definitivos antes de lanzar, o guardar
también una versión del generador junto con la semilla.

## Cómo funciona (resumen)

1. Rellena el mapa con muro perimetral, bosque por ruido simplex (manchas) más árboles sueltos y rocas.
2. Elige el inicio cerca de un borde y le abre un claro con zona segura.
3. Coloca campamentos al azar respetando las distancias mínimas y les abre un claro (radio 2 o 3).
4. Une inicio y campamentos con un árbol de caminos mínimo; cada camino es sinuoso y a veces se ensancha. Agrega algunos caminos extra.
5. Rellena de árboles todo lo caminable que no se alcance desde el inicio, así no quedan huecos aislados.

## Pruebas realizadas

Godot 4.4.1 en modo sin interfaz, 300 semillas:

- 0 fallas: el inicio es caminable y todos los campamentos son alcanzables (A* de 4 direcciones).
- Unos 12 ms por mapa.
- Misma semilla = mismo mapa; semilla distinta = mapa distinto; sin semilla = mapa nuevo cada vez.
- `IsoMap.load_data` (con el parche) carga y recarga sin acumular nodos.

Para repetir la prueba:
```
godot --headless --path . --script res://tests/test_map_generator.gd
```

**No probado:** el dibujo del mapa generado en el juego real (ni el aspecto de la niebla con él), la integración con jugador, monstruos y
guardado, ni el comportamiento con la versión exacta de Godot del proyecto (probado en 4.4.1).
