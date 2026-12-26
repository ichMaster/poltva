class_name GateLeaks
extends Node3D
## The water that shoots through at the edges of the jammed gates while it stands higher behind them
## than before them: two thin sheets at each upright edge of a leaf, and foam along the foot of all of
## them. The origin is on the surface of the water before the middle leaf, and the water runs along +Z.
##
## A sheet leaves its gap level, faster the deeper it does, and falls as thrown water falls. All of its
## lengths are in proportion to the height of the water behind the gates, so the node only scales it.

## The water stands so much higher behind the leaves at most.
const HEAD_M: float = 1.9
## Water loses some of its speed at the edge of a gap.
const LOSES: float = 0.85
const GAP_STEPS: int = 7
const WAY_STEPS: int = 9
## The two sheets of a gap part by this, for each metre along.
const SPREADS: float = 0.2
## The threads of the water lie so much closer together than in the jet of the dam.
const ACROSS: float = 3.0
const FOAM_DEPTH_M: float = 1.9
const FOAM_RIDGE_M: float = 0.34
const STREAKS_M_S: float = 4.2
const FOAM_M_S: float = 1.2
## Less than this is not drawn.
const LEAST: float = 0.03

var _runs_m: float = 0.0
var _foam_runs_m: float = 0.0

@onready var _sheets: MeshInstance3D = $Sheets
@onready var _foam: MeshInstance3D = $Foam
@onready var _streaks: ShaderMaterial = _sheets.material_override
@onready var _boiling: ShaderMaterial = _foam.material_override


## "gaps" is where the upright edges of the leaves are, along x, and "half_m" is half of what all
## gates take together.
func build(gaps: PackedFloat32Array, half_m: float) -> void:
	_sheets.mesh = make_sheets(gaps)
	_foam.mesh = DamWater.make_foam(Vector2(half_m, FOAM_DEPTH_M), FOAM_RIDGE_M)
	show_pressure(0.0, 0.0)


## How high the water stands behind the gates, from 0 to 1, and for how long it has run since the last
## call.
func show_pressure(pressure: float, passed_s: float) -> void:
	visible = pressure > LEAST
	if not visible:
		return
	_sheets.scale = Vector3(1.0, pressure, pressure)
	_foam.scale = Vector3(1.0, pressure, lerpf(0.55, 1.0, pressure))
	_runs_m += passed_s * STREAKS_M_S * lerpf(0.5, 1.0, pressure)
	_foam_runs_m += passed_s * FOAM_M_S
	_streaks.set_shader_parameter(&"flow", _runs_m)
	_boiling.set_shader_parameter(&"flow", _foam_runs_m)


static func make_sheets(gaps: PackedFloat32Array) -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var begins: int = 0
	for gap: float in gaps:
		for side: float in [-1.0, 1.0]:
			for step: int in GAP_STEPS + 1:
				_add_line(tool, gap, side, float(step) / GAP_STEPS)
			for step: int in GAP_STEPS:
				for along: int in WAY_STEPS:
					var first: int = begins + step * (WAY_STEPS + 1) + along
					var above: int = first + WAY_STEPS + 1
					for corner: int in [first, above, first + 1, first + 1, above, above + 1]:
						tool.add_index(corner)
			begins += (GAP_STEPS + 1) * (WAY_STEPS + 1)
	tool.generate_normals()
	tool.generate_tangents()
	return tool.commit()


## The way of the water that leaves a gap at one height, from the gap to the surface before it.
static func _add_line(tool: SurfaceTool, gap: float, side: float, up: float) -> void:
	var from_m: float = HEAD_M * up
	var speed_m_s: float = LOSES * sqrt(2.0 * DamWater.GRAVITY_M_S2 * (HEAD_M - from_m) + 0.3)
	var lasts_s: float = sqrt(2.0 * from_m / DamWater.GRAVITY_M_S2)
	for along: int in WAY_STEPS + 1:
		var share: float = float(along) / WAY_STEPS
		var passed_s: float = lasts_s * share
		var z: float = speed_m_s * passed_s
		tool.set_uv(Vector2(from_m * ACROSS, z))
		# Torn into threads the more, the higher and the farther out it is.
		var torn: float = clampf(0.45 + 0.4 * smoothstep(0.1, 0.9, up) + 0.35 * share, 0.0, 1.0)
		tool.set_uv2(Vector2(0.25 + 0.45 * share, torn))
		tool.add_vertex(Vector3(gap + side * SPREADS * z, from_m - 0.5 * DamWater.GRAVITY_M_S2 * passed_s * passed_s, z))
