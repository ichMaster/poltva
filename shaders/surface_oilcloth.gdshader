shader_type spatial;
render_mode diffuse_lambert, cull_disabled;
// Raincoats: cloth with a gloss.

#define GLOSS
#include "res://shaders/surface_cloth.gdshaderinc"
