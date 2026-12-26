shader_type spatial;
render_mode diffuse_lambert;
// The brick of the hall, whose courses follow the vault and the tunnels at its ends. Only it pays for
// that. See surface_masonry.gdshaderinc.

#define VAULTED
#include "res://shaders/surface_masonry.gdshaderinc"
