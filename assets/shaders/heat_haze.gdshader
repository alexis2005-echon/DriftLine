// ENV-06: heat haze over the Dirt Rally ground. A slow wobble of the screen, stronger towards the top (the far
// ground) and zero at the bottom, so the cars and the HUD stay steady. Off with Reduced motion and on Low quality.
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform float strength = 0.0026;

void fragment() {
	vec2 uv = SCREEN_UV;
	float k = smoothstep(0.7, 0.05, uv.y);
	float w = sin(uv.y * 90.0 + TIME * 2.2) * 0.6 + sin(uv.y * 37.0 - TIME * 1.3 + uv.x * 6.0) * 0.4;
	uv.x += w * strength * k;
	COLOR = texture(screen_tex, uv);
}
