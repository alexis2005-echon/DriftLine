// GDM-25: rain. One mesh of unit-cube streaks that wraps round the camera, so it is a single draw call and never runs out.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 box = vec3(34.0, 20.0, 44.0);
uniform float t = 0.0;
uniform float fall = 21.0;
uniform vec3 wind = vec3(0.0);        // how the camera moves (m/s): the lines lean into it
uniform vec4 tint : source_color = vec4(0.80, 0.88, 0.96, 0.55);

varying float v_fade;

void vertex() {
	vec3 cam = CAMERA_POSITION_WORLD;
	vec3 p = VERTEX * box + vec3(0.0, -fall * t, 0.0) - cam;
	p = mod(p, box) - box * 0.5;
	vec3 dir = normalize(vec3(-wind.x, -fall, -wind.z));
	vec3 to_eye = normalize(-p + vec3(0.0001));
	vec3 side = normalize(cross(dir, to_eye));
	p += dir * (UV.y - 0.5) * 1.1 + side * (UV.x - 0.5) * 0.04;
	v_fade = smoothstep(1.5, 4.0, length(p)) * (1.0 - smoothstep(box.z * 0.36, box.z * 0.5, length(p.xz)));
	VERTEX = p + cam;
}

void fragment() {
	ALBEDO = tint.rgb;
	ALPHA = tint.a * v_fade * sin(UV.y * PI);
}
