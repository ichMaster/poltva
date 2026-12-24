shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;
// Curtains and laundry. They have no gloss: on a surface this rough nobody sees it, and it
// costs GPU time for every lamp.

#include "res://shaders/surface_cloth.gdshaderinc"
