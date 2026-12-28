class_name MapView
extends Control
## Mapa completo (tecla M). Se dibuja girado 45° para que coincida con la cámara del juego:
## un rombo con la esquina (0, 0) arriba, el este a la derecha, el sur abajo y el oeste a la izquierda.
## Muestra solo lo explorado, tu posición, cofres y santuarios descubiertos. Sin hostiles ni jugadores.

const CELL := 5.6  # píxeles por casilla
const COLORS := {"#": Color("3a3d46"), "T": Color("1f5a2a"), "R": Color("7d8088"), ".": Color("5da34a"), ",": Color("b58b5a")}

var _map: IsoMap
var _exploration: Exploration
var _player: Player
var _chests: Array = []
var _points: Array = []
var _texture: ImageTexture
var _drawn_revision := -1
var _timer := 0.0


func setup(map: IsoMap, exploration: Exploration, player: Player, chests: Array, points: Array) -> void:
	_map = map
	_exploration = exploration
	_player = player
	_chests = chests
	_points = points
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var side := Vector2.ONE * (Vector2(map.size).length() * CELL / sqrt(2.0))  # el rombo entra justo
	set_anchors_preset(Control.PRESET_CENTER)
	offset_left = -side.x / 2.0
	offset_right = side.x / 2.0
	offset_top = -side.y / 2.0 + 12.0
	offset_bottom = side.y / 2.0 + 12.0


## Punto del mundo (x, z en casillas) -> posición en este panel.
func to_panel(world_xz: Vector2) -> Vector2:
	var centered := (world_xz - Vector2(_map.size) / 2.0) * CELL
	return size / 2.0 + centered.rotated(PI / 4.0)


func _process(delta: float) -> void:
	_timer -= delta
	if visible and _timer <= 0.0:
		_timer = 0.2
		queue_redraw()


func _rebuild_texture() -> void:
	var image := Image.create(_map.size.x, _map.size.y, false, Image.FORMAT_RGBA8)
	for y in _map.size.y:
		for x in _map.size.x:
			if _exploration.is_explored(Vector2i(x, y)):
				image.set_pixel(x, y, COLORS.get(_map.terrain_at(Vector2i(x, y)), Color.GRAY))
	_texture = ImageTexture.create_from_image(image)
	_drawn_revision = _exploration.revision


func _draw() -> void:
	if _map == null:
		return
	if _exploration.revision != _drawn_revision:
		_rebuild_texture()
	var corners := PackedVector2Array([
		to_panel(Vector2(0, 0)), to_panel(Vector2(_map.size.x, 0)),
		to_panel(Vector2(_map.size)), to_panel(Vector2(0, _map.size.y)),
	])
	draw_colored_polygon(corners, Color(0, 0, 0, 0.96))
	draw_set_transform(size / 2.0, PI / 4.0, Vector2.ONE)
	draw_texture_rect(_texture, Rect2(-Vector2(_map.size) * CELL / 2.0, Vector2(_map.size) * CELL), false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for chest: Chest in _chests:
		if _exploration.is_explored(chest.cell):
			draw_circle(to_panel(Vector2(chest.cell) + Vector2(0.5, 0.5)), CELL * 0.6, Color("e0a030"))
	for point: SavePoint in _points:
		if _exploration.is_explored(point.cell):
			draw_circle(to_panel(Vector2(point.cell) + Vector2(0.5, 0.5)), CELL * 0.8, Color("ffe08a") if point.active else Color("c9c9d6"))
	var me := to_panel(Vector2(_player.position.x, _player.position.z))
	draw_circle(me, CELL * 1.0, Color.WHITE)
	draw_circle(me, CELL * 0.7, Color("2f6fd6"))
	corners.append(corners[0])
	draw_polyline(corners, Color("c9c9d6"), 2.0)
	draw_string(ThemeDB.fallback_font, Vector2(8, 22), "%s    M: cerrar" % _map.map_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 16)
