// Cutscene finish: vignette, black bars' fade, flash, a sideways smear for whip cuts and the two-tone freeze frame.
shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform float duo = 0.0;
uniform vec3 duo_hi : source_color = vec3(1.0, 0.48, 0.1);
uniform vec3 duo_lo : source_color = vec3(0.08, 0.12, 0.18);
uniform float flash = 0.0;
uniform float blur = 0.0;
uniform float black = 0.0;
uniform float sat = 1.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 c = texture(screen, uv).rgb;
	if (blur > 0.01) {
		c = vec3(0.0);
		for (int i = 0; i < 12; i++) {
			c += texture(screen, uv + vec2((float(i) / 11.0 - 0.5) * 0.45 * blur, 0.0)).rgb;
		}
		c /= 12.0;
	}
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(l), c, sat);
	vec2 q = uv - 0.5;
	c *= 1.0 - smoothstep(0.32, 0.85, length(q * vec2(0.85, 1.0))) * 0.5;
	if (duo > 0.0) {
		float k = smoothstep(0.02, 0.75, l);
		k = floor(k * 5.0 + 0.5) / 5.0;
		c = mix(c, mix(duo_lo, duo_hi, k * 0.85), duo);
	}
	c = mix(c, vec3(1.0), flash * 0.9);
	COLOR = vec4(c * (1.0 - black), 1.0);
}
