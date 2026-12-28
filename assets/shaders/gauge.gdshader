// GDM-34: the two dials of the cockpit (speed, nitro) and the rev strip over them, on one quad. No textures.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform float speed : hint_range(0.0, 1.0) = 0.0;
uniform float nitro : hint_range(0.0, 1.0) = 0.0;
uniform vec3 speed_color : source_color = vec3(1.0, 0.48, 0.1);
uniform vec3 nitro_color : source_color = vec3(0.15, 0.83, 0.95);
uniform float revs : hint_range(0.0, 1.0) = 0.0;
uniform vec3 green : source_color;
uniform vec3 yellow : source_color;
uniform vec3 red : source_color;

float ring(vec2 p, float value, out float lit) {
	float r = length(p);
	float a = atan(p.x, -p.y) / 6.2831853 + 0.5;          // 0..1 clockwise from the bottom
	float open = step(0.12, a) * step(a, 0.88);
	float band = smoothstep(0.30, 0.315, r) * (1.0 - smoothstep(0.40, 0.415, r)) * open;
	lit = step((a - 0.12) / 0.76, value);
	return band;
}

void fragment() {
	vec2 uv = vec2(UV.x * 2.5, UV.y);
	float la;
	float lb;
	float a = ring(uv - vec2(0.62, 0.52), speed, la);
	float b = ring(uv - vec2(1.88, 0.52), nitro, lb);
	vec3 c = vec3(0.012, 0.018, 0.028);
	c = mix(c, mix(vec3(0.05, 0.08, 0.12), speed_color, la), a);
	c = mix(c, mix(vec3(0.05, 0.08, 0.12), nitro_color, lb), b);
	float i = floor(UV.x * 20.0);                                // rev blocks: yellow from the 14th, red from the 18th
	if (UV.y < 0.1 && fract(UV.x * 20.0) > 0.15) {
		vec3 lamp = i >= 17.0 ? red : (i >= 13.0 ? yellow : green);
		c = i < ceil(revs * 20.0) ? lamp : vec3(0.05, 0.08, 0.12);
	}
	ALBEDO = c;
}
