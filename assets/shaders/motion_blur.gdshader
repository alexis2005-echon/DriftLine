// High-graphics optional effect: mild radial edge-masked motion blur.
// Placed on a CanvasLayer below the HUD so the player's car, road ahead, and HUD stay sharp.
// Zero cost when off or slow (CanvasLayer.visible = false).
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform float strength : hint_range(0.0, 0.03) = 0.0;
uniform vec2 focus = vec2(0.5, 0.44);

void fragment() {
	vec2 d = (SCREEN_UV - focus) * vec2(0.92, 1.18);
	float mask = smoothstep(0.36, 0.96, length(d));
	if (strength <= 0.0005 || mask <= 0.001) {
		COLOR = texture(screen_tex, SCREEN_UV);
	} else {
		vec2 step_uv = (SCREEN_UV - focus) * (strength * mask);
		vec3 c = texture(screen_tex, SCREEN_UV).rgb * 0.30
			+ texture(screen_tex, SCREEN_UV - step_uv * 0.33).rgb * 0.27
			+ texture(screen_tex, SCREEN_UV - step_uv * 0.67).rgb * 0.24
			+ texture(screen_tex, SCREEN_UV - step_uv).rgb * 0.19;
		COLOR = vec4(c, 1.0);
	}
}
