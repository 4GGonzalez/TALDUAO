# Diseño del mapa procedural de TalduAO (documento maestro)

> Documento de referencia preparado en una conversación aparte, que **no tuvo acceso al código completo
> del juego** (solo vio `actor.gd`, `enemy.gd`, `iso_map.gd`, `exploration.gd`, `fog_of_war.gd`, el
> boceto del mapa y la lista de archivos del repo). **Verificá todo contra el código actual antes de aplicar.**
> Las decisiones de diseño son del dueño del proyecto; las propuestas técnicas son sugerencias.
>
> Complementa (y en lo que choque, **prevalece sobre**) los documentos de `NuevoSistemaMapas/`:
> `MAPA_PROCEDURAL.md`, `OPTIMIZACION.md` y `TERRENO_CONTINUO.md`.

## 1. Estado

| Parte | Estado |
|---|---|
| `map_generator.gd` (terreno, inicio, campamentos, caminos, zona por distancia) | **Hecho y probado** (adjunto) |
| `IsoMap.load_data`, semilla por partida, exploración atada a semilla, niebla sin capas duplicadas | Descrito en `MAPA_PROCEDURAL.md`; probado aparte |
| Suelo continuo moteado (`terrain.gdshader`) | Hecho; ver `TERRENO_CONTINUO.md` |
| Profundidad por camino, inicio y boss final en esquinas opuestas | **Pendiente** (sección 4) |
| Puerta de troncos como único paso al boss final | **Pendiente** (sección 7) |
| Enemigos procedurales por profundidad y 2 jefes intermedios | **Pendiente** (secciones 5 y 6) |
| Mecánica de la puerta en el juego (desbloqueo, disparador, guardado) | **Pendiente** (sección 8) |
| Pueblo, cofres, santuarios generados por semilla | Pendiente, sin diseño detallado |

**El `map_generator.gd` adjunto es la primera etapa: no implementa todavía nada de las secciones 4 a 8.**

## 2. Generador actual (`scripts/map/map_generator.gd`)

```gdscript
var data := MapGenerator.new().generate()        # semilla nueva cada vez (nunca 0)
var data := MapGenerator.new().generate(12345)   # misma semilla = mismo mapa
```

Devuelve un `Dictionary`: `name`, `seed`, `rows` (80 strings de 80 caracteres: `#` muro, `T` árbol,
`R` roca, `.` pasto, `,` tierra), `player_spawn [x,y]`, `safe_zone [x,y,w,h]`, `camps [{x,y,zone}]`.
Una casilla = 1 unidad de mundo; el centro de la casilla `(x,y)` es `(x+0.5, y+0.5)`.

Valores recomendados (probados): `camp_count = 24`, `camp_min_gap = 10.0` → siempre 24 campamentos en
100 de 100 semillas, ~8 ms por mapa. (Los defaults del archivo adjunto ya son esos.)

Pruebas (Godot en modo sin interfaz): `tests/test_map_generator.gd`, 300 semillas, 0 fallas (inicio y
campamentos alcanzables, misma semilla = mismo mapa, semillas distintas = mapas distintos).
Con 24 campamentos y sus caminos, el bosque queda en ~44% de árboles (con 14 era ~49%); para un bosque
más denso bajar `forest_threshold` (por ejemplo a −0,05).

## 3. Reglas generales de diseño (decididas)

- **Cada partida nueva usa una semilla nueva.** Se guarda la semilla; al continuar se regenera el mismo mapa.
- **El Excel (`balance.xlsx`) sigue definiendo** monstruos, niveles y respawn. **La semilla decide las
  posiciones** y qué monstruo de la tabla va en cada campamento.
- **Aleatoriedad separada por sistema.** Terreno, enemigos y cofres usan flujos aleatorios independientes
  (`RandomNumberGenerator` propios, sembrados con `semilla` + una constante distinta por sistema). Así,
  agregar o cambiar un sistema **no altera** el mapa que sale de una semilla ya guardada.
- Si cambian parámetros o algoritmo del generador, una semilla vieja da otro mapa. Definir los valores
  finales **antes** de que existan partidas guardadas, o guardar junto con la semilla un identificador de las reglas con que se generó el mapa.

## 4. Estructura del mapa y profundidad

Basado en el boceto del primer mapa (inicio arriba a la derecha, boss final abajo a la izquierda):

- **Inicio y boss final en esquinas opuestas.** (Hoy el inicio se elige cerca de un borde al azar.)
- **Camino principal** serpenteante entre ambos; el resto de los campamentos cuelga de él en **ramas**.
- **Profundidad** de un punto = distancia **recorrida por los caminos** desde el inicio (búsqueda en
  anchura sobre casillas caminables), normalizada de 0 (inicio) a 1 (boss final). **No** es distancia
  en línea recta: por eso una rama lejana en el mapa pero corta en recorrido es más fácil.
- Cada campamento guarda su `depth` (0 a 1). El campo `zone` actual (distancia recta, 5 zonas) se
  reemplaza o complementa con `depth`.

## 5. Niveles y enemigos hostiles (decididos)

Primer mapa: niveles **1 a 10**. Zonas del boceto, con los ajustes pedidos (centro 5-6 → **6-7**; ramas 4-7 → **4-6**):

| Zona | Niveles |
|---|---|
| Inicio y alrededores | 1 |
| Primeros tramos del camino | 1-2, 2-3, 3-4 |
| Ramas laterales | **4-6** |
| Centro del mapa (donde está la puerta) | **6-7** |
| Detrás de la puerta | 6-8, 8-9 |
| Boss final | 9-10 |

Propuesta de curva (sujeta a ajuste con el Excel): **dos tramos con la puerta en el medio**, con
`d_puerta` ≈ 0,5 (profundidad de la puerta):

- Antes de la puerta: `nivel = 1 + 5.5 × (d / d_puerta)` (llega a 6,5 en la puerta).
- Detrás de la puerta: `nivel = 6.5 + 3.5 × ((d − d_puerta) / (1 − d_puerta))` (llega a 10 en el boss).
- Cada enemigo suma o resta 1 al azar; el resultado se limita a 1–10.

Otras reglas:
- Cerca del inicio: pocos enemigos débiles. Más adentro: más enemigos por campamento y, desde cierta
  profundidad, variantes de más tier (élite). *(En el boceto los puntos pasan de verde a rojo; se asume
  que indican el tier: confirmar.)*
- **Zona segura sin hostiles** alrededor del inicio (y del pueblo, si hay).
- El Excel define qué monstruos existen y su rango de nivel/tier; el generador elige según profundidad y semilla.
- Decisión pendiente: si la dificultad sube solo por nivel, solo por tier, o por ambos.

## 6. Jefes intermedios (decididos)

- Son **2**, ubicados **al azar según la semilla**, en la parte intermedia del mapa: después del inicio y
  **antes de la puerta** (el boss final queda detrás).
- Ventana de profundidad propuesta: desde ≈ 0,30 hasta justo antes de la puerta. Si hay menos de 2
  campamentos válidos, ensanchar la ventana.
- No pueden estar en el mismo campamento ni pegados (distancia mínima entre ellos). Pueden estar en
  ramas laterales (el jugador debe explorar para encontrarlos).
- **Atención:** deben estar **antes de la puerta**; si estuvieran detrás, el jugador nunca llegaría a ellos.
- Nivel del jefe: el de su campamento +1 o +2, con tier de jefe (ajustar con el Excel).
- Marca propia `jefe_intermedio` e **identificador estable** derivado de la semilla (el jefe de un
  campamento es el mismo al cargar la partida).
- **Reaparecen normalmente** (respawn como cualquier otro enemigo).

## 7. Boss final y puerta de troncos (decididos)

- El boss final solo es accesible por **un único camino, bloqueado por una puerta de madera**. Los
  árboles sellan el resto del perímetro. El bloqueo cubre desde la zona central (6-7) hacia el boss.
- **Puerta en el camino principal**, a profundidad ≈ 0,5, en un corredor de 1 casilla con árboles a ambos lados.
- La parte "de atrás" (profundidad mayor que la puerta) se conecta con la de adelante **solo** por la
  casilla de la puerta. Los caminos extra (`extra_links`) del generador solo pueden unir cosas **del
  mismo lado**; si no, serían un atajo que esquiva la puerta.
- **Verificación obligatoria** (en las 300 semillas del test): con la puerta **cerrada** el boss final
  es inalcanzable desde el inicio; con la puerta **abierta**, alcanzable.
- **Cuidado:** hoy `_remove_unreachable` rellena de árboles todo lo no alcanzable desde el inicio. Con
  la puerta cerrada eso **borraría la parte de atrás**. Calcular la accesibilidad **como si la puerta
  estuviera abierta**.
- Datos que el generador debe devolver: `door: {x, y, axis}` (eje del camino en ese punto), los 2
  campamentos de jefe intermedio, y la posición del boss final.

### Asset de la puerta
- Archivo: `assets/models/puertadeTroncos.glb` (también `.blend`; el `.blend1` es respaldo de Blender, conviene
  ignorarlo con `*.blend1` en `.gitignore`).
- Tamaño: **1,0 (X) × 0,82 (Y) × 0,33 (Z)** unidades: el ancho es justo una casilla. Si queda baja frente al
  personaje, escalar solo en altura.
- Pivote: centro de la base (`y = 0`).
- Orientación: el marco se extiende en X y es fino en Z. Para un camino que corre en el eje Z se coloca
  tal cual; para uno que corre en X, girar 90° sobre Y (según `door.axis`).
- Animación: `Animation`, 0,83 s, 20 fotogramas; gira las dos hojas ~100° sobre su eje vertical (apertura).
  Verificar en Godot que el primer fotograma se vea cerrada.

## 8. Mecánica de la puerta (decidida)

1. **Desbloqueo:** cuando los 2 jefes intermedios murieron **al menos una vez** (no hace falta que estén
   muertos a la vez). Se registra por identificador y se guarda. **No se cierra** si los jefes reaparecen.
2. **Disparador:** con la puerta desbloqueada, cuando el jugador está a **5 casillas o menos** (radio de 5,
   medido desde el **centro de la puerta**), se reproduce la animación de apertura.
3. **No** se abre al morir el segundo jefe: solo se desbloquea. Si el jugador no está cerca, sigue cerrada
   hasta que se acerque.
4. Al terminar la animación se **libera la casilla** en `IsoMap` y se actualiza el A\*. `IsoMap` ya tiene
   un bloqueo en tiempo de ejecución; hace falta la operación inversa (`unblock_cell` o similar). Verificar
   nombres reales en el código.
5. Si el jugador se acerca antes de desbloquearla: no se abre; mostrar "Sellada (n/2)".
6. **Guardado:** qué jefes murieron alguna vez y si la puerta está abierta, junto con la semilla. Al cargar
   con la puerta ya abierta, aparece abierta **sin** repetir la animación.

## 9. Semilla, exploración y niebla (obligatorio con mapas aleatorios)

Detalle y código en `MAPA_PROCEDURAL.md`, sección "Niebla de guerra y exploración". Resumen:
- `Exploration.setup(map.size, data.seed)` y guardar `"semilla"` en el archivo; `load_file` rechaza archivos de otra semilla.
- `FogOfWar.setup` debe quitar la capa anterior (cuelga de la cámara) para no apilar capas al cambiar de mapa.

## 10. Orden de implementación sugerido

1. Integrar el generador y `IsoMap.load_data`; semilla por partida; exploración y niebla (sección 9).
2. Estructura con profundidad (sección 4): esquinas opuestas, camino principal, ramas, 24 campamentos.
3. Puerta como paso único y su verificación en el test (sección 7), sin enemigos nuevos todavía.
4. Enemigos por profundidad y los 2 jefes intermedios (secciones 5 y 6), conectados al Excel.
5. Mecánica de la puerta en el juego (sección 8) con el asset.
6. Pueblo, cofres y santuarios.

Después de cada etapa: correr `tests/test_map_generator.gd` (ampliarlo con cada regla nueva) y probar el juego.

## 11. Preguntas abiertas

- Rango de niveles exacto del primer mapa (aquí: 1 a 10) y niveles esperados del jugador en cada zona.
- ¿Subida de dificultad por nivel, por tier o por ambos? ¿Los colores del boceto son los tiers?
- Columnas del Excel que el generador debe leer (tipos, rangos, respawn).
- Diseño de pueblo, cofres y santuarios generados por semilla.
- Altura de la puerta frente al personaje.

## 12. No verificado

- Nada de las secciones 4 a 8 se implementó ni probó.
- No se probó el generador dentro del juego real, ni la integración con jugador, monstruos y guardado.
- Las pruebas se hicieron en un proyecto de prueba aparte, no en el proyecto real.
