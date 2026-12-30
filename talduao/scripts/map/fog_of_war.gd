class_name FogOfWar
extends Node
## Mapa oscuro. Lo no descubierto se ve negro; lo descubierto fuera del radio de luz, atenuado;
## dentro del radio de luz, normal. Es una capa a pantalla completa que usa la profundidad de la
## escena para saber qué casilla del mundo hay detrás de cada píxel (así tapa también árboles y rocas).

const SHADER := """
shader_type spatial;
render_mode unshaded, depth_test_disabled, cull_disabled, depth_draw_never;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D explored_tex : filter_linear, repeat_disable;
uniform vec2 map_size;
uniform vec3 player_pos;
uniform float light_radius = 7.0;
uniform float soft_edge = 4.5;
uniform float dim_level = 0.45;
void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}
void fragment() {
	float depth = texture(depth_tex, SCREEN_UV).r;
	vec3 ndc = vec3(SCREEN_UV, depth) * 2.0 - 1.0;
	vec4 view = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	view.xyz /= view.w;
	vec3 world = (INV_VIEW_MATRIX * vec4(view.xyz, 1.0)).xyz;
	float explored = texture(explored_tex, world.xz / map_size).r;
	float light = smoothstep(0.0, 1.0, clamp((light_radius - distance(world.xz, player_pos.xz)) / soft_edge, 0.0, 1.0));  // borde largo y suave, sin círculo marcado
	float visible = max(explored * dim_level, light);
	ALBEDO = vec3(0.03, 0.045, 0.07);
	ALPHA = 1.0 - visible;
}
"""

var light_radius := 7.0
var soft_edge := 4.5  ## ancho (casillas) del borde suave de la luz; sale de la hoja Visual
var _image: Image
var _texture: ImageTexture
var _material := ShaderMaterial.new()
var _quad: MeshInstance3D


func setup(camera: Camera3D, exploration: Exploration, radius: float) -> void:
	light_radius = radius
	if is_instance_valid(_quad):
		_quad.queue_free()  # sin capas apiladas si se llama dos veces
		_quad = null
	_image = Image.create(exploration.size.x, exploration.size.y, false, Image.FORMAT_R8)
	for y in exploration.size.y:
		for x in exploration.size.x:
			if exploration.is_explored(Vector2i(x, y)):
				_image.set_pixel(x, y, Color.WHITE)
	_texture = ImageTexture.create_from_image(_image)
	var shader := Shader.new()
	shader.code = SHADER
	_material.shader = shader
	_material.set_shader_parameter("explored_tex", _texture)
	_material.set_shader_parameter("map_size", Vector2(exploration.size))
	_material.set_shader_parameter("light_radius", radius)
	_material.set_shader_parameter("soft_edge", soft_edge)
	_quad = MeshInstance3D.new()
	_quad.mesh = QuadMesh.new()
	(_quad.mesh as QuadMesh).size = Vector2(2, 2)
	_quad.material_override = _material
	_quad.extra_cull_margin = 16384.0  # nunca se descarta por estar fuera de cuadro
	camera.add_child(_quad)


## Casillas recién descubiertas.
func mark(cells: Array[Vector2i]) -> void:
	if cells.is_empty() or _image == null:
		return
	for cell in cells:
		_image.set_pixel(cell.x, cell.y, Color.WHITE)
	_texture.update(_image)


func follow(player_position: Vector3) -> void:
	_material.set_shader_parameter("player_pos", player_position)
