// Tablero de cuadros calculado en coordenadas del mundo: sirve para la franja
// de salida y la de meta sin necesidad de texturas ni de ajustar UVs.
shader_type spatial;

uniform vec4 color_a : source_color = vec4(0.96, 0.96, 0.98, 1.0);
uniform vec4 color_b : source_color = vec4(0.12, 0.12, 0.16, 1.0);
uniform float escala = 1.0;

varying vec3 pos_mundo;

void vertex() {
	pos_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float cuadro = mod(floor(pos_mundo.x / escala) + floor(pos_mundo.z / escala), 2.0);
	ALBEDO = mix(color_a.rgb, color_b.rgb, cuadro);
	ROUGHNESS = 0.75;
}
