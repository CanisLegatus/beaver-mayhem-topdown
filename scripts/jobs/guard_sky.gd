extends "res://scripts/atmosphere/renderer.gd"
## Guard watch adapter: weather types and shift timing stay scene-local.
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Summer=preload("res://scripts/jobs/guard_summer_ephemeris.gd")
# Keep the atlas dimensions, shader steps and full sweep cadence. Divide
# each runtime update in two so looking around does not contend with one
# quarter-atlas of raymarching arriving on a single render frame.
func setup(low_quality:=false)->void:
 cache_columns=8
 cache_refresh=.085
 super.setup(low_quality)

func _ephemeris()->Array:
 return Summer.EPHEMERIS

## Ground transition uses the same interpolated and refracted solar angle as
## the rendered sky, not a separately timed day/night curve.
static func summer_sun_angle(fraction:float)->float:
 var pos:=clampf(fraction,0.,1.)*156.
 var i:=mini(floori(pos),155)
 var a:Array=Summer.EPHEMERIS[i][0]
 var b:Array=Summer.EPHEMERIS[i+1][0]
 var direction:=Vector3(a[0],a[1],a[2]).lerp(Vector3(b[0],b[1],b[2]),pos-float(i)).normalized()
 return rad_to_deg(asin(_apparent(direction).y))

static func solar_darkness(fraction:float)->float:
 return 1.-smoothstep(-7.3,1.1,summer_sun_angle(fraction))

func update_sky(seconds:float,duration:float=Watch.DURATION)->Vector3:
 return update_reference(seconds/duration,seconds)
func apply_cloud_cover(value:float,flash:float=0.,mode:float=1.,seed_value:float=0.)->void:
 apply_atmosphere(value,flash,mode,seed_value)
