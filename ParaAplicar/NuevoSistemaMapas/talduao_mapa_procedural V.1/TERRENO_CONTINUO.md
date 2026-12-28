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

1. Lee un **mapa de tierra** (textura de 1 píxel por casilla: 0 = pasto, 1 = tierra) generado a
   partir de las mismas `rows` del mapa.
2. Interpola ese mapa con filtro lineal: cada punto del suelo recibe un valor que mezcla las 4
   casillas vecinas (es el equivalente a una **grilla dual**). El límite pasto/tierra es el valor 0,5.
3. Mueve el umbral con un ruido fino, para que cerca del límite queden **motas** sueltas de tierra
   en el pasto y de pasto en la tierra (el aspecto del boceto de Paint), y con un ruido más lento
   para que el borde ondule.
4. Dibuja `Pasto` o `Tierra` según ese resultado, tiñendo apenas la franja del límite con `Tierra_Pasto`.

**No hacen falta piezas de transición dibujadas** (borde, esquina exterior, esquina interior): el
mismo cálculo resuelve bordes rectos, esquinas de los dos tipos, caminos de 1 casilla y manchas
redondas. Funciona igual con mapas fijos y con los de `MapGenerator`, porque todo sale de `_rows`.

Beneficios extra: se eliminan 6.400 instancias de cubos del suelo, y el suelo ya no proyecta sombra.

**Limitación:** dos casillas de tierra que se tocan solo en diagonal se ven como dos manchas
separadas (el punto de contacto vale 0,5). Los caminos de `MapGenerator` se mueven en 4 direcciones,
así que no pasa con ellos; sí podría pasar en un mapa dibujado a mano.

## Archivos

| Archivo | Ubicación sugerida |
|---|---|
| `terrain.gdshader` | `assets/shaders/terrain.gdshader` |
| `Pasto.png`, `Tierra.png`, `TierraPasto.png` (el verde con manchas marrones original) | `assets/terrain/` |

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
| `grass_tex`, `dirt_tex` | (texturas) | Pasto y Tierra. Con `repeat_enable` y filtro con mipmaps. |
| `mix_tex` | (textura) | `TierraPasto`: solo tiñe la franja del límite. |
| `splat_tex` | (generada por código) | 1 píxel por casilla, canal R: 0 = pasto, 1 = tierra. Filtro lineal. |
| `map_size` | 80×80 | Tamaño del mapa en casillas. Convierte la posición del mundo a coordenadas de `splat_tex`. |
| `tile_size` | 4.0 | Unidades de mundo por repetición de textura. Más alto = textura más grande. |
| `edge_wobble` | 0.35 | Cuánto ondula el borde. 0 = parejo. |
| `speckle_spread` | 0.75 | Ancho de la franja moteada. 0 = borde limpio, sin motas. |
| `speckle_contrast` | 2.2 | Dureza de las motas. Más alto = motas más sueltas y definidas. |
| `edge_tint` | 0.35 | Cuánto se tiñe el borde con `mix_tex`. 0 = nada. |
| `tint_strength` | 0.10 | Variación suave de brillo a gran escala. 0 = sin variación. |

### Coordenadas
El shader usa la **posición en el mundo** (`world_pos`, calculada en `vertex()`), no las UV del plano.
Una casilla `(x, y)` ocupa el mundo `[x, x+1) × [y, y+1)` (`cell_to_world` devuelve el centro,
`+0.5`), así que `wp / map_size` apunta al píxel correcto de `splat_tex`, y los centros de los píxeles
coinciden con los centros de las casillas. Es la misma convención que usa `fog_of_war.gd`.

### Funciones auxiliares
- `hash21`, `vnoise`, `fbm`: ruido procedural 2D (no usa texturas). `fbm` suma 3 octavas y da valores de 0 a 1 alrededor de 0,5.
- `sample_varied`: toma dos muestras de la misma textura (la segunda rotada ~45° y a otra escala) y las mezcla con ruido lento, para que no se note la repetición.

### `fragment()` paso a paso
1. `field` = valor de `splat_tex` en el punto. Con filtro lineal es la mezcla de las 4 casillas vecinas: 1 en el centro de una casilla de tierra, 0 en el de una de pasto, y 0,5 justo en el borde entre ambas.
2. `t = field + ruido lento * edge_wobble`: el límite (t = 0,5) ondula en vez de seguir la grilla.
3. Moteado: `n` es un ruido fino (dos frecuencias). El umbral deja de ser 0,5 y pasa a ser `0.5 + (n - 0.5) * speckle_spread`. Lejos del límite, `t` supera siempre al umbral (tierra) o nunca lo alcanza (pasto). Cerca del límite depende del ruido: eso produce las motas.
4. `mask` = 1 donde hay tierra, 0 donde hay pasto (con 0,02 de suavizado para evitar dientes de sierra). `col = mix(pasto, tierra, mask)`.
5. En la franja alrededor de `t = 0,5` se mezcla `edge_tint` de `mix_tex` (TierraPasto).
6. `ALBEDO = col * variación de brillo` y `ROUGHNESS = 1.0`. Con `diffuse_lambert, specular_disabled` el suelo no tiene brillo especular.

Por qué funciona como grilla dual: al interpolar las 4 casillas vecinas, un borde entre dos casillas
queda recto, una casilla de tierra aislada con 3 vecinas de pasto da una esquina redondeada, y una
de pasto rodeada de tierra da una esquina interior. Son las mismas 16 combinaciones de una grilla
dual, sin dibujar ninguna.

## Cómo ajustar el aspecto

| Quiero... | Cambiar |
|---|---|
| Texturas más grandes o chicas | `tile_size` |
| Borde con más motas (más "sucio") | `speckle_spread` más alto (1.0) |
| Borde más limpio | `speckle_spread` más bajo (0.3); 0 = sin motas |
| Motas más finas y numerosas | subir las frecuencias `11.0` y `27.0` del ruido `n` |
| Borde más ondulado | `edge_wobble` más alto |
| Sin tinte de transición | `edge_tint = 0.0` |
| Sin variaciones de brillo | `tint_strength = 0.0` |
| Caminos más anchos o angostos | se define en el mapa (generador o JSON), no en el shader |

Los uniforms se pueden cambiar desde código: `mat.set_shader_parameter("speckle_spread", 1.0)`.

## Relación con otros cambios pendientes

- **Regenerar mapas** (`MAPA_PROCEDURAL.md`): el suelo se reconstruye en cada `load_data` porque sale de
  `_rows`. Requiere registrar el nodo en `_visual_nodes` para borrarlo al cambiar de mapa.
- **Optimización** (`OPTIMIZACION.md`): el punto 11 (quitar sombras al suelo) queda resuelto, porque el
  plano ya no proyecta sombra. Los cubos de suelo desaparecen del `MultiMesh`, así que el suelo deja de
  contar en los draw calls y las instancias.
- **Niebla de guerra:** no cambia. La niebla reconstruye la posición del mundo a partir de la profundidad y
  funciona igual sobre un plano.

## Qué se verificó y qué no

- Verificado: una réplica en Python del mismo algoritmo, con las tres texturas reales, dio bordes moteados, esquinas, camino de 1 casilla y manchas redondas como en el boceto (`terreno_preview.png`).
- No verificado: el resultado en el juego real (cámara isométrica, iluminación y zoom pueden cambiar el aspecto). Ajustar `tile_size`, `speckle_spread` y `edge_wobble`.
- La compilación del shader en la versión exacta de Godot del proyecto. Se escribió con la sintaxis de Godot 4.
- Que las tres texturas sean seamless.
