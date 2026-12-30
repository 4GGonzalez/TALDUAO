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

## Velocidad de movimiento (aplicada al guerrero en v1.5)
Cálculo: velocidad base 3 + bono de clase + equipo. No sube con el nivel.

| Clase | Base | Bono | Sin equipo |
|---|---|---|---|
| Guerrero | 3 | +0,15 | 3,15 |
| Mago | 3 | +0 | 3,0 |
| Arquero | 3 | +0,20 | 3,2 |

- [x] Aplicar el cálculo al guerrero (v1.5: 3,15, hoja Personajes)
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

## v1.5 — Modelo 3D del guerrero (aplicado 16/12)
- [x] Modelo `assets/models/guerrero.glb` en lugar de la cápsula (los monstruos siguen con cápsulas)
- [x] Animaciones: Quieto, Quieto_variante (cada 10 s parado), Correr, Caminar (si la velocidad baja de 2), Atacar, Magia, Rezar (santuario; se corta al moverse) y Morir
- [x] Destello del modelo completo al recibir daño o usar una habilidad
- [x] Velocidad del guerrero: 3,15
- [ ] Sin uso todavía: Defender, Esquivar y Sentarse
- [ ] Por confirmar: el escudo solo se ve en Defender y la espada no se ve en Quieto ni en Caminar
- [ ] Las pruebas automáticas tienen valores de balance fijos y fallan con el Excel actual

## Cambios del 16/12, noche (anotados, sin aplicar)

### Bloqueo con escudo y evasión
Las dos son probabilidades en %. Se suman a las estadísticas base del personaje.
- [x] ✅ v1.7 **Probabilidad de bloqueo** (defensa con escudo): la mayoría de los personajes empieza con 0 %; algunos con 5 %
- [x] ✅ v1.7 **Evasión** (se prefiere este nombre a "esquivar"): la mayoría empieza con 3 %; algunos tienen más, como el bardo y el asesino (pícaro)
- [ ] Aumentan con objetos. Ejemplos:
  - Armadura Liviana de Cuero: defensa 2, evasión +3 %
  - Escudo de Madera Reforzado: defensa 3, probabilidad de bloqueo +5 %
- [ ] Aumentan con la ascendencia, al elegir una especialidad o subclase
- [x] ✅ v1.7 **Daño bloqueado** configurable en el Excel (%): 100 bloquea todo el golpe; 80 bloquea el 80 % del daño entrante. Primera versión: 100 (todo el daño)
- [ ] Por definir: el valor de evasión del bardo y del asesino, y qué personajes empiezan con 5 % de bloqueo
- [ ] Por definir: si la evasión por nivel del arquero (+0,15, anotada en "Qué sube por nivel") se mantiene

### Descansar
- [x] ✅ v1.8 El personaje se sienta en el suelo y recupera vida el doble de rápido
- [x] ✅ v1.8 Se activa con la tecla **P**
- [x] ✅ v1.8 Lo levantan: moverse, atacar, recibir un golpe (también bloqueado o evadido), rezar, morir o volver a pulsar P

### Variantes de animación
- [x] ✅ v1.9 10 variantes aleatorias sentado (al descansar no debe quedar estático)
- [x] ✅ v1.9 10 variantes aleatorias parado
- Hoy el modelo trae Sentarse, Quieto y Quieto_variante: faltan crear las demás

### Dirección del ataque
- [x] ✅ v1.6 (12 grados, falta confirmar en el juego) El golpe del ataque básico no sale bien orientado: debe girar un par de grados más a la derecha
- [ ] Sentido: a la derecha (tomado como la derecha del personaje)

### Escudo de Madera Deteriorado
Archivo subido al repositorio: `assets/models/EscudoMaderaDeteriorado.glb`.
- [x] ✅ v1.6 Equiparlo en el guerrero en lugar del escudo que trae el modelo
- [x] ✅ v1.6 Que acompañe las animaciones: defender, atacar, caminar, correr y las demás
- [ ] Usar la animación Defender cuando se bloquea un golpe (propuesta, por confirmar)

## Escala y alcance del guerrero (aplicado en v1.6)
El modelo nuevo se ve chico: mide casi lo mismo que la cápsula anterior, pero es más delgado.
- [x] ✅ v1.6 Subir la escala del modelo del guerrero de 1,25 a 1,5
- [x] ✅ v1.6 Subir el `rango` del guerrero de 1,25 a 1,4 (hoja Personajes), igual al del Bruto
- El radio de los hostiles no se cambia. El Jefe mantiene rango 1,8

## v1.7 — Bloqueo y evasión (aplicado 16/12)
- Hoja Personajes: columnas `bloqueo` (probabilidad %), `bloqueo_dano` (% del daño que quita) y `evasion` (%)
- Guerrero: bloqueo 5 %, quita 100 %, evasión 3 % (el 5 % es un valor inicial para probar: por confirmar)
- Orden: evasión, crítico, bloqueo y defensa. Solo golpes físicos; las magias no se evaden ni se bloquean
- Animaciones Defender y Esquivar, y texto "Bloqueo" o "Evasión" sobre el personaje
- [ ] Los objetos y la ascendencia sumarán a estas estadísticas cuando existan

## v1.8 — Descansar (aplicado 17/12)
- Tecla P: se sienta (animación Sentarse) y la vida se recupera el doble de rápido (la mitad del intervalo)
- Hoja Reglas: `descanso_multiplicador` (hoy 2)
- [x] ✅ v1.9 Sentado queda casi quieto: los movimientos variados llegan con las variantes (v1.9)

## v1.9 — Variantes de espera (aplicado 17/12)
- 10 variantes parado y 10 sentado, al azar cada 4 a 8 s, sin repetir la anterior
- Sentado respira suavemente entre una variante y otra
- Se armaban en código (`scripts/actors/idle_variants.gd`); reemplazado en v2.9 por las animaciones del modelo nuevo
- Quieto_variante del modelo queda sin uso

## v2.0 — Suelo continuo (aplicado 17/12, para revisar)
- [x] Un solo plano con `assets/shaders/terrain.gdshader` en lugar de los cubos: sin tablero, con borde moteado entre pasto y tierra
- [x] Texturas Pasto, Tierra y TierraPasto de `assets/models/terrain/`
- [ ] Modificaciones del usuario (pendientes de recibir)
- [ ] Siguiente: ver las etapas de la v2.1 (más abajo)

## v2.1 — Mapa procedural, etapa 1 (aplicado 18/12, para probar)
Base: carpeta `NuevoSistemaMapas/talduao_mapa_procedural V.2` del repositorio (el diseño de V.2 manda sobre los documentos anteriores).
Tres cosas van juntas: mapa procedural, spawns procedurales adaptados al mapa y regiones por nivel. Esta etapa cubre las tres en su forma básica.
- [x] `MapGenerator` (`scripts/map/map_generator.gd`): 24 campamentos, separación mínima 10 (24 de 24 en 2000 de 2000 semillas)
- [x] `IsoMap.load_data(dict)`; `load_map` la reutiliza
- [x] Cada partida nueva usa una semilla nueva y se guarda en `user://progreso_guerrero.json` (`semilla`). Al continuar se regenera el mismo mapa. Para una partida nueva, borrar ese archivo
- [x] La exploración se guarda con la semilla y se descarta si es de otro mapa; la niebla ya no apila capas
- [x] Profundidad: cada campamento guarda `depth` (0 a 1), medida caminando por los caminos desde el inicio. La región (`zone`) sale de la profundidad
- [x] Niveles por región: del inicio a la puerta sube de 1 a 6,5; después de la puerta, de 6,5 a 10 (`MapGenerator.level_for_depth`, con puerta en profundidad 0,5). Cada monstruo suma o resta 1 al azar, entre 1 y 10
- [x] Monstruos: tipo y cantidad por semilla. Cerca del inicio, los más débiles de la hoja (por vida base); lejos, los más fuertes. Los monstruos usados solo en filas `jefe` no salen en campamentos
- [x] Zona segura: cuadrado de 7x7 alrededor del inicio nuevo
- [x] Santuarios y cofres de la hoja, provisorio: los de la zona Inicio van junto al inicio nuevo y los demás junto a un campamento de profundidad parecida
- [x] El mapa fijo de la hoja Campamentos se conserva solo para la prueba `smoke_test.gd` (marca `mapa_fijo`)
- [x] Pruebas nuevas: `tests/test_map_generator.gd` (300 semillas) y `tests/test_procedural.gd` (5 semillas dentro del juego)
- [x] ✅ v2.3 Etapa 2: inicio y jefe final en esquinas opuestas; camino principal con ramas (ver v2.3 más abajo)
- [x] ✅ v2.4 Etapa 3: puerta de troncos como único paso al jefe final; prueba de 300 semillas; `IsoMap.unblock_cell` (ver v2.4 más abajo)
- [x] ✅ v2.6 Etapa 4: 2 jefes intermedios y jefe final (ver v2.6 más abajo)
- [x] ✅ v2.7 Etapa 5: la puerta se abre al morir los 2 jefes (aviso "Sellada (n/2)", se abre a 5 casillas); se guarda con la semilla (ver v2.7)
- [ ] Etapa 6: pueblo, cofres y santuarios generados por semilla (reemplazan lo provisorio de esta etapa)
- [ ] Preguntas abiertas: niveles exactos por tipo de monstruo, columnas nuevas del Excel, diseño del pueblo, altura de la puerta
- [ ] Los 3 jefes de la hoja Campamentos no aparecen aún en el mapa procedural (llegan con las etapas 3 y 4)

## v2.2 — Inicio de nivel bajo y caminos más anchos (aplicado 21/12, para probar)
Salió de probar la v2.1 (cambios del 18/12).
- [x] Causa del inicio con monstruos fuertes: la profundidad se medía hacia el campamento más lejano, y un campamento a 20 casillas en línea recta del inicio daba nivel 4 a 6
- [x] Nuevo tope: nivel base ≤ 1 + pasos/16 (`MapGenerator.level_for_camp`). Los pasos son lo menor entre lo caminado y el doble de la distancia recta. Con eso, a menos de 18 casillas del inicio ningún monstruo pasa de nivel 4 (la mayoría 1 a 3)
- [x] Árboles y rocas no quedan pegados al camino: alrededor de cada casilla de camino hay pasto libre (`path_clearance` = 1), así entre un árbol y el del otro lado hay 3 casillas o más. El ancho se puede subir a 4 con `path_clearance` = 2 si 3 se siente poco
- [x] Pruebas: 300 semillas (sin árboles pegados al camino, campamentos cercanos de nivel bajo) y 5 semillas dentro del juego
- Los mapas de una semilla guardada con la v2.1 cambian (más claros). La exploración vieja de esa semilla quedaría desfasada: borrar `exploracion_guerrero.json` y `progreso_guerrero.json`
- [ ] Revisar en el juego si 3 casillas alcanzan o prefiere 4


## v2.3 — Mapa procedural, etapa 2: esquinas opuestas y camino principal (aplicado 21/12, para probar)
- [x] El inicio y el jefe final quedan en esquinas opuestas; la esquina la decide la semilla (`final_boss` en los datos del mapa)
- [x] Camino principal sinuoso del inicio al jefe final, con 7 puntos intermedios corridos hacia los costados (`main_waypoints`, `main_sway`)
- [x] 10 campamentos principales repartidos sobre ese camino (`main_camp_count`; entran entre 8 y 10 según la semilla porque hay una separación mínima de 10 entre campamentos) y el resto, hasta 24, en ramas al azar, cada una unida al punto más cercano (`main` = verdadero o falso en cada campamento)
- [x] Profundidad: 0 en el inicio y 1 en el jefe final, medida caminando. Los niveles siguen la misma curva (1 a 6,5 a mitad del camino, 6,5 a 10 al final)
- [x] Caminos extra solo entre puntos del mismo lado (antes o después de la mitad del camino principal), previendo la puerta de la etapa 3
- [x] Pruebas (300 semillas): esquinas opuestas, jefe final alcanzable, 24 campamentos, al menos 8 principales y que la profundidad recorra el camino
- [x] ✅ v2.4 Atajos: la barrera de la puerta cierra todo cruce (ver v2.4)
- [ ] El jefe final todavía no aparece en el juego (su posición ya está en los datos); llega con las etapas 3 y 4
- Los mapas de las semillas guardadas cambian: borrar `progreso_guerrero.json` y `exploracion_guerrero.json`

## v2.4 — Mapa procedural, etapa 3: puerta de troncos (aplicado 21/12, para probar)
- [x] Barrera de árboles de lado a lado del mapa (horizontal o vertical, por semilla), a mitad de camino entre el inicio y el jefe final, de 5 casillas de grosor, con un único hueco: el corredor de 1 casilla, con la puerta en el centro. Se arma al final, así nada la abre
- [x] Ningún camino ni rama cruza la barrera: cada rama se une a un punto de su mismo lado. El campamento de "atrás" se marca `behind`
- [x] El generador devuelve `door` (`x`, `y`, `axis` = z o x, `depth`). La profundidad 0,5 es aproximada: queda entre 0,25 y 0,75 según el camino. Los niveles usan la profundidad real de la puerta (6,5 justo en la puerta)
- [x] Prueba de 300 semillas (obligatoria del diseño): con la puerta cerrada el jefe final y todos los campamentos de atrás son inalcanzables; con la puerta abierta todo se alcanza. También: corredor de 1 casilla, al menos 2 campamentos de adelante para los jefes intermedios y al menos 3 detrás de la puerta
- [x] En el juego: `LogDoor` (`scripts/map/log_door.gd`) con `assets/models/puertadeTroncos.glb`, cerrada (primer fotograma), escala 2,2 solo en altura, girada según el eje; bloquea su casilla. `IsoMap.unblock_cell` ya existe para abrirla en la etapa 5
- [x] Santuarios y cofres provisorios solo en campamentos de adelante
- Todavía no se puede pasar: la puerta no se abre hasta la etapa 5. Los monstruos de atrás ya existen pero quedan inalcanzables
- [ ] Revisar en el juego: altura de la puerta (hoy 2,2 veces) y que mire hacia el lado correcto (pregunta abierta del diseño)
- [x] ✅ v2.6 Ventana de jefes intermedios: 0,30 hasta la puerta; si hay menos de 2, se ensancha a 0,15 y luego a 0
- Borrar `progreso_guerrero.json` y `exploracion_guerrero.json`: el mapa de cada semilla cambió

## v2.8 — Mapa de 100 x 100 y cabaña (aplicado 22/12, para probar)
- [x] Mapa procedural de 100 x 100 casillas, con los mismos 24 campamentos (los enemigos quedan más repartidos: separación mínima entre campamentos de 10 a 14; jefes intermedios preferidos a 28 casillas entre sí y a más de 30 del inicio)
- [x] El primer campamento queda a unas 18 casillas del inicio en promedio; el camino principal es más largo (`main_sway` 28)
- [x] Los jefes intermedios se eligen entre los campamentos de adelante de la puerta (el lado del inicio), sin la condición de profundidad menor a la de la puerta, que dejaba pocos candidatos en algunas semillas
- [x] Cabaña `cabañabasica_01` en el mapa: cerca del inicio (12 a 40 casillas), de adelante de la puerta, en un claro de 3 casillas, con el frente (porche) mirando al inicio. Bloquea 5 x 6 casillas del cuerpo; el porche queda libre (`MapGenerator.cabin_cells`)
- [x] El archivo `.gltf` trae los materiales sin color (en Blender eran nodos procedurales que no se exportan), así que `scripts/map/cabin.gd` les pone un color de reemplazo por nombre de material (Madera_Vieja, Madera_Tablas, Piedra_Musgo, Enredadera_Estilizada, Soga). Para tener los colores propios hay que hornear las texturas o poner el color base en Blender y volver a exportar; entonces se borra `COLORS`
- [x] Pruebas: 300 semillas (cabaña sin pisar árboles ni muros, y con la cabaña puesta todo lo de adelante sigue alcanzable; 0 semillas sin cabaña) y 5 semillas dentro del juego
- [x] v2.8.1: el modelo de la cabaña se busca en `assets/models` por nombre (`cabana_basica_01.glb`, `cabanabasica_01.glb`, `cabañabasica_01.glb`, después los `.gltf`); se prefiere `.glb` y un nombre sin ñ. Si no hay ningún archivo, el juego arranca igual, sin cabaña (antes fallaba al compilar). El `.gltf` con `.bin` ya no hace falta si está el `.glb`
- [ ] Por revisar en el juego: tamaño de la cabaña respecto del personaje (hoy 1 a 1 con el modelo, unos 5 de alto), si se quiere poder entrar, y si el santuario o los cofres del inicio quedan bien cerca
- [ ] Dentro de la cabaña (interior) y su uso (descanso, guardado, vendedor) por definir

## v2.9 — Personaje nuevo: Personaje_v2.glb con 30 animaciones (aplicado 23/12, para probar)
El archivo trae otro esqueleto (53 huesos, sin dedos de Rigify), por eso se reescribió `scripts/actors/hero_model.gd`. `idle_variants.gd` ya no se usa (se puede borrar).
- [x] Parado: `Quieto` y, cada 4 a 8 s, una de 11 variantes al azar sin repetir (`Quieto_desarmado`, `_desarmado_2`, `_enano`, `_enano_2`, `_espada_escudo`, `_espada_escudo_2`, `_espadon`, `_feliz`, `_guerrero`, `_neutral`, `_triste`). Lista en `HeroModel.VARIANTS`
- [x] Atacar: dos variantes que se alternan, `Atacar` y `Ataque_comun`. Empiezan después de la preparación para que el golpe coincida con el daño
- [x] Concatenados: **Rezar** (se agacha y reza) + `Rezar_2` (sigue rezando y se levanta); **Descansar** (P): `sentarse` + `Sentado_quieto` en bucle, y al levantarse `levantarse`. Si ya se está moviendo, hace solo el tramo final de `levantarse`
- [x] Golpes recibidos (según de dónde vino el golpe y su fuerza): leve de frente `Golpe_frente` o `Golpeado`; leve por la espalda `Golpe_atras`; de costado `Golpeado`; fuerte (el que aturde, 15 % de la vida) `Golpe_fuerte_izquierda` o `Golpe_fuerte_derecha` según el lado. Un golpe leve no frena al que camina. Un golpe no corta un ataque ni un bloqueo
- [x] Bloquear: `Bloqueo_escudo_impacto`. El escudo de madera sigue en el antebrazo izquierdo (huesos `forearm.L` y `hand.L`)
- [x] Recoger: `Recoger` al abrir un cofre (`Player.pickup`)
- [x] Muerte: `Muerte_caida1`
- [x] Caminar: `Caminar_sin_arma`. El tamaño de paso se midió: `WALK_SPEED` 1,12 casillas por segundo sin patinar
- [x] Al recibir daño se pasa quién pegó (`take_damage(..., source)`) para elegir la animación
- [ ] No hay animación de **correr**: al ir rápido se acelera la caminata (hasta 3 veces) y el cuerpo se inclina 8°. Falta `Correr`
- [ ] No hay animación de **esquivar**: se hace un paso rápido al costado con una inclinación (en código). Falta `Esquivar`
- [ ] No hay animación de **magia**: la bola de fuego usa `Ataque_comun`. Falta `Magia`
- [ ] El modelo no trae espada: `Sacar_espada` y `Guardar_espada` quedan sin uso hasta que exista el arma
- [ ] Sin uso también: `Quieto_variante` del modelo anterior y `guerrero.glb` (se puede borrar del proyecto cuando se confirme)
- [ ] Por confirmar: el rezo dura unos 8 s (se corta al caminar); la elección izquierda o derecha de `Golpe_fuerte_*`; si las variantes `_feliz` y `_triste` van en un guerrero
- [ ] Los puntos de corte de cada golpe (`SWINGS` en `hero_model.gd`) están puestos a ojo: ajustar probando

## v2.10 — Árbol nuevo (arbol1826.glb), unos 800 árboles y cabaña en diagonal (aplicado 23/12, para probar)
- [x] Todos los árboles del mapa usan `assets/models/arbol1826.glb` (pino de 1826 triángulos, mide 10 de alto). Escala 0,5 (queda de 5 de alto y unas 2,8 casillas de copa), con giro y tamaño distintos en cada árbol. Si el archivo falta, se dibujan los árboles simples de antes
- [x] **Unos 800 árboles en todo el mapa** (promedio 762, entre 720 y 815 en 100 mapas; antes había 4.360 casillas de árbol, una por casilla). Cada árbol grande tapa un cuadrado de 3 x 3 casillas de bosque (`Forest.spots`, `scripts/map/forest.gd`, constante `COVER`). Las casillas de bosque siguen bloqueando igual que antes, así que los caminos, la puerta, los campamentos y las pruebas no cambian
- [x] Los árboles se dibujan por sectores de 20 x 20 casillas, para que solo se dibuje lo que se ve
- [x] La cabaña mira siempre en diagonal hacia abajo: puerta a +Z (en pantalla, diagonal abajo a la izquierda) o a +X (diagonal abajo a la derecha). Antes podía mirar a las 4 direcciones (`MapGenerator.CABIN_ROTATIONS`). Con la misma semilla la cabaña puede quedar en otro lugar o girada
- [x] v2.10.1: los árboles salían blancos en la máquina del usuario (el color del pino está en el color de vértice del archivo). Ahora el juego activa el color de vértice con un material propio; si la malla importada no trae colores, se pintan de verde
- [ ] Por decidir: si se achica el mapa. Con 100 x 100 el bosque sigue siendo el 44 % de las casillas; un mapa más chico no necesita menos árboles dibujados, sino menos recorrido
- [ ] Por decidir: si se quiere un bosque más abierto (menos casillas de árbol) en lugar de árboles más grandes. Hoy conviene cambiar `forest_threshold` en el generador
- [ ] Un árbol de 5 de alto puede tapar al personaje: si molesta, hacer que los árboles cercanos se vuelvan transparentes

## v2.11 — Colisión de árboles más chica y diagnóstico de la cabaña (aplicado 23/12, para probar)
- [x] Colisión de árboles más chica: cada árbol dibujado sigue tapando 3 x 3 casillas, pero las casillas del borde del bosque que quedan fuera de la cruz del árbol (tronco y 4 vecinas) se liberan, sin abrir huecos de lado a lado y sin tocar la barrera de la puerta (`MapGenerator._trim_trees`). Casillas que bloquean: 3.837 de promedio (antes 4.363). Árboles dibujados: 762 de promedio, entre 720 y 815 (no cambia)
- [x] El generador entrega la lista de troncos (`data.trees`) y `IsoMap` dibuja esos árboles
- [x] Cabaña: la prueba de pantalla. `Cabin.model_path` ahora salta un archivo que no se pudo importar o está vacío (sin mallas) y prueba con el siguiente. Si ninguno sirve, el juego muestra en pantalla "Sin cabaña: (motivo)" y lo escribe en la consola. Al cargar la cabaña la consola dice en qué casilla está y hacia dónde mira
- [x] Hallazgo: si un `.glb` falla al importarse, Godot deja un `.import` con `valid=false` y no lo reintenta al reemplazar el archivo. Para forzarlo: cerrar Godot, borrar `cabañabasica_01.glb.import` (y los archivos `cabañabasica_01.glb-*` de `.godot/imported`) y abrir de nuevo
- [ ] Idea: marcar la cabaña en el mapa (M) cuando se descubra

## v2.12 — 5 árboles, 5 rocas y casa abandonada nueva (aplicado 26/12, para probar)
- [x] Bosque con 5 variantes de árbol (`arbol0.glb` a `arbol4.glb`, reemplazan a `arbol1826.glb`). Cada variante se escala para que su copa mida unas 2,7 casillas (`TREE_WIDTH`, entre 0,4 y 0,85 de escala) y sin pasar de 7 de alto, así lo que se ve se parece a lo que bloquea. La variante, el giro y el tamaño salen de la posición: el mismo mapa se ve igual. Se dibuja por sectores de 20 x 20, un grupo por variante
- [x] Rocas: cada casilla de roca (R) dibuja una de `roca0.glb` a `roca4.glb`, con giro y tamaño distintos. Las chicas se agrandan y las grandes se achican hacia 1,15 casillas (`ROCK_FIT`, `ROCK_FIT_WEIGHT`) y conservan sus texturas. La colisión sigue siendo de una casilla. Hay unas 80 rocas por mapa (`rock_chance` 1,5 %)
- [x] Casa nueva `casa_abandonada_lite.glb` (reemplaza a la cabaña básica): el modelo trae el porche, la rampa y la puerta mirando a +X, y `Cabin` lo gira para que mire a +Z o +X (siempre en diagonal hacia abajo). Bloquea 5 x 7 casillas (cuerpo y porche); la rampa de entrada queda libre delante. Se descartan los cuerpos de colisión del modelo porque el juego se mueve por la cuadrícula
- [x] Si falta la casa, el juego muestra "Sin casa: (motivo)" como antes
- [x] v2.12.1: en una PC, Godot extrajo solo las texturas "normal" de la casa y no las de color (`casa_abandonada_lite_T_Casa.jpg`, `T_Techo.jpg`, `T_Puerta.jpg` y los `*_musgo` / `*_diffuse`): la casa salía blanca y sin errores. Se agregan esos 9 JPG a `assets/models/`; Godot los reutiliza al reimportar el `.glb`. Conviene subirlos al repo, como las texturas del personaje
- [x] v2.12.2: la casa seguía blanca aunque los JPG existían (el modelo ya importado quedó guardado sin texturas). `Cabin.apply_textures` ahora les pone a los materiales sin textura de color su JPG (`T_Casa`, `T_Techo`, `T_Puerta`, `*_musgo`, `*_diffuse` y las "normal") al armar la casa. Si la importación de Godot de un JPG quedó inválida (un `.jpg.import` viejo con `valid=false`, que Godot no reintenta), se lee el archivo directamente. Si no se puede cargar alguna, el juego lo avisa en pantalla ("Casa: no se pudo cargar la textura ...")
- [x] v2.12.5: el informe de diagnóstico (`tools/diagnostico_texturas.gd`, Archivo > Ejecutar en el editor) mostró que en la PC del usuario (Godot 4.7.2; el proyecto se probó en 4.4.1) Godot extrae del `.glb` las texturas "normal" pero no las de color, y la casa queda sin textura. Las 9 imágenes de la casa pasan a su propia carpeta, `assets/textures/casa/` (T_Casa, T_Techo, T_Puerta, roca1/2/4 musgo o diffuse y normal), y `Cabin` las carga de ahí. Ya no hace falta nada de `assets/models/casa_abandonada_lite_*.jpg`: se pueden borrar
- [x] v2.12.6: causa real de la casa blanca. Las 6 texturas de color de la casa (y las del `.glb`) llevan un bloque de perfil de color ICC con el número de orden en 0 (debe empezar en 1); la libjpeg de Godot 4.7.2 lo rechaza con "Parse error" y no importa la imagen (las "normal" no tienen ICC y cargan bien). Se les quitó ese bloque sin tocar los píxeles (comprobado: idénticos). El informe de diagnóstico ahora lo detecta. Quedan los `.jpg.import` con `valid=false` que se habían subido al repo: se reemplazan. Para futuros modelos: al exportar de Blender/Tripo, revisar que los JPG no lleven perfil ICC (o usar PNG)
- [x] v2.13: interior de la casa. (1) Siempre hay un cofre dentro (regla general: toda casa lo lleva; 5 pociones de vida y 2 de maná), orientado hacia el interior. (2) Al entrar, el techo y las paredes se vuelven transparentes con un fundido (shader `cabin_fade.gdshader`, con trama punteada, sin problemas de orden de transparencia); el piso y la mesa quedan visibles. (3) La escalera de la entrada es ahora una rampa: el suelo sube hasta 0,74 en el porche y 0,70 adentro, y los personajes siguen esa altura suavemente (`IsoMap.ground_height`). (4) Clic sobre la puerta la abre o la cierra (hay que estar a menos de 3 casillas; no se puede cerrar si hay alguien en el umbral). (5) Con la puerta cerrada su casilla bloquea el paso: los enemigos no pueden entrar, buscan y vuelven a su sitio. (6) El plano de la casa (`CabinLayout`, 9x7 casillas) define paredes, puerta, cofre, rampa y alturas; no nacen monstruos adentro. Pendiente (etapa siguiente): tercera vista con la puerta mirando hacia abajo en pantalla (casa girada 45°).
- [x] v2.14 Casa, acceso solo por la rampa (barreras invisibles `x` en el plano, a los lados del porche y la rampa; la puerta ya no se desvanece): a la casa solo se puede entrar por la rampa o escalera de la entrada (nada de colarse por las paredes, los costados o el fondo), y la puerta debe verse en todo momento (hoy se desvanece junto con el techo y las paredes al entrar; tiene que quedar siempre opaca).
- [x] v2.14 Ver las cajas de colisión (tecla F3; dibuja en rojo las casillas bloqueadas por objetos y en naranja las de muros y árboles, alrededor del jugador; se actualiza cada 0,25 s): una tecla (a definir, por ejemplo F3) que active o desactive dibujar las cajas de colisión (árboles, rocas, casa, cofres, puerta, personajes, casillas bloqueadas del mapa) para detectar choques con cosas invisibles. Pedido del usuario tras chocarse varias veces con objetos que no se veían.
- [x] v2.15 Colisiones de verdad (pedido del usuario tras ver F3): los cuerpos ya no chocan con casillas enteras. Árboles: un círculo en la base del tronco (mediana del radio del 12 % inferior del modelo, por su escala; unos 0,3 a 0,45). Rocas: un círculo casi del tamaño de la roca (0,9 de su medio ancho). Cofres: círculo de 0,45. Casa: cajas finas siguiendo las paredes, la chimenea, la mesa, las barandas del porche y de la rampa y la hoja de la puerta (solo cerrada). Las casillas siguen sirviendo para los caminos de los enemigos (A*, conservador) y para los muros `#`, la puerta de troncos y los santuarios. `has_clear_line` ahora usa los mismos círculos y cajas. F3 dibuja círculos naranja (árboles, rocas, cofres), cajas rojas (casa) y casillas violetas (muros). Pendiente: la silla de la casa (no hay pieza aparte en el modelo; se ubica a ojo si hace falta) y círculos para los santuarios.
- [x] v2.16 Frontera entre las dos zonas, infranqueable hasta matar a los 2 jefes: la franja de la puerta de troncos lleva un árbol en CADA casilla (antes, uno cada 3), con un círculo de colisión de al menos 0,55 (único refuerzo invisible) y rocas de refuerzo visibles en sus bordes, más junto al corredor de la puerta. El generador entrega `barrier` {trees, rocks}. Prueba nueva `tests/test_frontera.gd`: recorre la franja con un cuerpo de 0,28 y la puerta cerrada (40 semillas sin fugas; sin `barrier` la prueba detecta las fugas). Casa: al entrar, paredes y techo desaparecen del todo (la puerta sigue visible) y se enciende una lámpara cálida (`OmniLight3D`) que se apaga al salir.
- [x] v2.16.1 Frontera rediseñada (pedido del usuario): lo lógico se separa de lo visual. Cierre real: una línea continua de casillas (`barrier.wall`, 4 vecinas entre sí) que ondula con la semilla y va recta junto a la puerta; frena a los cuerpos aunque no se vea (se ve violeta con F3). Visual: 1 o 2 filas escalonadas de árboles (escala x1,05 a x1,30) y rocas (~28 %), con desplazamiento y giro marcados, algunos sueltos a 1 a 3 casillas y 2 rocas grandes que enmarcan la puerta. La franja lógica de 5 casillas ya no lleva el bosque común. Árboles de la frontera: de ~475 a ~55 (en total, de ~1160 a ~740 por mapa). `tests/test_frontera.gd` comprueba que no se cruza (40 semillas; sin la línea falla) y que la frontera dibuja menos de 160 elementos. Ajustable: espaciado (1,5 a 2,3 casillas), proporción de rocas y cantidad de sueltos en `_barrier_data` de `map_generator.gd`.
- [x] v2.16.2 Frontera: bajar la proporción de rocas al 18 % (hoy ~35 % en promedio, por el 28 % sorteado más las 2 rocas grandes de la puerta). Se cambia en `_add_barrier_item` de `map_generator.gd` (0,28 → 0,14, para que con las rocas de la puerta el promedio quede cerca del 18 %). Va en la próxima versión.
- [x] v2.17 Aspecto y casa. Ambiente nuevo (`_build_environment`: sol cálido más bajo con sombras marcadas, ambiente frío, tonemap ACES, glow sutil), terreno nuevo (`terrain.gdshader`: césped oliva desaturado, parches de pasto seco, tierra cálida, falso AO en los bordes del camino) y niebla azulada más oscura (`fog_of_war.gd`). Equilibrio: con los valores originales del usuario todo quedaba casi negro (árboles incluidos), así que se subieron sol 1,35→1,7, ambiente 0,34→0,85 (color 8da3c8) y exposición 1,02→1,2; todos juntos en constantes `SUN_*`, `AMBIENT_*`, `EXPOSURE` al inicio de `main.gd`. Casa: todo el interior cuenta como adentro (también junto a la mesa, el hogar y el cofre), así que techo y paredes no reaparecen al caminar dentro; la lámpara interior usa ffbe6b, energía 1,6, radio 7, caída 1,3 (sin farol en el porche). Pendiente: probar los valores en Godot 4.7.2 (el glow y el tonemap pueden verse distinto) y retocar con una captura.
- [x] v2.17.1 Se quitó el efecto de reflector (pedido del usuario): el círculo de luz alrededor del jugador tenía el borde muy nítido y el sol quedaba muy intenso. La niebla ahora tiene un borde largo y suave (`soft_edge` 1,5 → 4,5, con smoothstep) y un color algo más oscuro (0,03, 0,045, 0,07); el sol baja a 1,4, la exposición a 1,1 y el ambiente sube a 0,9, para que el suelo no brille tanto.
- [x] v2.17.2 Hoja `Visual` en `balance.xlsx` (variable | valor | descripcion): sol (energía, ángulos, color), ambiente (energía, color), exposición, contraste, saturación, glow, `niebla_borde` y `brillo_personajes` / `brillo_enemigos` (cuánta luz reflejan: 1 = normal; por defecto 0,75, porque el guerrero y los enemigos se veían fosforescentes con el sol). `tools/excel_a_datos.py` la convierte a `data/balance/visual.json` (opcional: si falta, el juego usa sus valores por defecto). Se agregó editando el XML del Excel (las listas desplegables se conservan).
- [x] v2.18 Pasto: 5 modelos (`Pasto1chico` a `Pasto5muchos`, ya en el repo) repartidos sobre las casillas de pasto, sin colisión y sin sombra propia. Densidad media (~3.500 mechones por mapa, `GRASS_CHANCE` 0,68): chico 40 %, mediano 30 %, grande 15 %, con flores 15 %, más un parche grande en ~1,2 % de las casillas. Agrandados x2 (`GRASS_SCALE`), con color de vértice y un tinte oliva (`GRASS_TINT`). No va en la casa ni a 2 casillas a su alrededor, ni en la tierra, árboles o rocas. Se dibuja por sectores de 20 x 20, como el bosque. Pendiente: el viento (v2.19).
- [x] v2.18.1 Pasto con textura: los 5 `Pasto*.glb` se reexportaron desde Blender con una textura propia (degradé raíz a punta con vetas, zona lisa para flores) dentro del .glb, porque el color de vértice original era muy oscuro. `_grass_material` usa el material con textura del modelo (doble cara, sin brillo, tinte `GRASS_TEXTURE_TINT`) y, si el modelo no la trae, el color de vértice de antes. Los .glb nuevos están en `Documents\BLENDER\export_pastos` del usuario; ya están en el repo (commit del 30/12, 16:44).
- [x] v2.19 Viento: pasto y árboles usan `assets/shaders/viento.gdshader` (en lugar de StandardMaterial3D). Brisa suave constante más ráfagas que cruzan el mapa por zonas (ruido en el mundo, con zonas en calma). Se mueve la parte alta de cada modelo: el pasto entero, y en los árboles la copa con el tronco casi quieto. Valores en `WIND_GRASS`, `WIND_TREE` y `wind_strength` de `iso_map.gd`; las rocas no se mueven. Pendiente: pasar fuerza y velocidad a la hoja Visual del Excel si hace falta ajustarlas. Pendiente: `brillo_pasto` / `brillo_arboles` / `brillo_rocas` en el Excel.
- [ ] Troncos caídos (asset futuro del usuario): usarlos como refuerzo de la frontera, porque abarcan más superficie y tapan la vista; hacer un círculo o caja de colisión larga por tronco.
- [ ] Posible ajuste: el bosque quedó más abierto (solo cuentan los troncos); si se siente demasiado fácil o los enemigos se atascan, se cambia TRUNK_BAND o se agrega un margen al radio en `iso_map.gd`.
- [ ] Idea: que la puerta de la casa se abra con la animación `Abrir_puerta` cuando el héroe se acerca (el modelo ya la trae)
- [ ] Idea: la casa tiene unas 240 piezas sueltas (piedras de la chimenea y base); si el juego se siente lento cerca de ella, unir las piezas en Blender
- [ ] Idea: más rocas sueltas sin colisión como decoración, y marcar la casa en el mapa (M) al descubrirla

## Cambios del 21/12 (anotados, sin aplicar)
### Ataque sin deslizarse
- [ ] Al atacar, el personaje no se debe deslizar (hoy se desplaza mientras golpea)
- [ ] Dos animaciones de ataque: "caminar golpeando" (ataca mientras se mueve) y "golpear parado" (ataca quieto, sin moverse)
- [ ] Por definir: cuándo se usa cada una (propuesta: golpear parado si no hay movimiento al atacar; caminar golpeando si se mantiene WASD o el movimiento hacia el objetivo) y si la animación "Atacar" actual del modelo sirve para el golpe parado o hace falta una nueva en Blender

## Cambios del 21/12, tarde (anotados, sin aplicar)
## v2.5 — Puerta grande y corredor de 3 casillas (aplicado 21/12, para probar)
- [x] La puerta ocupa 3 casillas de ancho y mide unos 3,6 de alto; bloquea sus 3 casillas (`LogDoor.cells()`)
- [x] El corredor de la barrera mide 3 casillas (`door_width`), con árboles pegados a los costados
- [x] Pruebas actualizadas (300 semillas): con la puerta cerrada, jefe final y campamentos de atrás inalcanzables; abierta, todo se alcanza; corredor de 3 casillas
- [ ] Revisar en el juego: que la puerta cruce bien el camino y se vea proporcionada
- [x] El radio de 5 casillas para abrirla se mide desde el centro de la puerta (v2.7)
- [ ] El mapa de 100 x 100 queda para una versión aparte

## v2.6 — Mapa procedural, etapa 4: jefes (aplicado 21/12, para probar)
- [x] 2 jefes intermedios por semilla, en campamentos de adelante de la puerta, a más de 25 casillas del inicio, con profundidad desde 0,30 hasta la puerta (ventana que se ensancha si faltan candidatos). Lo preferido es 20 casillas entre ellos; en algunas semillas quedan más cerca, nunca menos de 10
- [x] Cada jefe intermedio tiene `boss_id` estable (`jefe_<semilla>_<x>_<y>`): al cargar la partida es el mismo. Corriente de azar propia (semilla + 6007), así no cambia el resto del mapa
- [x] Monstruo: el de las filas `jefe` de la hoja Campamentos (hoy `jefe`), en el centro del campamento, con el grupo normal alrededor. Nivel = el del campamento + 1 o + 2 (máximo 10). El respawn sale de las filas de jefe de la hoja (hoy 120 s)
- [x] Jefe final: nivel 10, en su esquina, detrás de la puerta (`boss_id` = `jefe_final_<semilla>`, `is_final_boss`)
- [x] `Enemy.boss_id` e `is_final_boss` listos para que la puerta cuente las muertes (etapa 5)
- [x] Corrección de la puerta: alto bajado de 4,4 a 3,3 veces el modelo (unos 2,7 de alto, 1,5 veces la v2.4)
- [x] Pruebas: 300 semillas (2 jefes intermedios adelante de la puerta y con id distinto, estables por semilla) y 5 semillas dentro del juego (3 jefes; el final nivel 10 e inalcanzable con la puerta cerrada; los intermedios alcanzables)
- [ ] Los niveles de las filas de jefe de la hoja (13 y 20) no se usan en el mapa procedural: manda el diseño (campamento + 1 o + 2, final 10). Por confirmar si el Excel debe mandar
- [ ] Por probar: dificultad de los jefes (con su grupo normal alrededor); no hay otra diferencia visual que el tamaño y el nombre "Jefe"
- [x] ✅ v2.7 Etapa 5: la puerta se abre al morir los 2 intermedios

## v2.7 — Mapa procedural, etapa 5: mecánica de la puerta (aplicado 22/12, para probar)
- [x] La puerta se desbloquea cuando murieron, al menos una vez, los 2 jefes intermedios de la semilla (aunque reaparezcan; no se vuelve a cerrar). Al matar un jefe sale "Jefe derrotado (n/2)" y, con el segundo, "La puerta de troncos se desbloqueó"
- [x] Con la puerta desbloqueada, se abre con su animación (0,83 s) cuando el jugador está a 5 casillas o menos de su centro. Al terminar la animación se liberan las 3 casillas (`unblock_cell`) y ya se puede pasar
- [x] Con la puerta sellada, al acercarse (5 casillas) aparece "Sellada (n/2)" una vez por acercamiento
- [x] Se guarda con la semilla, en `progreso_guerrero.json`: `jefes_muertos` y `puerta_abierta`. Al cargar con la puerta abierta aparece abierta, sin animación
- [x] Pruebas (5 semillas en el juego): empieza bloqueada; cerca y sin desbloquear no abre; con 1 jefe no se desbloquea; con los 2 se desbloquea; lejos no abre; a 4 casillas empieza a abrir; abierta se llega al jefe final
- [ ] Por probar a mano: guardar con la puerta abierta, cerrar y reabrir el juego (la prueba automática no escribe archivos)
- [ ] El jefe final todavía no tiene un efecto especial al morir (fin de partida, recompensa): por definir
- Borrar `progreso_guerrero.json` y `exploracion_guerrero.json` para empezar de cero

### Mapa de 100 x 100 (aplicado en v2.8)
- [x] ✅ v2.8 El mapa procedural pasa de 80 x 80 a 100 x 100 casillas
- [ ] A revisar al aplicarlo: `width` y `height` del generador; los límites fijos en `tests/test_map_generator.gd` (80, 6400) y `tests/test_procedural.gd`; la separación mínima entre campamentos (la cantidad se mantiene en 24); el largo del camino principal; el rendimiento (plano del suelo, niebla, mapa M y generación, que hoy tarda unos 45 ms por mapa)
- [x] El mapa fijo de la hoja Campamentos (80 x 80) queda solo para el smoke test
- [x] Decidido: se mantiene la cantidad de campamentos (24) al pasar a 100 x 100; hay más lugar entre ellos

### Puerta de troncos más grande
- [x] ✅ v2.5 Alto: el doble (escala 4,4 sobre el modelo, unos 3,6 de alto). `HEIGHT_SCALE` en `scripts/map/log_door.gd`
- [x] ✅ v2.5 Ancho: 3 casillas (el modelo escalado 3 veces a lo ancho, 1,5 de grosor)
- [x] ✅ v2.5 Consecuencia: el corredor de la puerta pasa de 1 a 3 casillas de ancho (`door_width` en el generador; los datos de `door` traen `width`). Hay que cambiar el generador (hueco de 3 casillas en la barrera), la regla "con árboles a ambos lados" y las pruebas del corredor; la puerta bloquea las 3 casillas y `unblock_cell` libera las 3 al abrirse
- [ ] El diseño V.2 decía corredor de 1 casilla (sección 7); esto lo reemplaza
- [ ] Por definir: si la puerta ocupa 3 casillas de ancho y su centro sigue siendo el punto desde el que se mide el radio de 5 casillas

### Regla de caminos (recordatorio del usuario, 21/12)
- [x] Entre un árbol y el del otro lado de un camino tiene que haber al menos 3 casillas libres. Vale para todos los caminos, también para el corredor de la puerta (por eso pasa a 3 casillas de ancho)
- Se cumple en los caminos comunes (v2.2, `path_clearance` = 1, con prueba en 300 semillas) y desde la v2.5 también en el corredor de la puerta (3 casillas)
