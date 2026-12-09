// Disco giratorio: sectores de dos colores, como un caramelo. Coordenadas
// locales, así giran con el disco.
shader_type spatial;

uniform vec4 color_a : source_color = vec4(1.0, 0.55, 0.75, 1.0);
uniform vec4 color_b : source_color = vec4(0.98, 0.95, 0.9, 1.0);
uniform int sectores = 8;

varying vec3 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	float ang = atan(local.z, local.x) + PI;
	float s = floor(ang / TAU * float(sectores));
	float f = mod(s, 2.0);
	ALBEDO = mix(color_a.rgb, color_b.rgb, f);
	ROUGHNESS = 0.7;
}
