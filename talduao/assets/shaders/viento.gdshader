shader_type spatial;
render_mode cull_disabled, specular_disabled;

// Pasto y árboles con viento: brisa suave constante y ráfagas que cruzan el mapa por zonas.
// Se mueve la parte alta de cada modelo; la base (tronco, raíz del pasto) queda quieta.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_texture = false;
uniform bool use_vertex_color = true;
uniform vec4 tint : source_color = vec4(1.0);
uniform float model_height = 1.0;   // alto del modelo (espacio del modelo, sin escala)
uniform float still_part = 0.0;     // fracción inferior que no se mueve
uniform float bend_power = 2.0;     // cuánto se concentra el movimiento arriba
uniform float breeze = 0.03;        // brisa constante (unidades del mundo en la punta)
uniform float gust = 0.2;           // empuje máximo de una ráfaga en la punta
uniform vec2 wind_dir = vec2(0.8, 0.6);
uniform float gust_speed = 2.5;     // casillas por segundo
uniform float gust_zone = 0.045;    // tamaño de las zonas (menor = zonas más grandes)
uniform float gust_threshold = 0.55; // por debajo no hay ráfaga: hay zonas en calma
uniform float strength = 1.0;       // multiplicador general (0 = sin viento)

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1, 0)), f.x), mix(hash21(i + vec2(0, 1)), hash21(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 dir = normalize(wind_dir);
	float along = dot(world.xz, dir);
	float zone = vnoise(world.xz * gust_zone - dir * TIME * gust_speed * gust_zone);
	float g = smoothstep(gust_threshold, 1.0, zone);
	float flutter = 0.7 + 0.3 * sin(TIME * 2.6 + along * 0.8);
	float calm = sin(TIME * 1.2 + along * 0.4) * 0.6 + sin(TIME * 2.3 + world.x * 0.9 + world.z * 0.7) * 0.4;
	float push = breeze * calm + gust * g * flutter;
	float h = clamp(VERTEX.y / max(model_height, 0.001), 0.0, 1.0);
	float w = pow(clamp((h - still_part) / max(1.0 - still_part, 0.001), 0.0, 1.0), bend_power);
	vec3 shift = vec3(dir.x, 0.0, dir.y) * push * w * strength;
	VERTEX += inverse(mat3(MODEL_MATRIX)) * shift;
}

void fragment() {
	vec3 color = tint.rgb;
	if (use_texture) {
		color *= texture(albedo_tex, UV).rgb;
	} else if (use_vertex_color) {
		color *= COLOR.rgb;
	}
	ALBEDO = color;
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
}
