// 360-degree stylized horizon ring and low-poly cloud band. Zero texture reads.
// The ring stands beyond the camera's draw distance (260 to 540 m by quality), so every vertex is put on the far plane:
// never clipped, always behind the world. It writes no depth: it draws after the sky (ALPHA) and in mesh order, far to near.
// Vertex colors carry base ridge/skyline/cloud colour (sRGB); alpha < 0.99 marks distant emissive window specks.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never;

uniform vec3 sky_horizon : source_color = vec3(0.84, 0.90, 0.94);
uniform vec3 fog_color : source_color = vec3(0.80, 0.86, 0.90);
uniform vec3 sun_tint : source_color = vec3(1.0, 0.94, 0.84);
uniform float night_amount : hint_range(0.0, 1.0) = 0.0;
uniform float glow : hint_range(0.0, 4.0) = 0.0;
uniform float haze_mix : hint_range(0.0, 1.0) = 0.35;
uniform float is_clouds : hint_range(0.0, 1.0) = 0.0;

varying float local_y;

void vertex() {
	local_y = VERTEX.y;
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	POSITION.z = -POSITION.w;
#else
	POSITION.z = 0.0;
#endif
}

void fragment() {
	ALPHA = 1.0;
	vec3 base = pow(COLOR.rgb, vec3(2.2));
	float is_lit = 1.0 - step(0.99, COLOR.a);
	if (is_clouds > 0.5) {
		vec3 day_col = mix(base * mix(vec3(1.0), sun_tint, 0.25), sky_horizon, 0.25);
		vec3 night_col = mix(sky_horizon * 0.45, fog_color * 0.55, 0.5);
		ALBEDO = mix(mix(day_col, night_col, night_amount), fog_color, haze_mix * 0.65);
	} else {
		float atm = clamp(1.0 - smoothstep(-10.0, 72.0, local_y), 0.0, 1.0);
		vec3 day_tinted = mix(base * mix(vec3(0.85), sun_tint, 0.22), fog_color, mix(haze_mix, 0.62, atm * 0.55));
		vec3 night_tinted = mix(base * vec3(0.20, 0.24, 0.36), fog_color, mix(haze_mix * 0.8, 0.72, atm * 0.5));
		vec3 col = mix(day_tinted, night_tinted, night_amount);
		vec3 window_col = base * (0.35 + glow * 2.1);
		ALBEDO = mix(col, mix(day_tinted * 0.8, window_col, clamp(glow * 0.9, 0.0, 1.0)), is_lit);
	}
}
