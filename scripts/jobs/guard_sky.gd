extends "res://scripts/atmosphere/renderer.gd"
## Guard watch adapter: weather types and shift timing stay scene-local.
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Summer=preload("res://scripts/jobs/guard_summer_ephemeris.gd")
const SkySettings=preload("res://scripts/systems/guard_sky_settings.gd")
const RenderBudget=preload("res://scripts/jobs/guard_render_budget.gd")
const LiteCloud=preload("res://scripts/atmosphere/sky_integrator_lite.gdshader")
const LiteLayersPath="res://assets/jobs/guard/r14/cloud_optical_layers.png"
var lightweight_clouds:=false
var cabin_profile:=true

# Keep the atlas dimensions, shader steps and full sweep cadence. Divide
# each runtime update in two so looking around does not contend with one
# quarter-atlas of raymarching arriving on a single render frame.
func setup(low_quality:=false,cabin:=true)->void:
 cabin_profile=cabin
 var flags=OS.get_cmdline_user_args()
 # The desktop and other 3D activities retain the full optical integrator.
 # Mobile uses the baked vertical density columns unless explicitly comparing.
 lightweight_clouds=cabin_profile and ("--guard-sky-lite" in flags or (SkySettings.use_lite(OS.has_feature("mobile")) and not "--guard-sky-full" in flags))
 cache_columns=8
 cache_refresh=.085
 super.setup(low_quality)
 if cabin_profile:
  var budget:=RenderBudget.new();add_child(budget);budget.setup(get_viewport())

func _configure_cloud_cache(low_quality:bool)->void:
 super._configure_cloud_cache(low_quality)
 if not lightweight_clouds:return
 var maps:=load(LiteLayersPath) as Texture2D
 if not maps:
  lightweight_clouds=false
  return
 cloud_bake.shader=LiteCloud
 cloud_bake.set_shader_parameter("radiance",atmosphere_texture)
 cloud_bake.set_shader_parameter("optical_layers",maps)
 cloud_bake.set_shader_parameter("atlas_size",Vector2(cloud_view.size))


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
 # Keep the actual light/ephemeris and weather running; only amortize cloud
 # atlas refresh when neither the doors nor window could be visible.
 var visible_sky:=not cabin_profile or RenderBudget.sky_could_be_visible(get_viewport().get_camera_3d())
 cache_refresh=.085 if visible_sky else .34
 apply_atmosphere(value,flash,mode,seed_value)
