extends "res://scripts/atmosphere/renderer.gd"
## Guard watch adapter: weather types and shift timing stay scene-local.
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Summer=preload("res://scripts/jobs/guard_summer_ephemeris.gd")
const RenderBudget=preload("res://scripts/jobs/guard_render_budget.gd")
var cabin_profile:=true

# Keep the atlas dimensions, shader steps and full sweep cadence. Divide
# each runtime update in two so looking around does not contend with one
# quarter-atlas of raymarching arriving on a single render frame.
func setup(low_quality:=false,cabin:=true)->void:
 cabin_profile=cabin
 cache_columns=8
 cache_refresh=.085
 super.setup(low_quality)
 if cabin_profile:
  var budget:=RenderBudget.new();add_child(budget);budget.setup(get_viewport())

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

func update_sky(seconds:float,duration:float=Watch.DURATION,profile:int=0)->Vector3:
 return update_reference(Watch.civil_fraction(seconds,duration,profile),seconds)
func apply_cloud_cover(value:float,flash:float=0.,mode:float=1.,seed_value:float=0.)->void:
 # Keep the actual light/ephemeris and weather running; only amortize cloud
 # atlas refresh when neither the doors nor window could be visible.
 # Retain slow hidden cadence in stable weather, but submit the next
 # tile before the rapidly morphing formation can hit the full-atlas
 # threshold (.30), or cover can hit .14. This is a conservative
 # headroom check against the actual last submitted atmosphere.
 var near_full:=absf(clampf(mode,0.,3.)-cached_formation)>=.18 or absf(clampf(value,0.,1.)-cached_cover)>=.09
 var viewport:=get_viewport()
 # Near a weather cliff both visibility outcomes already select fast tiles.
 # Never classify portals in that case; it cannot change the render schedule.
 var fast:=near_full or not cabin_profile or not is_instance_valid(viewport) or RenderBudget.sky_could_be_visible(viewport.get_camera_3d())
 cache_refresh=.085 if fast else .34
 apply_atmosphere(value,flash,mode,seed_value)
