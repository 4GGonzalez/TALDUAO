# TalduAO: Roadmap

Juego de rol de acción isométrico (estilo Diablo y Warcraft III). Cliente en Godot 4, servidor en Python.
Marcas: [x] hecho, [ ] pendiente. Editalo libremente.

## Decisiones actuales
- Gráficos 3D con cámara isométrica ortográfica (permite usar modelos y animaciones sin dibujar sprites).
- La lógica usa una cuadrícula en el plano (1 casilla = 1 unidad), para repetirla en el servidor.
- El jugador envía órdenes (mover, atacar) en lugar de cambiar el estado directamente.

## Etapa 1: Base jugable (v0.1)
- [x] Mapa isométrico cargado desde JSON
- [x] Personaje: mover con clic, rodear obstáculos
- [x] Dos enemigos (Goblin y Bruto) que persiguen y atacan
- [x] Stats base, daño, armadura, críticos
- [x] Ataque básico y una habilidad (Golpe poderoso)

## Etapa 1.1: Controles (v0.2)
- [x] Mover con W, A, S, D (arriba, izquierda, abajo, derecha en pantalla)
- [x] Clic: no mueve; ataca solo si se hace sobre un objetivo
- [ ] Clic sobre un NPC (vendedores y otros): interactuar
- [x] Barra espaciadora: atacar
- [x] Ataque libre con barra espaciadora: se puede golpear sin un objetivo en rango (el golpe al aire no hace daño)

## Etapa 2: Combate y progresión
- [x] Experiencia y niveles (v0.3)
- [x] Ventana de personaje (v0.3; los puntos de atributo se quitaron en v0.4)
- [ ] Barra de habilidades (1 a 4), más habilidades, árbol de habilidades
- [ ] Efectos temporales (buffs, debuffs)
- [x] Reaparición de enemigos (v0.3)

## Ajustes (v0.4)
- [x] Los enemigos reaparecen siempre, esté o no el jugador cerca de su zona de origen

## Subida de nivel (v0.4)
Reemplazó lo hecho en v0.3: se quitaron los puntos de atributo y el +8 % de daño por nivel.
Sin puntos de atributo: el crecimiento es fijo por clase y lineal. La curva de XP es polinomial, no exponencial.

### Curva de XP
XP para pasar del nivel L al siguiente: round(30 × L^1.6)

| Nivel | XP para subir | XP acumulada al llegar |
|---|---|---|
| 1 | 30 | 0 |
| 3 | 174 | 121 |
| 5 | 394 | 571 |
| 10 | 1.194 | 4.012 |
| 15 | 2.285 | 12.059 |
| 20 | 3.621 | 26.063 |

### Cómo se gana XP
- [x] XP del monstruo = XP propia × 1,6^(nivel − 1) (v1.0; el 1,6 se cambia en la hoja Reglas). El multiplicador por tier se quitó. El tier queda solo como dato informativo
- [x] Goblin: nivel 1, XP propia 12
- [x] Bruto: nivel 3, XP propia 70 (con el reductor de nivel da 134 a un jugador de nivel 1)
- [x] La XP se reduce según la diferencia de nivel en ambos sentidos; solo con el mismo nivel se recibe el 100 %
- [x] Ajuste por diferencia de nivel (xpLevelDiff), según la tabla:

| Niveles de ventaja | 0 | 1 | 2 | 3 | 4 | 5 | 6 o más |
|---|---|---|---|---|---|---|---|
| Jugador por delante | 100% | 75% | 50% | 25% | 15% | 10% | 0% |
| Monstruo por delante | 100% | 90% | 75% | 50% | 25% | 25% | 25% |

- [ ] En grupo: la XP se divide en partes iguales entre los compañeros vivos, en el mismo mapa y a menos de 40 casillas; cada uno la ajusta por su propia diferencia de nivel

### Al subir de nivel
- [x] Puede subir varios niveles a la vez si la XP alcanza
- [x] Recupera toda la vida y el maná

### Qué sube por nivel

| Clase | Vida | Maná | Golpe mínimo y máximo | Crítico | Evasión |
|---|---|---|---|---|---|
| Guerrero | +5 | +3 | +2 | - | - |
| Mago | +8 | +7 | +2 | - | - |
| Arquero | +3,5 | +4 | +2 | +0,3 | +0,15 |

Aplicado solo el guerrero. Mago y arquero quedan pendientes, igual que la evasión.

- [x] Velocidad, defensa, bloqueo y velocidad de ataque no suben con el nivel

### Muerte
- [x] Se pierde el 5 % de la XP necesaria para el nivel actual (nunca se baja de nivel)
- [ ] En PvP no se pierde nada y el ganador no recibe XP

### Guardado
- [ ] Nivel y XP se guardan en servidor.db: enseguida al subir de nivel y cada 15 s

## Velocidad de movimiento (sin aplicar)
Cálculo: velocidad base 3 + bono de clase + equipo. No sube con el nivel.

| Clase | Base | Bono | Sin equipo |
|---|---|---|---|
| Guerrero | 3 | +0,15 | 3,15 |
| Mago | 3 | +0 | 3,0 |
| Arquero | 3 | +0,20 | 3,2 |

- [ ] Aplicar el cálculo al guerrero (hoy usa 4,0)
- [ ] Sumar el bono de equipo (etapa 4)
- [ ] Mago y arquero (cuando existan las clases)

## Monstruos y zona segura (v0.5)
- [x] Monstruos al azar por el mapa, de distintos niveles (más fuertes cuanto más lejos de la zona segura)
- [x] La partida empieza en una zona segura: no se recibe daño y los monstruos no te atacan adentro (v0.6: sin color, la zona es invisible)
- [x] Segunda zona segura en el centro (pueblo, v0.6). Casas a futuro

## Mapa de campamentos y combate (v0.6)
Boceto de referencia: `docs/boceto_mapa.png`.
- [x] Mapa 80x80 con 24 campamentos de 3 a 4 monstruos y 3 jefes, caminos de tierra y bosque denso
- [x] Inicio en la esquina oeste (zona segura). Pueblo seguro en el centro
- [x] 3 jefes en las otras esquinas: Jefe 1 (norte), Jefe 2 (sur) y Jefe Final (este). Reaparecen a los 120 s
- [x] Nivel de los monstruos según la distancia al inicio
- [x] El ataque (espacio, golpe poderoso) se hace hacia la dirección del mouse
- [x] No se puede atravesar a los enemigos (ni ellos a vos ni entre sí)
- [ ] Props de campamento (carpas, banderas, fogata), agua, puentes y ruinas del boceto
- [ ] Generador de mapas: `tools/generar_mapa.py` (edita las posiciones y regenera)

## Balance desde Excel (v0.7)
- [x] `balance.xlsx` con hojas Monstruos, Campamentos, Zonas, Cofres y Reglas (y una hoja LEEME)
- [x] `tools/actualizar_datos.bat` convierte el Excel a `data/balance/*.json` y rehace el terreno
- [x] El juego toma de ahí: stats y niveles de monstruos, qué monstruos nacen en cada campamento y jefe, tiempos de respawn, zonas seguras, cofres y reglas de XP
- [ ] Mago y arquero, velocidad por clase y reglas de aggro: pasarlos al Excel cuando se apliquen
- [ ] Recargar datos sin reiniciar el juego (a futuro)
- [ ] El servidor Python leerá los mismos archivos de `data/balance`

## Cofres (v0.7)
- [x] Cofre 3D `assets/models/cofre.glb` (modelo y animación hechos en Blender)
- [x] Hoja Cofres del Excel: posición y rotación. Ocupan una casilla y bloquean el paso
- [x] Clic sobre un cofre cercano (hasta 2,2 casillas): se abre una sola vez
- [ ] Botín dentro del cofre (con el sistema de ítems, etapa 4)
- [ ] Cofres que se vuelvan a cerrar o reaparezcan

## Regeneración y pociones (v0.8)
- [x] Regeneración de vida (v1.0: 8 % de la vida máxima cada 20 s, solo el jugador, desde la hoja Reglas; reemplazó la regeneración por segundo)
- [x] Poción de vida (tecla Q) y poción de maná (tecla E): cantidad que recuperan, enfriamiento y tecla en la hoja Pociones
- [x] Empezás con pociones y los cofres dan más (columna contenido de la hoja Cofres)
- [x] Estadísticas del personaje en el Excel (hoja Personajes)
- [x] Cofres apoyados sobre el terreno (el juego los baja o sube solo, sin tocar Blender)
- [ ] Pociones que caen de los monstruos y se compran al vendedor (etapas 4 y 6)
- [ ] Barra de pociones con 4 casillas (hoy son dos)
- [ ] Hoja Personajes: agregar mago y arquero cuando existan

## Cofres: ajustes (v0.9)
- [x] El piso interior del cofre se ve (el modelo se levanta 5 cm del terreno)
- [x] Sin aviso "Cofre abierto": lo obtenido se muestra abajo a la izquierda, con letra chica, y se desvanece

## Aggro: regla anotada (sin aplicar)
### Aggro de los monstruos en dos fases
- [ ] Primero el aggro es de radio corto, como si el monstruo estuviera dormido
- [ ] Cuando se despierta queda alerta y el aggro es más amplio
- [ ] Se despierta cuando el jugador entra en el radio de aggro corto del monstruo dormido o despistado
- [ ] Por definir: si vuelve a dormirse al perder al jugador

## Etapa 3: Servidor y cuentas
- [ ] Servidor Python (FastAPI + WebSocket)
- [ ] Base de datos (SQLite al principio, PostgreSQL para producción)
- [ ] Tablas: cuentas (contraseña cifrada con hash), personajes, progreso
- [ ] Pantallas de registro, ingreso y selección de personaje
- [ ] El servidor valida movimiento y combate

## Etapa 4: Items e inventario
- [ ] Catálogo de items, rarezas y afijos (en base de datos)
- [ ] Botín generado por el servidor
- [ ] Inventario, equipo y guardado

## Etapa 5: Sistema de mapas
- [ ] Varios mapas con portales
- [ ] Zonas seguras (pueblo) y mazmorras
- [ ] Minimapa
- [ ] Editor de mapas

## Etapa 6: Mundo
- [ ] NPC, vendedor (se abre con clic), misiones, jefes

## Etapa 7: Multijugador
- [ ] Mundo compartido con el servidor como autoridad
- [ ] Chat, grupos, comercio

## Etapa 8: Presentación
- [ ] Modelos 3D y animaciones
- [ ] Efectos, sonido, menús

## Correcciones
- [x] v1.0.1: número de versión visible arriba a la izquierda del juego (para verificar que se abre la versión nueva)

## IA hostil (v1.1)
- [x] Patrullan cerca de su origen (radio por monstruo, hoja Monstruos `patrulla_radio`)
- [x] Persiguen al que ven y rodean obstáculos (si un árbol les tapa la vista, siguen hacia donde te vieron)
- [x] Avisan a los hostiles cercanos (`aviso_radio`, hoja Reglas), al verte o al recibir daño
- [x] Si pierden de vista al jugador (1,5 s), buscan en su última posición (`busqueda_segundos`) y recién después vuelven a su origen
- [ ] Aggro en dos fases (dormido con radio corto, despierto con radio amplio): falta definir si vuelve a dormirse

## Cambios del 14/12 (aplicados)
1. ✅ v1.0 **XP de monstruos hostiles:** EXP = base × 1,6^(nivel − 1). El 1,6 es configurable (hoja Reglas). La base es la `xp_propia` de cada monstruo (Goblin 12, Bruto 70). Se mantiene el reductor por diferencia de nivel.
2. ✅ v1.1 **IA hostil:** patrullan, persiguen y rodean obstáculos, avisan a los cercanos, y buscan en la última posición antes de volver (ver sección IA hostil).
3. ✅ v1.0 **Regeneración de vida:** cada 20 s se recupera el 8 % de la vida máxima. Intervalo y porcentaje configurables. Solo para el jugador. Reemplaza los 1 punto por segundo actuales (los monstruos no regeneran).
4. ✅ v1.3 **Mapa y exploración:**
   - [x] El mapa empieza oscuro y se descubre al explorar, dentro de un radio de luz alrededor del jugador (`radio_luz` en Reglas, hoy 7)
   - [x] Tecla M: abre y cierra el mapa con lo explorado, tu posición, cofres y santuarios descubiertos (árboles y rocas se ven en el terreno)
   - [x] Fuera del radio de luz, lo ya explorado se ve atenuado y sin hostiles
   - [x] Lo explorado se guarda en un archivo local; pasará al servidor por personaje cuando exista
6. ✅ v1.0 **Quitar:** el multiplicador de XP por tier (hoja Reglas, `mult_tier`). Reemplazado por el punto 1.

Notas: el punto 5 se omitió.

## Cambios del 14/12, tarde (aplicados)

### Defensa
- [x] ✅ v1.2 Resta directa: daño final = daño − defensa (mínimo 0). Defensa inicial del guerrero: 0
- [x] Descartado: la defensa NO sube con el nivel. La defensa vendrá de ítems y armaduras (etapa 4)

### Daño crítico
- [x] ✅ v1.2.1 Estadística **% de daño crítico**, visible junto a la probabilidad de crítico en la ventana C. Es daño EXTRA: daño crítico = daño × (1 + % / 100)
- [x] ✅ v1.2.1 En ataques físicos, primero se aplica el crítico y después se resta la defensa. Rango de 0 a 2500 %
- [x] ✅ v1.2 Configurable por clase en el Excel (`critico_dano`, `critico_dano_por_nivel`)

### Puntos de guardado
- [x] ✅ v1.2 Puntos fijos en el mapa; posiciones configurables (hoja nueva del Excel)
- [x] ✅ v1.2 El jugador activa uno haciendo clic sobre él estando cerca
- [x] ✅ v1.2 Al morir, revive en el último activado; si no activó ninguno, en el inicio
- [x] ✅ v1.2 Se guarda por personaje en el servidor (hasta tener servidor, archivo local)
- [x] Temática elegida: **Santuario**. Es suficiente; las demás quedan descartadas (se elegía una sola). Opciones que se consideraron:
  - Santuario (rezar): "Has rezado en el santuario"
  - Altar (ofrenda): se deja oro para activarlo (necesita sistema de oro)
  - Fogata (descansar): combina con /Descansar (necesita chat y comando)
  - Obelisco o pilón rúnico (tocar): aire mágico
  - Piedra del alma (vincular): "Tu alma quedó ligada"

### Magias y habilidades
- [x] ✅ v1.2 Cada magia se configura individualmente en su propio archivo. Normalmente hace un daño fijo
- [x] ✅ v1.2 Opcional: probabilidad de crítico, con su % de daño crítico
- [x] ✅ v1.2 Opcional: lista de efectos secundarios; cada uno con probabilidad, valor, radio y duración. Ejemplo: 35 % de probabilidad de causar el X % del daño de la magia a los enemigos dentro de un radio X
- [x] ✅ v1.2 Una magia puede tener varios efectos; cada uno se sortea por separado
- [x] ✅ v1.2 Si no tiene crítico ni efectos, no se aplican
- [x] ✅ v1.2 Las habilidades y el % de daño crítico aparecen también en el Excel de balance

## v1.2 — Defensa por resta, daño crítico, santuarios y magias (aplicado)
- Defensa: daño final = daño − defensa (mínimo 0), después del crítico. Defensa inicial del guerrero: 0. Monstruos en el Excel: Goblin 1, Bruto 4, Jefe 8.
- Daño crítico: columna `critico_dano` (%) en Personajes y Monstruos, y `critico_dano_por_nivel` en Personajes. Se ve en la ventana C.
- Habilidades: hojas Habilidades y EfectosHabilidad; un archivo por habilidad en `data/habilidades/`. Tipos: fisica (arma x multiplicador, crítico del personaje, resta defensa) y magia (daño fijo, crítico propio, no resta defensa). Teclas editables.
- Magia de ejemplo: Bola de fuego (tecla 2): 25 de daño, 15 % de crítico con +100 % (v1.2.1), 2 efectos de daño en área (35 % → 50 % del daño en radio 2,5; 20 % → 30 % en radio 3 repartido en 3 s).
- Santuarios: hoja PuntosGuardado (3 puestos: Inicio, Pueblo, Este). Clic cerca para activar: "Has rezado en el santuario". Reviven ahí. Se guarda en `user://progreso_guerrero.json` hasta que exista el servidor.
- Pendiente de esta línea: más tipos de efecto secundario, magias de monstruos.

## Ajustes anotados el 14/12, 18:01
- [x] ✅ v1.2.3 **Ataque básico fuera de la hoja Habilidades.** Su enfriamiento ya está en la hoja Personajes (`cooldown`, 0,8 para el guerrero); tenerlo también en Habilidades duplica el dato y puede generar conflicto. El ataque básico sale de Personajes (daño, rango, cooldown, crítico) y la hoja Habilidades queda solo para habilidades y magias (golpe poderoso, bola de fuego, etc.).
- [x] ✅ v1.2.1 **`critico_dano` puede ser menor que 100.** Rango válido: de 0 a 2500 (%), también en las magias (ver la corrección de la fórmula más abajo).
- [x] ✅ v1.2.1 Silenciado el aviso de openpyxl "Data Validation extension is not supported" en `excel_a_datos.py`. Es inofensivo: el script solo lee el Excel y nunca lo guarda, así que no se pierden las listas desplegables.

## v1.2.1 — Corrección de la fórmula de daño crítico (aplicado 14/12)
- El % de daño crítico es daño EXTRA sobre el golpe: daño crítico = daño × (1 + % / 100). Daño final = daño crítico − defensa (mínimo 0; solo ataques físicos). Vale para todo (personajes, monstruos y magias).
- Ejemplos: daño 20, 150 %, defensa 1 → 50 → 49. Daño 10, 50 %, defensa 1 → 15 → 14.
- `critico_dano` puede ir de 0 a 2500. Valores por omisión del Excel: 50 (antes 1,5 veces); Bola de fuego: 100.

## v1.2.2 — IA de hostiles en grupo y lugares estrechos (aplicado 14/12)
Problema: cuando varios hostiles te seguían por un paso angosto, unos se rendían y volvían mientras otros seguían persiguiendo, se cruzaban y quedaban trabados.
- [x] Rodean al que les tapa el paso: si el camino directo está ocupado, avanzan en diagonal hacia un costado (cada uno elige un lado distinto, para no trabarse igual)
- [x] Si pasan 1 s sin poder avanzar, atraviesan a otros hostiles durante 0,7 s (nunca al jugador) y se destraban
- [x] Al rendirse por la distancia al origen, durante 3 s ignoran al jugador y los avisos, así no vuelven y salen en cadena. Si les pegan, vuelven a pelear
- [ ] Posibles mejoras: que rodeen al jugador en vez de hacer fila, y que los que esperan atrás no se amontonen

## v1.2.3 — Ataque básico fuera de la hoja Habilidades (aplicado 15/12)
- El ataque básico sale de la hoja Personajes (daño, rango, cooldown y crítico). La hoja Habilidades solo tiene golpe poderoso, bola de fuego y las que se agreguen
- Si una hoja Habilidades vieja todavía tiene la fila `ataque_basico`, el script avisa y la ignora

## v1.3 — Mapa oscuro y exploración (aplicado 15/12)
- Hoja Reglas: `radio_luz` (casillas, hoy 7) y `mapa_oscuro` (si/no)
- Capa oscura a pantalla completa: negro lo no descubierto, atenuado lo descubierto fuera de la luz, normal dentro del radio. Tapa también árboles y rocas
- Los hostiles solo se ven dentro de la luz (no se pueden elegir con el mouse si no se ven)
- Tecla M: mapa completo, sin hostiles ni jugadores
- Guardado local: `user://exploracion_guerrero.json` (cada 3 s y al cerrar)
- [ ] Pendiente: la luz no es bloqueada por muros o árboles (es un círculo simple); guardar la exploración en el servidor por personaje

## Cambios del 15/12 (aplicados en v1.4)
1. **Mapa M en forma de rombo.** El mapa de la tecla M se dibuja hoy como un cuadrado y desorienta, porque en el juego el terreno se ve de otra manera. Debe verse como un rombo, igual que la vista del juego (imagen de referencia: un rombo con una punta arriba, una a la derecha, una abajo y una a la izquierda).
   - [x] ✅ v1.4 Girar el mapa 45° para que coincida con la cámara: la esquina (0,0) arriba, la esquina este a la derecha, la sur abajo y la oeste a la izquierda
   - [x] ✅ v1.4 La posición del jugador, los cofres y los santuarios se giran igual
   - [ ] Por confirmar: si también se quiere el mismo giro en otros lugares (minimapa futuro)
2. **Cambio estético: colores de los números de daño.**
   - Hoy: el daño que le hacés a un enemigo sale amarillo (también el crítico, más grande y con "!"). El daño que recibís sale rojo.
   - Daño que le hacés a un enemigo:
     - [x] ✅ v1.4 Solo daño base (sin multiplicador y sin crítico): **blanco**. Ejemplo: ataque básico, o una magia sin crítico
     - [x] ✅ v1.4 Con multiplicador (por ejemplo Golpe poderoso) o crítico: **amarillo con "!"** al final. Ejemplo: 36!
   - Daño que recibe el jugador de los hostiles:
     - [x] ✅ v1.4 Normal: **rojo**
     - [x] ✅ v1.4 Crítico: **rojo con dos signos "!!"** al final. Ejemplo: 36!!

## v1.4 — Mapa M en rombo y colores de daño (aplicado 16/12)
- Mapa M girado 45°: rombo con (0,0) arriba, este a la derecha, sur abajo, oeste a la izquierda. Se dibuja una vez por cada cambio de lo explorado (más liviano)
- Números de daño: al enemigo blanco si es solo daño base; amarillo con "!" si fue crítico o con multiplicador (Golpe poderoso). Al jugador rojo, y rojo con "!!" si es crítico
- El aviso de daño (`damaged`) ahora indica si el golpe tuvo multiplicador
- [ ] Por confirmar: si el daño de efectos secundarios de magias (área) también va en blanco (hoy sí)
