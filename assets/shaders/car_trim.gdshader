shader_type spatial;
// cull_disabled: many glass, rim and trim faces in the GLBs are wound the wrong way round.
render_mode cull_disabled, specular_schlick_ggx;

uniform float lamp_power : hint_range(0.0, 6.0) = 2.0;
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_col;
varying float v_cls;

void vertex() {
	// vertex colours are sRGB, as the old material read them (vertex_color_is_srgb); COLOR.a is the material class
	v_col = mix(pow((COLOR.rgb + vec3(0.055)) / 1.055, vec3(2.4)), COLOR.rgb / 12.92, lessThan(COLOR.rgb, vec3(0.04045)));
	v_cls = COLOR.a;
}

void fragment() {
	vec3 V = normalize(VIEW);
	vec3 N = normalize(NORMAL);
	float ndotv = clamp(dot(N, V), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 4.0);

	vec3 R = reflect(-V, N);
	vec3 world_r = normalize((INV_VIEW_MATRIX * vec4(R, 0.0)).xyz);
	float ry = world_r.y;
	vec3 sky_ref = mix(vec3(0.08, 0.10, 0.14), vec3(0.78, 0.84, 0.94), smoothstep(-0.2, 0.12, ry));
	sky_ref = mix(sky_ref, vec3(0.32, 0.46, 0.70), smoothstep(0.12, 0.7, ry));

	vec3 out_albedo = v_col;
	float out_metal = 0.0;
	float out_rough = 0.55;
	float out_spec = 0.5;
	vec3 out_emit = vec3(0.0);

	// Material class ID encoded in vertex COLOR.a:
	// 0.00-0.15: Dark rubber tire
	// 0.16-0.20: Satin carbon (body kits)
	// 0.20-0.32: Matte charcoal trim / grille / diffuser
	// 0.33-0.48: Tinted glass cabin
	// 0.49-0.65: Brushed alloy / rim
	// 0.66-0.82: Chrome / exhaust / badge
	// 0.83-1.00: Emissive DRL / lamp
	if (v_cls < 0.155) {
		out_metal = 0.0;
		out_rough = 0.86;
		out_spec = 0.25;
	} else if (v_cls < 0.205) {
		out_metal = 0.18;
		out_rough = 0.32;
		out_spec = 0.65;
		out_emit = sky_ref * (0.015 + 0.10 * fresnel);
	} else if (v_cls < 0.325) {
		out_metal = 0.05;
		out_rough = 0.62;
		out_spec = 0.40;
	} else if (v_cls < 0.485) {
		out_metal = 0.18;
		out_rough = 0.06;
		out_spec = 0.92;
		out_albedo = mix(v_col, vec3(0.04, 0.07, 0.11), 0.35);
		out_emit = sky_ref * (0.12 + 0.50 * fresnel);
	} else if (v_cls < 0.655) {
		out_metal = 0.82;
		out_rough = 0.24;
		out_spec = 0.80;
		out_emit = sky_ref * (0.08 + 0.18 * fresnel);
	} else if (v_cls < 0.825) {
		out_metal = 0.94;
		out_rough = 0.12;
		out_spec = 0.95;
		out_emit = sky_ref * (0.16 + 0.30 * fresnel);
	} else {
		out_metal = 0.0;
		out_rough = 0.10;
		out_spec = 0.85;
		out_emit = v_col * lamp_power;
	}

	ALBEDO = mix(out_albedo, vec3(1.0), flash_amount * 0.65);
	METALLIC = out_metal;
	ROUGHNESS = out_rough;
	SPECULAR = out_spec;
	EMISSION = out_emit + vec3(flash_amount * 0.35);
}
