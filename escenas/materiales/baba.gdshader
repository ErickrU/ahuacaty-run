// La "baba" rosa que hay debajo del circuito: un plano subdividido cuyos
// vértices suben y bajan con el tiempo. Caer en ella cuenta como muerte.
shader_type spatial;
render_mode cull_disabled;

uniform vec4 color_a : source_color = vec4(1.0, 0.5, 0.78, 1.0);
uniform vec4 color_b : source_color = vec4(0.92, 0.22, 0.6, 1.0);
uniform float amplitud = 0.35;
uniform float velocidad = 0.8;

varying float altura;

void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = sin(p.x * 0.35 + TIME * velocidad) * cos(p.z * 0.3 - TIME * velocidad * 0.7)
		+ 0.4 * sin(p.x * 0.9 - TIME * velocidad * 1.3 + p.z * 0.5);
	VERTEX.y += h * amplitud;
	altura = h * 0.5 + 0.5;
}

void fragment() {
	ALBEDO = mix(color_b.rgb, color_a.rgb, altura);
	ROUGHNESS = 0.45;
	SPECULAR = 0.35;
	EMISSION = color_a.rgb * 0.12;
}
