// ENV-06: waving chequered flag at the finish of the Closed Circuit. Vertex wave, no textures.
shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform vec3 color_a : source_color = vec3(0.96, 0.96, 0.95);
uniform vec3 color_b : source_color = vec3(0.05, 0.05, 0.06);
uniform float wave_speed = 7.0;

void vertex() {
	float k = clamp(UV.x, 0.0, 1.0);            // the pole side (u = 0) stays still
	VERTEX.y += sin(UV.x * 7.0 - TIME * wave_speed) * 0.11 * k;
	VERTEX.z += cos(UV.x * 5.0 - TIME * wave_speed * 0.8) * 0.12 * k;
}

void fragment() {
	vec2 c = floor(UV * vec2(6.0, 4.0));
	float chk = mod(c.x + c.y, 2.0);
	ALBEDO = mix(color_a, color_b, chk);
	ROUGHNESS = 1.0;
}
