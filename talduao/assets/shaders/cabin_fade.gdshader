shader_type spatial;
render_mode cull_disabled;
// Material de la casa (techo, paredes y puerta) que desaparece cuando el héroe está adentro (en un instante se ve punteado).
// La transparencia es punteada (se descartan píxeles en una trama fija): no depende del orden de dibujo,
// así que el piso y los muebles se ven bien a través de las paredes.

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_vertex_color = false;
uniform float fade : hint_range(0.0, 1.0) = 0.0;  // 0 = opaco, 1 = lo más transparente
uniform float visible_part : hint_range(0.0, 1.0) = 0.0;  // fracción de píxeles que quedan con fade = 1 (0: desaparece del todo)
uniform bool whole = false;  // true: se desvanece todo el objeto (techo, puerta)
// Zona que no se desvanece (coordenadas del modelo): lo que está bajo keep_below de alto y el interior
// (piso, mesa). Las paredes quedan fuera de este rectángulo, justo en su borde.
uniform float keep_below = 0.95;
uniform vec2 keep_min = vec2(-2.58, -0.92);
uniform vec2 keep_max = vec2(0.99, 2.39);

varying vec3 model_position;

const float BAYER[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

void vertex() {
	model_position = VERTEX;
}

void fragment() {
	vec3 color = texture(albedo_texture, UV).rgb;
	if (use_vertex_color) {
		color *= COLOR.rgb;
	}
	ALBEDO = color;
	ROUGHNESS = 1.0;
	if (fade > 0.0) {
		bool keep = !whole && (model_position.y < keep_below || (model_position.x > keep_min.x && model_position.x < keep_max.x && model_position.z > keep_min.y && model_position.z < keep_max.y));
		if (!keep) {
			ivec2 cell = ivec2(FRAGCOORD.xy * 0.5) & ivec2(3);
			float threshold = (BAYER[cell.y * 4 + cell.x] + 0.5) / 16.0;
			float kept = mix(1.0, visible_part, fade);
			if (threshold >= kept) {
				discard;
			}
		}
	}
}
