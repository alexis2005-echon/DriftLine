// ENV-11: the glow at a street lamp's head, over the light pools. See lamp_light.gdshaderinc.
shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_disabled, fog_disabled;

#include "lamp_light.gdshaderinc"
