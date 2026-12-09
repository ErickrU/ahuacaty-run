// Cinta transportadora: flechas (chevrones) que avanzan por la cara superior a
// la velocidad de la cinta. Las coordenadas son locales, así la cinta se puede
// girar en el nivel y las flechas siguen su eje X.
shader_type spatial;

uniform vec4 color_a : source_color = vec4(0.36, 0.4, 0.5, 1.0);
uniform vec4 color_b : source_color = vec4(1.0, 0.85, 0.3, 1.0);
uniform float velocidad = 3.5;
uniform float paso = 1.4;

varying vec3 local;
varying vec3 normal_local;

void vertex() {
	local = VERTEX;
	normal_local = NORMAL;
}

void fragment() {
	float x = local.x - TIME * velocidad;
	// Chevrón: la franja se desplaza hacia atrás cuanto más lejos del centro
	float v = x - abs(local.z) * 0.7 * sign(velocidad);
	float franja = step(0.62, fract(v / paso));
	float arriba = step(0.6, normal_local.y);
	vec3 base = color_a.rgb;
	vec3 flecha = mix(color_a.rgb, color_b.rgb, 0.85);
	ALBEDO = mix(base * 0.85, mix(base, flecha, franja), arriba);
	ROUGHNESS = 0.75;
}
