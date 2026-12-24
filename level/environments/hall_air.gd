class_name HallAir
extends Resource
## How the air of the hall looks in one water state. HallAtmosphere blends between three of these.

@export_group("Light without lamps")
@export var ambient_color: Color = Color(0.45, 0.5, 0.42)
@export_range(0.0, 3.0, 0.001) var ambient_energy: float = 0.1

@export_group("Haze")
## What the haze does to the light that falls on it.
@export var haze_color: Color = Color(0.86, 0.93, 0.8)
## Brightness of the haze when every lamp is out. Lamps add to it.
@export_range(0.0, 0.1, 0.0005) var haze_brightness: float = 0.003
## Share of the view lost per metre.
@export_range(0.0, 0.1, 0.0005) var haze_density: float = 0.012
## Brightness of the lit air around a lamp.
@export_range(0.0, 0.2, 0.0005) var halo_strength: float = 0.02

@export_group("Mist on the water")
@export var mist_color: Color = Color(0.72, 0.92, 0.84)
@export_range(0.0, 1.0, 0.001) var mist_density: float = 0.06
@export_range(0.1, 6.0, 0.05, "suffix:m") var mist_thickness: float = 2.0

@export_group("Colour")
@export_range(0.0, 2.0, 0.01) var saturation: float = 1.0


## The air between this one and another; weight 0 is this one.
func blended(other: HallAir, weight: float) -> HallAir:
	var result: HallAir = HallAir.new()
	result.ambient_color = ambient_color.lerp(other.ambient_color, weight)
	result.ambient_energy = lerpf(ambient_energy, other.ambient_energy, weight)
	result.haze_color = haze_color.lerp(other.haze_color, weight)
	result.haze_brightness = lerpf(haze_brightness, other.haze_brightness, weight)
	result.haze_density = lerpf(haze_density, other.haze_density, weight)
	result.halo_strength = lerpf(halo_strength, other.halo_strength, weight)
	result.mist_color = mist_color.lerp(other.mist_color, weight)
	result.mist_density = lerpf(mist_density, other.mist_density, weight)
	result.mist_thickness = lerpf(mist_thickness, other.mist_thickness, weight)
	result.saturation = lerpf(saturation, other.saturation, weight)
	return result
