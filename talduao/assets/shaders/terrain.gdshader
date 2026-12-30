shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

// Suelo continuo con bordes moteados. Mismos uniforms que usa iso_map.gd.
uniform sampler2D grass_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D mix_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D dirt_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D splat_tex : filter_linear, repeat_disable;

uniform vec2 map_size = vec2(80.0, 80.0);
uniform float tile_size = 4.0;
uniform float edge_wobble = 0.38;
uniform float speckle_spread = 0.78;
uniform float speckle_contrast = 2.2;
uniform float edge_tint = 0.42;
uniform float tint_strength = 0.16;      // variación macro más visible

// Ajustes de paleta para un bosque más cohesivo
uniform float grass_desat = 0.32;        // reduce el verde neón (0 = original, 1 = gris)
uniform vec3 grass_tint : source_color = vec3(0.76, 0.84, 0.68);     // oliva bosque
uniform vec3 dry_patch_tint : source_color = vec3(0.78, 0.72, 0.50); // pasto seco / musgo
uniform vec3 dirt_tint : source_color = vec3(0.86, 0.78, 0.68);      // tierra más cálida
uniform float edge_ao = 0.22;            // oscurecimiento suave en bordes del camino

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
	float variation = smoothstep(0.32, 0.68, fbm(wp * 0.14));

	float field = texture(splat_tex, wp / map_size).r;
	float t = field + (fbm(wp * 1.25) - 0.5) * edge_wobble;

	float n = 0.5 * vnoise(wp * 11.0) + 0.5 * vnoise(wp * 27.0);
	n = clamp((n - 0.5) * speckle_contrast + 0.5, 0.0, 1.0);
	float thr = 0.5 + (n - 0.5) * speckle_spread;
	float mask = smoothstep(thr - 0.025, thr + 0.025, t);

	vec3 grass = sample_varied(grass_tex, uv, variation);
	vec3 soil = sample_varied(dirt_tex, uv, variation) * dirt_tint;
	vec3 trans = sample_varied(mix_tex, uv, variation) * mix(grass_tint, dirt_tint, 0.5);

	// Desaturar y llevar el césped a un verde bosque/oliva
	float g_lum = dot(grass, vec3(0.299, 0.587, 0.114));
	grass = mix(grass, vec3(g_lum), grass_desat) * grass_tint;

	// Parches suaves de pasto seco / hojarasca para romper la monotonía
	float dry_patch = smoothstep(0.50, 0.78, fbm(wp * 0.095 + vec2(17.3, 9.1)));
	grass *= mix(vec3(1.0), dry_patch_tint, dry_patch * 0.55);

	vec3 col = mix(grass, soil, mask);

	// Mezcla de borde + falso AO (sombra de desnivel entre pasto y tierra)
	float edge = 1.0 - smoothstep(0.0, 0.36, abs(t - 0.5));
	col = mix(col, trans, edge * edge_tint);
	col *= 1.0 - edge * edge_ao;

	// Variación macro de luz/humedad en el terreno
	float macro_a = fbm(wp * 0.055) - 0.5;
	float macro_b = fbm(wp * 0.23 + vec2(4.2, -7.8)) - 0.5;
	float tint = 1.0 + macro_a * tint_strength * 2.0 + macro_b * 0.09;

	ALBEDO = clamp(col * tint, 0.0, 1.0);
	ROUGHNESS = 1.0;
}
