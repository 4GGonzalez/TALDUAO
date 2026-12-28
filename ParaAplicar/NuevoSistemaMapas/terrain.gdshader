shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
// Suelo continuo: mezcla Pasto, TierraPasto (transición) y Tierra según un mapa
// de 1 píxel por casilla (splat_tex: R = 0 pasto, 1 tierra). Sin cuadrícula visible.

uniform sampler2D grass_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D mix_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D dirt_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D splat_tex : filter_linear, repeat_disable;

uniform vec2 map_size = vec2(80.0, 80.0);
uniform float tile_size = 4.0;       // unidades de mundo por repetición de textura
uniform float edge_noise = 0.45;     // qué tan irregulares son los bordes del camino
uniform float tint_strength = 0.10;  // variación suave de brillo (rompe la repetición)

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 3; i++) {
		v += a * vnoise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v / 0.875;
}

// Dos muestras de la misma textura (la segunda rotada y a otra escala), mezcladas
// con ruido de baja frecuencia: evita que se note que la textura se repite.
vec3 sample_varied(sampler2D tex, vec2 uv, float m) {
	mat2 rot = mat2(vec2(0.696, 0.717), vec2(-0.717, 0.696));
	vec3 a = texture(tex, uv).rgb;
	vec3 b = texture(tex, rot * uv * 0.73 + vec2(0.31, 0.77)).rgb;
	return mix(a, b, m);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 wp = world_pos.xz;
	vec2 uv = wp / tile_size;
	float variation = smoothstep(0.35, 0.65, fbm(wp * 0.15));

	// cuánta tierra hay aquí (0 pasto, 1 tierra), con bordes irregulares
	float dirt = texture(splat_tex, wp / map_size).r;
	dirt += (fbm(wp * 1.3) - 0.5) * edge_noise;
	dirt = smoothstep(0.25, 0.75, clamp(dirt, 0.0, 1.0));

	vec3 grass = sample_varied(grass_tex, uv, variation);
	vec3 trans = sample_varied(mix_tex, uv, variation);
	vec3 soil = sample_varied(dirt_tex, uv, variation);
	vec3 col = dirt < 0.5 ? mix(grass, trans, dirt * 2.0) : mix(trans, soil, (dirt - 0.5) * 2.0);

	float tint = 1.0 + (fbm(wp * 0.07) - 0.5) * tint_strength * 2.0;
	ALBEDO = col * tint;
	ROUGHNESS = 1.0;
}
