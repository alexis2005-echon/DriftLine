// ENV-04: building walls with a procedural window grid. By day the windows are darker panes; at dusk and night about
// half of them are lit, and a few flicker. The instance colour is the wall colour. No textures.
shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform float lit : hint_range(0.0, 1.0) = 0.0;
uniform vec3 window_color : source_color = vec3(1.0, 0.78, 0.42);
uniform float snow : hint_range(0.0, 1.0) = 0.0;   // ENV-16: white roofs
uniform vec2 cell_size = vec2(2.8, 3.3);

varying vec3 world_pos;
varying vec3 world_normal;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 base = pow(COLOR.rgb, vec3(2.2));   // instance colours are authored as sRGB
	float side = 1.0 - step(0.5, abs(world_normal.y));            // vertical faces only
	float along = abs(world_normal.x) > abs(world_normal.z) ? world_pos.z : world_pos.x;
	vec2 uv = vec2(along, world_pos.y) / cell_size;
	vec2 id = floor(uv);
	vec2 f = fract(uv);
	float pane = step(0.22, f.x) * step(f.x, 0.78) * step(0.28, f.y) * step(f.y, 0.72) * side;
	float on = step(0.5, hash21(id + 3.1));
	float flicker = step(0.96, hash21(id * 1.7 + 9.0)) * step(0.0, sin(TIME * 6.0 + hash21(id) * 40.0));
	float glow = pane * on * (1.0 - flicker) * lit;
	ALBEDO = mix(base, base * 0.4, pane * (1.0 - glow));
	ALBEDO = mix(ALBEDO, vec3(0.84, 0.90, 0.96), snow * step(0.5, world_normal.y));
	ROUGHNESS = 1.0;
	EMISSION = window_color * glow * 1.6;
}
