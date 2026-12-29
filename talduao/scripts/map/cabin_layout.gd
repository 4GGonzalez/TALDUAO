class_name CabinLayout
extends RefCounted
## Plano de la casa (assets/models/casa_abandonada_lite.glb) sobre la cuadrícula del juego.
##
## En el modelo el frente (porche, rampa y puerta) mira a +X. El plano parte el modelo en casillas de 1 x 1,
## alineadas con las paredes, la puerta y el borde del porche: la casilla (i, j) cubre x de ORIGIN.x + i a
## ORIGIN.x + i + 1 y z de ORIGIN.y + j a ORIGIN.y + j + 1, en coordenadas del modelo.
## Medidas tomadas de los cuerpos de colisión del modelo (se descartan en el juego, pero marcan dónde está todo).
##
## Letras del plano (cada fila es una j; cada letra, una i de 0 a 8):
##   .  suelo libre, afuera       #  pared (bloquea)         f  piso interior
##   T  mesa (bloquea)            F  hogar de piedra (bloquea)  C  lugar del cofre (bloquea)
##   D  pasillo de la puerta (la casilla DOOR_CELL se cierra con la puerta)
##   x  barrera invisible a los lados del porche y la rampa: a la casa solo se entra por el final de la rampa
##   d  porche, a 0,74 de alto    r  rampa que baja del porche al suelo

const ORIGIN := Vector2(-3.27, -2.47)
const PLAN := [
	".....xxx.",
	"######dxx",
	"#CTT##drr",
	"#fffDDdrr",
	"#Fff##drx",
	"######dxx",
	".....xxx.",
]
const COLUMNS := 9
const ROWS := 7
const ANCHOR := Vector2i(3, 3)  ## casilla del plano que coincide con la casilla ancla del mapa (el centro del piso)
const DOOR_CELL := Vector2i(5, 3)  ## casilla donde está la hoja de la puerta
const CHEST_CELL := Vector2i(1, 2)  ## rincón del fondo, junto a la pared
const BLOCKING := "#TFCx"
const ROOFED := "fDd"  ## donde hay techo encima: al pisar una, techo y paredes se vuelven transparentes

## Alturas del suelo (coordenadas del modelo): piso interior, porche y rampa (baja de 0,74 a 0 entre x 3,56 y 4,9).
const FLOOR_HEIGHT := 0.7
const DECK_HEIGHT := 0.74
const RAMP_TOP_X := 3.56
const RAMP_END_X := 4.9
const RAMP_Z := Vector2(0.12, 1.87)
const DECK_X := Vector2(1.73, 3.73)
const DECK_Z := Vector2(-1.27, 3.13)
const FLOOR_X := Vector2(-2.73, 1.73)  ## hasta el borde del porche: el umbral de la puerta queda a la altura del piso
const FLOOR_Z := Vector2(-1.07, 2.54)


## Cajas de colisión de la casa, en coordenadas del modelo: Rect2(x, z, ancho en x, ancho en z). Más finas que
## las casillas del plano: siguen las paredes, el porche y los muebles (medidas de los cuerpos de colisión del
## modelo). Las barandas del porche y de la rampa no se ven: solo dejan entrar por el final de la rampa.
const BOXES := {
	"pared_fondo": Rect2(-3.3, -1.78, 0.57, 4.76),
	"pared_der": Rect2(-3.17, -1.66, 5.36, 0.59),
	"pared_izq": Rect2(-3.41, 2.54, 5.36, 0.59),
	"frente_a": Rect2(1.79, -1.49, 0.78, 2.01),
	"frente_b": Rect2(1.79, 1.54, 0.78, 1.74),
	"mesa": Rect2(-1.19, -0.77, 1.59, 1.15),
	"chimenea": Rect2(-2.55, 1.29, 0.88, 0.83),
	"baranda_der": Rect2(1.73, -1.33, 2.0, 0.12),
	"baranda_izq": Rect2(1.73, 3.07, 2.0, 0.12),
	"baranda_frente_a": Rect2(3.67, -1.27, 0.12, 1.39),
	"baranda_frente_b": Rect2(3.67, 1.87, 0.12, 1.26),
	"rampa_der": Rect2(3.73, 0.06, 1.17, 0.12),
	"rampa_izq": Rect2(3.73, 1.81, 1.17, 0.12),
}
const DOOR_BOX := Rect2(1.86, 0.52, 0.13, 1.02)  ## la hoja cerrada; abierta no estorba

## Giro del modelo, en grados sobre Y. `rot` son las vistas de la casa: 0 = el frente mira a +Z (en pantalla,
## diagonal abajo a la izquierda), 1 = a +X (diagonal abajo a la derecha). El modelo mira a +X.
static func model_degrees(rot: int) -> float:
	return 90.0 * (rot - 1)


## Casilla del mapa que corresponde a la casilla (i, j) del plano.
static func world_cell(anchor: Vector2i, rot: int, i: int, j: int) -> Vector2i:
	var di := i - ANCHOR.x
	var dj := j - ANCHOR.y
	match rot:
		1:
			return anchor + Vector2i(di, dj)
		_:
			return anchor + Vector2i(-dj, di)


## Posición del modelo en el mundo, para que cada casilla del plano caiga justo sobre una casilla del mapa.
static func model_position(anchor: Vector2i, rot: int) -> Vector3:
	var basis := Basis(Vector3.UP, deg_to_rad(model_degrees(rot)))
	var corner := basis * Vector3(ORIGIN.x + ANCHOR.x, 0.0, ORIGIN.y + ANCHOR.y)
	var far := basis * Vector3(ORIGIN.x + ANCHOR.x + 1.0, 0.0, ORIGIN.y + ANCHOR.y + 1.0)
	var low := Vector2(minf(corner.x, far.x), minf(corner.z, far.z))
	return Vector3(anchor.x - low.x, 0.0, anchor.y - low.y)


## Casillas del plano (con `margin` casillas de borde alrededor) llevadas al mapa. Es el terreno que ocupa la casa.
static func footprint(anchor: Vector2i, rot: int, margin := 0) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for j in range(-margin, ROWS + margin):
		for i in range(-margin, COLUMNS + margin):
			cells.append(world_cell(anchor, rot, i, j))
	return cells


## Casillas del mapa donde el plano tiene alguna de las letras dadas.
static func cells_of(anchor: Vector2i, rot: int, letters: String) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for j in ROWS:
		for i in COLUMNS:
			if letters.contains(String(PLAN[j])[i]):
				cells.append(world_cell(anchor, rot, i, j))
	return cells


## Altura del suelo en un punto del modelo (x, z en coordenadas del modelo).
static func height_at(x: float, z: float) -> float:
	if x >= FLOOR_X.x and x <= FLOOR_X.y and z >= FLOOR_Z.x and z <= FLOOR_Z.y:
		return FLOOR_HEIGHT
	if z >= RAMP_Z.x and z <= RAMP_Z.y and x > RAMP_TOP_X and x < RAMP_END_X:
		return DECK_HEIGHT * (RAMP_END_X - x) / (RAMP_END_X - RAMP_TOP_X)
	if x >= DECK_X.x and x <= DECK_X.y and z >= DECK_Z.x and z <= DECK_Z.y:
		return DECK_HEIGHT
	return 0.0
