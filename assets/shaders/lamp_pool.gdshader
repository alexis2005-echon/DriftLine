// ENV-11: street lamp light on the road, added on top of the picture.
// Vertex colour: R light strength at this spot, G the lamp's place in the switch-on wave, B 1 = head glow.
shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_disabled, fog_disabled;
// Roads overlap at junctions: the stencil lets the first pool light a pixel and keeps the others off it.
stencil_mode read, write, compare_not_equal, 1;

#include "lamp_light.gdshaderinc"
