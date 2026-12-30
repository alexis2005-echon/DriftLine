// GDM-15 / GDM-19: the screen edges while the slingshot pulls (cyan streaks of air) and while the headlights are off (dark).
shader_type canvas_item;

uniform float sling = 0.0;
uniform float dark = 0.0;
uniform float slow = 0.0;   // Speedbreaker: soft cool radial vignette
uniform vec4 air : source_color = vec4(0.33, 0.78, 0.94, 1.0);

void fragment() {
	vec2 p = UV - 0.5;
	float d = length(p * vec2(1.0, 0.86)) * 2.0;
	float edge = smoothstep(0.62, 1.25, d);
	float a = atan(p.y, p.x);
	float ray = 0.55 + 0.45 * sin(a * 26.0 + sin(a * 9.0) * 2.0) * sin(d * 9.0 - TIME * 16.0);
	float s = edge * ray * sling * 0.55;
	float k = smoothstep(0.45, 1.3, d) * dark * 0.62;
	float v = smoothstep(0.55, 1.3, d) * slow * 0.42;
	float total = s + k + v;
	vec3 tint = mix(vec3(0.01, 0.02, 0.05), air.rgb, s / max(s + k, 0.001));
	tint = mix(tint, vec3(0.04, 0.12, 0.2), v / max(total, 0.001));
	COLOR = vec4(tint, clamp(total, 0.0, 1.0));
}
