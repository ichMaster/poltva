class_name ZoneLook
extends Resource
## The air of one zone, as shares of the air that the hall has in the same water state, and the
## places where water drips from its ceiling. ZoneAir blends between these.

## The number of the zone, as in Zone, or that of the way back, WayBack.NUMBER.
@export_range(1, 8) var zone: int = 1

@export_group("Light and haze")
## Light without lamps. Less in the narrow passages, where the way is to be found with a lamp.
@export_range(0.0, 2.0, 0.01) var ambient: float = 1.0
## Share of the view lost per metre.
@export_range(0.0, 3.0, 0.01) var density: float = 1.0
## Brightness of the haze when every lamp is out.
@export_range(0.0, 3.0, 0.01) var haze: float = 1.0
## How much of its lamps' average light the haze takes on.
@export_range(0.0, 3.0, 0.01) var lamp_haze: float = 1.0
## Light of its water without lamps, as a share of what the shader of the water has.
@export_range(0.0, 1.0, 0.01) var water: float = 1.0

@export_group("Dark places")
## x and z of a corner, and the size along x and z. In them one sees nothing without a lamp of one's own.
@export var dark_areas: Array[Rect2] = []
## What is left there of the light without lamps, of the haze and of the light in the water.
@export_range(0.0, 1.0, 0.01) var dark_share: float = 1.0
## So far before a dark place the light begins to go.
@export_range(0.1, 10.0, 0.1, "suffix:m") var dark_edge_m: float = 3.0

@export_group("Mist on the water")
@export_range(0.0, 3.0, 0.01) var mist_density: float = 0.0
@export_range(0.05, 2.0, 0.01) var mist_thickness: float = 1.0
## x and z of a corner, and the size along x and z.
@export var mist_area: Rect2 = Rect2()

@export_group("Drips")
@export_range(0, 200) var drip_count: int = 0
## Every row is an area: x from, x to, z from, z to. At most as many as atmosphere_zone_drip has
## room for.
@export var drip_areas: Array[Vector4] = []
## For every area the height of the ceiling at its first and at its second z, then of the floor.
@export var drip_heights: Array[Vector4] = []


## 0 outside of the dark places, 1 in one of them, and between them on the way there.
func get_darkness(place: Vector3) -> float:
	var nearest: float = INF
	for area: Rect2 in dark_areas:
		var plan: Vector2 = Vector2(place.x, place.z)
		nearest = minf(nearest, plan.distance_to(plan.clamp(area.position, area.end)))
	return 1.0 - smoothstep(0.0, dark_edge_m, nearest)


## Everything that can drip, as a box.
func get_drip_bounds() -> AABB:
	var result: AABB = AABB()
	for index: int in drip_areas.size():
		var area: Vector4 = drip_areas[index]
		var height: Vector4 = drip_heights[index]
		var low: Vector3 = Vector3(area.x, minf(height.z, height.w), area.z)
		var high: Vector3 = Vector3(area.y, maxf(height.x, height.y), area.w)
		var box: AABB = AABB(low, high - low)
		result = box if index == 0 else result.merge(box)
	return result


## For every area the share of the drips in it and in those before it, by their size.
func get_drip_shares() -> PackedFloat32Array:
	var shares: PackedFloat32Array = []
	var sum: float = 0.0
	for area: Vector4 in drip_areas:
		sum += (area.y - area.x) * (area.w - area.z)
		shares.append(sum)
	for index: int in shares.size():
		shares[index] /= sum
	return shares
