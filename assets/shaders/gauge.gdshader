// GDM-34: procedural cockpit gauges, status screens, turbo dial & police radio. Zero textures.
// mode: 0 = twin analog (tach + speedo), 1 = center tach + flanking arcs, 2 = wide digital race/electric/kart,
//       3 = Car & Tyres bar screen with 7-seg %, 4 = Car & Tyres twin analog dials, 5 = round turbo dial, 6 = police radio.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform int mode = 0;
uniform float speed : hint_range(0.0, 1.0) = 0.0;
uniform float revs : hint_range(0.0, 1.0) = 0.0;
uniform float turbo : hint_range(-1.0, 1.0) = -1.0;
uniform float health : hint_range(-1.0, 1.0) = -1.0;
uniform float tyres : hint_range(-1.0, 1.0) = -1.0;
uniform float nitro : hint_range(0.0, 1.0) = 0.0;
uniform int nitro_shots = 0;
uniform float gear_flash : hint_range(0.0, 1.0) = 0.0;
uniform float police_phase = 0.0;

uniform vec3 dial_bg : source_color = vec3(0.03, 0.04, 0.06);
uniform vec3 accent : source_color = vec3(0.85, 0.30, 0.15);
uniform vec3 green : source_color = vec3(0.24, 0.82, 0.44);
uniform vec3 yellow : source_color = vec3(0.95, 0.78, 0.18);
uniform vec3 red : source_color = vec3(0.92, 0.22, 0.18);
uniform vec3 red_text : source_color = vec3(0.96, 0.32, 0.28);
uniform vec3 nitro_color : source_color = vec3(0.18, 0.78, 0.98);

// Segment distance for crisp dial needles and 7-segment bars
float seg_dist(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a, ba = b - a;
	float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
	return length(pa - ba * h);
}

// 7-segment digit (0..9) in local [0,1]x[0,1] UV (y=0 top, y=1 bottom)
float digit7(vec2 uv, int d) {
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) return 0.0;
	// bitmask: a=top, b=tr, c=br, d=bot, e=bl, f=tl, g=mid
	int mask = 0;
	if (d == 0) mask = 63;
	else if (d == 1) mask = 6;
	else if (d == 2) mask = 91;
	else if (d == 3) mask = 79;
	else if (d == 4) mask = 102;
	else if (d == 5) mask = 109;
	else if (d == 6) mask = 125;
	else if (d == 7) mask = 7;
	else if (d == 8) mask = 127;
	else if (d == 9) mask = 111;
	float w = 0.095;
	float hit = 0.0;
	if ((mask & 1) != 0)  hit = max(hit, smoothstep(w, w * 0.5, seg_dist(uv, vec2(0.18, 0.10), vec2(0.82, 0.10))));
	if ((mask & 2) != 0)  hit = max(hit, smoothstep(w, w * 0.5, seg_dist(uv, vec2(0.84, 0.14), vec2(0.84, 0.48))));
	if ((mask & 4) != 0)  hit = max(hit, smoothstep(w, w * 0.5, seg_dist(uv, vec2(0.84, 0.52), vec2(0.84, 0.86))));
	if ((mask & 8) != 0)  hit = max(hit, smoothstep(w, w * 0.5, seg_dist(uv, vec2(0.18, 0.90), vec2(0.82, 0.90))));
	if ((mask & 16) != 0) hit = max(hit, smoothstep(w, w * 0.5, seg_dist(uv, vec2(0.16, 0.52), vec2(0.16, 0.86))));
	if ((mask & 32) != 0) hit = max(hit, smoothstep(w, w * 0.5, seg_dist(uv, vec2(0.16, 0.14), vec2(0.16, 0.48))));
	if ((mask & 64) != 0) hit = max(hit, smoothstep(w, w * 0.5, seg_dist(uv, vec2(0.20, 0.50), vec2(0.80, 0.50))));
	return hit;
}

float draw_pct(vec2 uv, float val) {
	int p = int(clamp(ceil(val * 100.0), 0.0, 100.0));
	int d0 = p / 100;
	int d1 = (p / 10) % 10;
	int d2 = p % 10;
	float m = 0.0;
	if (d0 > 0) m = max(m, digit7((uv - vec2(0.0, 0.0)) * vec2(3.2, 1.0), d0));
	if (p >= 10) m = max(m, digit7((uv - vec2(0.32, 0.0)) * vec2(3.2, 1.0), d1));
	m = max(m, digit7((uv - vec2(0.64, 0.0)) * vec2(3.2, 1.0), d2));
	return m;
}

// Same colour steps as SpeedGauge._readout
vec3 state_col(float share) {
	return share > 0.5 ? green : (share > 0.3 ? yellow : red_text);
}

// Round analog dial with ticks, optional redline arc, and needle
vec3 draw_dial(vec3 base, vec2 p, float rad, float val, vec3 face, vec3 needle_col, bool has_redline) {
	float r = length(p) / rad;
	if (r > 1.06) return base;
	vec3 c = base;
	// Rim bezel
	float rim = smoothstep(1.06, 1.01, r) * smoothstep(0.90, 0.94, r);
	c = mix(c, vec3(0.42, 0.45, 0.50), rim);
	if (r <= 0.93) {
		c = face;
		// Clockwise angle from bottom: 0..1
		float a = atan(p.x, -p.y) / 6.2831853 + 0.5;
		bool in_arc = a >= 0.12 && a <= 0.88;
		// Tick marks around outer ring
		float ticks = fract((a - 0.12) / 0.76 * 12.0);
		if (in_arc && r > 0.74 && r < 0.88 && (ticks < 0.14 || ticks > 0.86)) {
			vec3 tk = (has_redline && a > 0.74) ? red : (face.r > 0.5 ? vec3(0.12) : vec3(0.84, 0.86, 0.90));
			c = tk;
		}
		if (has_redline && a > 0.74 && a <= 0.88 && r > 0.82 && r < 0.89) {
			c = red;
		}
		// Needle pointing to val (0..1 mapped across 0.12..0.88)
		float na = (0.12 + clamp(val, 0.0, 1.0) * 0.76 - 0.5) * 6.2831853;
		vec2 dir = vec2(sin(na), -cos(na));
		float nd = seg_dist(p / rad, -dir * 0.14, dir * 0.76);
		c = mix(c, needle_col, smoothstep(0.042, 0.022, nd));
		// Center pin
		c = mix(c, vec3(0.25, 0.27, 0.30), smoothstep(0.12, 0.09, r));
	}
	return c;
}

vec3 draw_nitro_pips(vec3 c, vec2 uv, vec2 pos, vec2 sz) {
	if (nitro_shots <= 0) return c;
	vec2 q = (uv - pos) / sz;
	if (q.x < 0.0 || q.x > 1.0 || q.y < 0.0 || q.y > 1.0) return c;
	float n = float(nitro_shots);
	float cell = q.x * n;
	float idx = floor(cell);
	float fx = fract(cell);
	if (fx > 0.14 && fx < 0.86 && q.y > 0.15 && q.y < 0.85) {
		float filled = step((idx + 0.5) / n, nitro + 0.001);
		c = mix(vec3(0.12, 0.16, 0.22), nitro_color, filled);
	}
	return c;
}

void fragment() {
	vec3 c = dial_bg;

	if (mode == 0) {
		// Twin analog dials: tach left, speedo right, nitro pips top-center
		vec2 p = vec2(UV.x * 2.2, UV.y);
		c = draw_dial(c, p - vec2(0.56, 0.52), 0.44, revs, dial_bg * 1.15, accent, true);
		c = draw_dial(c, p - vec2(1.64, 0.52), 0.44, speed, dial_bg * 1.15, accent, false);
		c = draw_nitro_pips(c, UV, vec2(0.42, 0.08), vec2(0.16, 0.10));
	} else if (mode == 1) {
		// Center large tach + flanking side bars (sport_import / supercar)
		vec2 p = vec2(UV.x * 2.2, UV.y);
		c = draw_dial(c, p - vec2(1.10, 0.54), 0.44, revs, dial_bg * 1.1, accent, true);
		// Left speed arc bar
		vec2 pl = p - vec2(0.36, 0.62);
		float rl = length(pl);
		if (rl > 0.22 && rl < 0.30 && pl.x < 0.05) {
			float frac = clamp((0.28 - pl.y) / 0.56, 0.0, 1.0);
			c = mix(vec3(0.10, 0.13, 0.18), accent, step(frac, speed));
		}
		// Top rev shift strip
		if (UV.y > 0.04 && UV.y < 0.11 && UV.x > 0.28 && UV.x < 0.72) {
			float t = (UV.x - 0.28) / 0.44;
			float i = floor(t * 12.0);
			if (fract(t * 12.0) > 0.18) {
				vec3 lc = i >= 10.0 ? red : (i >= 7.0 ? yellow : green);
				c = i < ceil(revs * 12.0) ? lc : vec3(0.08, 0.10, 0.14);
			}
		}
		c = draw_nitro_pips(c, UV, vec2(0.76, 0.78), vec2(0.18, 0.10));
	} else if (mode == 2) {
		// Wide digital race / hypercar / electric / kart display
		float border = step(0.03, UV.x) * step(UV.x, 0.97) * step(0.05, UV.y) * step(UV.y, 0.95);
		c = mix(accent * 0.55, dial_bg, border);
		// Top 20-block rev / power strip
		if (UV.y > 0.10 && UV.y < 0.22 && UV.x > 0.07 && UV.x < 0.93) {
			float t = (UV.x - 0.07) / 0.86;
			float i = floor(t * 20.0);
			if (fract(t * 20.0) > 0.16) {
				vec3 lc = i >= 17.0 ? red : (i >= 13.0 ? yellow : green);
				c = i < ceil(revs * 20.0) ? lc : vec3(0.08, 0.11, 0.16);
			}
		}
		// Subtle gear box highlight on left when shifting
		if (gear_flash > 0.01 && UV.x > 0.09 && UV.x < 0.28 && UV.y > 0.34 && UV.y < 0.82) {
			c = mix(c, yellow * 0.45, gear_flash);
		}
		c = draw_nitro_pips(c, UV, vec2(0.70, 0.74), vec2(0.22, 0.12));
	} else if (mode == 3) {
		// Status screen: Car health (top) + Tyres (bottom) with 7-seg %
		float b = step(0.04, UV.x) * step(UV.x, 0.96) * step(0.06, UV.y) * step(UV.y, 0.94);
		c = mix(accent * 0.5, vec3(0.025, 0.032, 0.048), b);
		if (health >= 0.0) {
			vec3 hc = state_col(health);
			if (UV.x > 0.09 && UV.x < 0.91 && UV.y > 0.33 && UV.y < 0.44) {
				float f = (UV.x - 0.09) / 0.82;
				c = f <= clamp(health, 0.0, 1.0) ? hc : vec3(0.12, 0.14, 0.18);
			}
			// Small label block + 7-seg percentage
			if (UV.x > 0.09 && UV.x < 0.26 && UV.y > 0.16 && UV.y < 0.25) c = vec3(0.78, 0.82, 0.88);
			float d = draw_pct((UV - vec2(0.62, 0.12)) / vec2(0.29, 0.17), health);
			c = mix(c, vec3(0.92, 0.95, 0.98), d);
		}
		if (tyres >= 0.0) {
			vec3 tc = state_col(tyres);
			if (UV.x > 0.09 && UV.x < 0.91 && UV.y > 0.76 && UV.y < 0.87) {
				float f = (UV.x - 0.09) / 0.82;
				c = f <= clamp(tyres, 0.0, 1.0) ? tc : vec3(0.12, 0.14, 0.18);
			}
			if (UV.x > 0.09 && UV.x < 0.32 && UV.y > 0.59 && UV.y < 0.68) c = vec3(0.78, 0.82, 0.88);
			float d = draw_pct((UV - vec2(0.62, 0.55)) / vec2(0.29, 0.17), tyres);
			c = mix(c, vec3(0.92, 0.95, 0.98), d);
		}
	} else if (mode == 4) {
		// Twin analog Car & Tyres dials (classic / muscle)
		vec2 p = vec2(UV.x * 2.0, UV.y);
		if (health >= 0.0) {
			c = draw_dial(c, p - vec2(0.50, 0.50), 0.44, health, vec3(0.04, 0.05, 0.07), state_col(health), false);
		}
		if (tyres >= 0.0) {
			c = draw_dial(c, p - vec2(1.50, 0.50), 0.44, tyres, vec3(0.04, 0.05, 0.07), state_col(tyres), false);
		}
	} else if (mode == 5) {
		// Round turbo boost dial
		c = draw_dial(c, UV - vec2(0.5, 0.5), 0.46, max(turbo, 0.0), vec3(0.03, 0.04, 0.06), green, true);
	} else if (mode == 6) {
		// Police dash radio screen (with subtle waveform + flashing blue/red header)
		float b = step(0.04, UV.x) * step(UV.x, 0.96) * step(0.06, UV.y) * step(UV.y, 0.94);
		c = mix(vec3(0.18, 0.22, 0.28), vec3(0.03, 0.06, 0.14), b);
		// Signal wave across middle
		float wave = 0.52 + 0.14 * sin(UV.x * 16.0 + police_phase * 6.28) * sin(UV.x * 3.14159);
		c = mix(c, vec3(0.28, 0.72, 1.0), smoothstep(0.035, 0.012, abs(UV.y - wave)) * b);
		// Top status bar
		if (UV.y > 0.12 && UV.y < 0.22 && UV.x > 0.10 && UV.x < 0.90) {
			c = UV.x < 0.5 ? mix(vec3(0.12, 0.24, 0.55), vec3(0.2, 0.55, 1.0), police_phase)
			               : mix(vec3(0.45, 0.10, 0.12), red, 1.0 - police_phase);
		}
	} else if (mode == 7) {
		// Under-roof police red & blue flasher strip (1 draw call for both lamps)
		c = vec3(0.06, 0.07, 0.09);
		bool left_lamp = UV.x > 0.04 && UV.x < 0.42 && UV.y > 0.18 && UV.y < 0.82;
		bool right_lamp = UV.x > 0.58 && UV.x < 0.96 && UV.y > 0.18 && UV.y < 0.82;
		if (left_lamp) {
			float on = police_phase < 0.0 ? 0.12 : (0.18 + 0.82 * police_phase);
			c = vec3(1.0, 0.14, 0.10) * on;
		} else if (right_lamp) {
			float on = police_phase < 0.0 ? 0.12 : (0.18 + 0.82 * (1.0 - police_phase));
			c = vec3(0.14, 0.42, 1.0) * on;
		}
	}

	ALBEDO = c;
}
