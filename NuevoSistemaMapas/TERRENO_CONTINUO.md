# Terreno continuo sin cuadrícula (TALDUAO)

> Documento de referencia preparado por otra conversación de Claude que no tiene acceso al repo
> completo: solo vio `iso_map.gd`, `actor.gd`, `enemy.gd`, `exploration.gd`, `fog_of_war.gd` y las
> tres texturas. Verificá todo contra el código actual antes de aplicarlo.
> **No se probó renderizado** (no había GPU disponible): la lógica es simple, pero la primera
> ejecución puede necesitar ajustes. Si el Depurador marca un error de shader, revisar primero eso.

## Problema

El mapa se ve como un tablero de ajedrez. Causa, en `IsoMap._build_visuals`:

```gdscript
var ground := Color("4a7a3a") if (x + y) % 2 == 0 else Color("457336")
if tile == ",":
	ground = Color("8a6d45") if (x + y) % 2 == 0 else Color("836740")
_add_box(Vector3(1, 0.2, 1), center + Vector3(0, -0.1, 0), ground)
```

Cada casilla es un cubo de 1×1 con un color plano, y los colores se alternan por paridad. Además
hay 6.400 cubos solo para el suelo.

## Solución

Reemplazar los cubos de suelo por **un único plano** del tamaño del mapa, con un shader que:

1. Lee un **mapa de tierra** (una textura de 1 píxel por casilla: 0 = pasto, 1 = tierra) generado a
   partir de las mismas `rows` del mapa.
2. Mezcla tres texturas según ese valor: `Pasto`, `TierraPasto` (transición) y `Tierra`.
3. Hace irregulares los bordes con ruido, y rompe la repetición de las texturas.

Resultado: una superficie continua, sin casillas visibles. Funciona igual con mapas fijos y con los
generados por `MapGenerator`, porque todo sale de `_rows`.

Beneficios extra: se eliminan 6.400 instancias de cubos del suelo, y el suelo ya no necesita
proyectar sombra.

## Archivos

| Archivo | Ubicación sugerida |
|---|---|
| `terrain.gdshader` | `assets/shaders/terrain.gdshader` |
| `Pasto.png`, `TierraPasto.png`, `Tierra.png` | `assets/terrain/` |

Si se usan otras rutas, ajustar los `preload` del código de abajo.

## Pasos

### 1. Importar las texturas con mipmaps
Seleccionar los 3 PNG, pestaña **Importar → Mipmaps → Generate: activado → Reimportar**. Sin
mipmaps el suelo parpadea (aliasing) cuando está lejos de la cámara. Las texturas deben ser
**seamless** (que sus bordes encajen entre sí); si se ven costuras o repeticiones muy marcadas, es
probable que no lo sean.

### 2. Quitar el tablero de `_build_visuals`
Borrar las 4 líneas de arriba (el `ground`, su variante de tierra y el `_add_box` del suelo). El `match tile`
(muros, rocas, árboles) queda igual. Antes de `_flush_batches()` agregar la llamada:

```gdscript
	_build_ground()
	_flush_batches()
```

### 3. Agregar el suelo continuo
```gdscript
const TERRAIN_SHADER := preload("res://assets/shaders/terrain.gdshader")
const GRASS_TEX := preload("res://assets/terrain/Pasto.png")
const MIX_TEX := preload("res://assets/terrain/TierraPasto.png")
const DIRT_TEX := preload("res://assets/terrain/Tierra.png")


func _build_ground() -> void:
	var img := Image.create(size.x, size.y, false, Image.FORMAT_R8)
	for y in size.y:
		for x in size.x:
			img.set_pixel(x, y, Color(1.0 if _rows[y][x] == "," else 0.0, 0, 0))
	var mat := ShaderMaterial.new()
	mat.shader = TERRAIN_SHADER
	mat.set_shader_parameter("splat_tex", ImageTexture.create_from_image(img))
	mat.set_shader_parameter("grass_tex", GRASS_TEX)
	mat.set_shader_parameter("mix_tex", MIX_TEX)
	mat.set_shader_parameter("dirt_tex", DIRT_TEX)
	mat.set_shader_parameter("map_size", Vector2(size))
	var plane := PlaneMesh.new()
	plane.size = Vector2(size)
	var node := MeshInstance3D.new()
	node.mesh = plane
	node.material_override = mat
	node.position = Vector3(size.x / 2.0, 0.0, size.y / 2.0)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	_visual_nodes.append(node)  # solo si ya se aplicó el cambio para regenerar el mapa
```

Notas del código:
- El plano queda en `y = 0`, que era la altura de la cara superior de los cubos viejos (`center.y - 0.1 + 0.1`).
- Las casillas con árbol, roca o muro cuentan como pasto (valor 0), igual que antes.
- `Image.create` funciona en todo Godot 4 (en 4.3 o superior hay también `Image.create_empty`).
- Si se aplicó el cambio de regenerar mapas (`MAPA_PROCEDURAL.md`), `_visual_nodes.append(node)` hace que el suelo se borre al cargar un mapa nuevo. Si no, quitar esa línea.

## Cómo funciona el shader (`terrain.gdshader`)

### Parámetros (`uniform`)

| Parámetro | Defecto | Qué hace |
|---|---|---|
| `grass_tex`, `mix_tex`, `dirt_tex` | (texturas) | Pasto, TierraPasto y Tierra. Con `repeat_enable` (se repiten) y filtro con mipmaps. |
| `splat_tex` | (generada por código) | 1 píxel por casilla, canal R: 0 = pasto, 1 = tierra. Con filtro lineal, así los valores se mezclan suavemente entre casillas vecinas. |
| `map_size` | 80×80 | Tamaño del mapa en casillas. Convierte la posición del mundo a coordenadas de `splat_tex`. |
| `tile_size` | 4.0 | Unidades de mundo que ocupa una repetición de textura. Más alto = textura más grande y menos detalle. |
| `edge_noise` | 0.45 | Cuánto se deforman los bordes de los caminos. 0 = bordes parejos siguiendo la grilla. |
| `tint_strength` | 0.10 | Variación suave de brillo a gran escala. 0 = sin variación. |

### Coordenadas
El shader usa la **posición en el mundo** (`world_pos`, calculada en `vertex()`), no las UV del plano.
Una casilla `(x, y)` ocupa el mundo `[x, x+1) × [y, y+1)` (`cell_to_world` devuelve el centro,
`+0.5`), así que `wp / map_size` apunta al píxel correcto de `splat_tex`. Es la misma convención que usa
`fog_of_war.gd` con su textura de exploración.

### Funciones de ruido
- `hash21` y `vnoise`: ruido de valores 2D, procedural (no usa ninguna textura).
- `fbm`: suma de 3 octavas de `vnoise`; devuelve valores de 0 a 1 alrededor de 0,5. Se usa con tres frecuencias distintas: `wp * 1.3` (bordes), `wp * 0.15` (mezcla anti-repetición) y `wp * 0.07` (variación de brillo).

### `sample_varied` (anti-repetición)
Una textura repetida a intervalos regulares se nota. Esta función toma **dos muestras** de la misma textura: la
normal y otra rotada (~45°) y a otra escala (×0,73), y las mezcla con un ruido de baja frecuencia
(`variation`). Así el patrón de repetición queda tapado. Cuesta el doble de lecturas de textura, que
sobra para un plano de suelo.

### `fragment()` paso a paso
1. `uv = wp / tile_size` y `variation = smoothstep(0.35, 0.65, fbm(wp * 0.15))`.
2. `dirt` = valor de `splat_tex` en esa posición (0 pasto, 1 tierra). Con filtro lineal, entre una
   casilla de pasto y una de tierra el valor baja de forma gradual.
3. A `dirt` se le suma ruido (`edge_noise`), para que el borde no siga la grilla, y se aplica
   `smoothstep(0.25, 0.75, ...)` para dar contraste: el centro de un camino llega a tierra pura.
4. Se muestrean las tres texturas con `sample_varied`.
5. Mezcla de dos tramos: `dirt` de 0 a 0,5 pasa de **Pasto** a **TierraPasto**; de 0,5 a 1 pasa de
   **TierraPasto** a **Tierra**. Así la textura de transición queda justo en la franja entre los dos terrenos.
6. `ALBEDO = col * tint` (variación de brillo) y `ROUGHNESS = 1.0`. Con `render_mode diffuse_lambert, specular_disabled`
   el suelo no tiene brillo especular, solo luz difusa.

## Cómo ajustar el aspecto

| Quiero... | Cambiar |
|---|---|
| Texturas más grandes o chicas | `tile_size` |
| Caminos con bordes más prolijos | `edge_noise` más bajo (0,2) |
| Caminos con bordes más orgánicos | `edge_noise` más alto (0,6) |
| Más contraste entre pasto y tierra | estrechar el `smoothstep(0.25, 0.75, ...)` (por ejemplo 0.4 a 0.6) |
| Sin variaciones de brillo | `tint_strength = 0.0` |
| Caminos más anchos o angostos | se define en el mapa (generador o JSON), no en el shader |

Los uniforms se pueden cambiar en el código con `mat.set_shader_parameter("tile_size", 6.0)`.

## Relación con otros cambios pendientes

- **Regenerar mapas** (`MAPA_PROCEDURAL.md`): el suelo se reconstruye en cada `load_data` porque sale de
  `_rows`. Requiere registrar el nodo en `_visual_nodes` para borrarlo al cambiar de mapa.
- **Optimización** (`OPTIMIZACION.md`): el punto 11 (quitar sombras al suelo) queda resuelto, porque el
  plano ya no proyecta sombra. Los cubos de suelo desaparecen del `MultiMesh`, así que el suelo deja de
  contar en los draw calls y las instancias.
- **Niebla de guerra:** no cambia. La niebla reconstruye la posición del mundo a partir de la profundidad y
  funciona igual sobre un plano.

## Qué no se verificó

- El resultado visual real (colores, escala de las texturas, calidad de la transición). Requiere
  probarlo en el juego y ajustar `tile_size`, `edge_noise` y el contraste.
- La compilación del shader en la versión exacta de Godot del proyecto. Se escribió con la sintaxis de Godot 4.
- Que las tres texturas sean seamless.
