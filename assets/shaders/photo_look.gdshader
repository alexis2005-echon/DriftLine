shader_type canvas_item;
// UI-26 photo mode: the look, and a soft background around the car. Blurring reads the mipmaps of the screen copy: no extra passes.
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 lift : source_color = vec3(0.0);
uniform float sat = 1.0;
uniform float contrast = 1.0;
uniform float grain = 0.0;
uniform float lod = 0.0;         // 0 = sharp everywhere
uniform vec2 centre = vec2(0.5); // the car on the screen, 0..1
uniform vec2 reach = vec2(0.3, 0.2);

void fragment() {
	vec3 c = textureLod(screen, SCREEN_UV, 0.0).rgb;
	if (lod > 0.0) {
		float k = smoothstep(0.75, 1.5, length((SCREEN_UV - centre) / reach));
		if (k > 0.0) {
			float l = lod * k;
			vec2 px = SCREEN_PIXEL_SIZE * exp2(l) * 0.8;
			c = (textureLod(screen, SCREEN_UV + px * vec2(1.0, 0.4), l).rgb + textureLod(screen, SCREEN_UV + px * vec2(-1.0, -0.4), l).rgb
				+ textureLod(screen, SCREEN_UV + px * vec2(-0.4, 1.0), l).rgb + textureLod(screen, SCREEN_UV + px * vec2(0.4, -1.0), l).rgb) * 0.25;
		}
	}
	float g = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(g), c, sat);
	c = (c - 0.5) * contrast + 0.5;
	c = lift * (1.0 - c) + c * tint;
	c += (fract(sin(dot(floor(FRAGCOORD.xy), vec2(12.9898, 78.233))) * 43758.5453) - 0.5) * grain;
	COLOR = vec4(clamp(c, 0.0, 1.0), 1.0);
}
