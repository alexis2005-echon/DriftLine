class_name StepEffects
extends RefCounted
## REWORK Part 2: puts a StepDown level on the scene. Only effects, grass, glow, extra lights and far trees and props
## are touched; nothing solid, no car, no sign, and no handling.

const FAR_MIN_M := 150.0   # ranges shorter than this are not "far scenery"


static func apply(step: StepDown, rules: Dictionary, viewport: Viewport, tree: SceneTree, cars: Array, lit_rivals: Array) -> void:
	viewport.scaling_3d_scale = step.scale
	var fx := float(rules.effects_mult) if step.level >= StepDown.EFFECTS else 1.0
	for c: CarController in cars:
		c.set_fx_scale(fx)
	for n in tree.get_nodes_in_group("far_scenery"):
		var g := n as GeometryInstance3D
		if g == null:
			continue
		var base := float(g.get_meta("base_end", g.visibility_range_end))
		g.set_meta("base_end", base)
		if base > FAR_MIN_M:
			g.visibility_range_end = maxf(base * step.far, g.visibility_range_begin + 20.0)
	var extras := step.level < StepDown.EXTRAS
	for n in tree.get_nodes_in_group("grass"):
		(n as Node3D).visible = extras
	for n in tree.get_nodes_in_group(RearMirror.GROUP):
		(n as RearMirror).slow = not extras
	for c: CarController in lit_rivals:
		c.set_road_light(extras)
	var perf: Dictionary = Config.physics.get("perf", {})
	var preset := Settings.quality(str(Prefs.get_s("quality")), Prefs.cfg())
	var dd := Settings.draw_distance_values(str(Prefs.get_s("draw_distance")), Prefs.cfg())
	perf["glow_mult"] = float(preset.get("glow_mult", 1.0)) if extras else 0.0
	perf["scenery_m"] = float(dd.get("scenery_m", preset.scenery_m)) * step.far   # the fog closes in with the scenery (EnvPreset.for_quality)
