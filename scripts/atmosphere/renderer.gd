extends Node3D
## Reusable optical renderer; caller supplies game clock and meteorological state.
const Data=preload("res://scripts/jobs/guard_science_data.gd")
const CloudBake=preload("res://scripts/atmosphere/sky_integrator.gdshader")
const Vault=preload("res://scripts/atmosphere/sky_composite.gdshader")
static var atmosphere_texture:ImageTexture
static var star_texture:ImageTexture
static var cloud_volume:ImageTexture3D
var gradient:ShaderMaterial
var cloud_bake:ShaderMaterial
var cloud_view:SubViewport
var cloud_rect:ColorRect
var tile:=0
var cached_time:=-99.
var cached_cover:=0.
var clock_seconds:=0.
var cache_refresh:=.18
var cache_columns:=4
var formation:=1.
var cached_formation:=-1.
var world_seed:=0.
var solar_mass:=1.
var sun:Node3D
var moon:Node3D
var cloud_cover:=0.
var solar_elevation:=0.
var lunar_elevation:=0.
var lunar_fraction:=0.
var solar_vector:=Vector3.UP
var lunar_vector:=Vector3.UP
var surface_light:=Color.WHITE

func setup(low_quality:=false)->void:
 var dome:=MeshInstance3D.new();var sphere:=SphereMesh.new()
 sphere.radius=160.;sphere.height=320.;sphere.radial_segments=24;sphere.rings=12
 dome.mesh=sphere;dome.position=Vector3(0,0,-8)
 gradient=ShaderMaterial.new();gradient.shader=Vault
 if not is_instance_valid(atmosphere_texture):
  atmosphere_texture=_texture(Data.ATMOSPHERE)
  star_texture=_texture(Data.STARS)
  cloud_volume=_make_volume(Data.CLOUD_DENSITY)
 gradient.set_shader_parameter("radiance",atmosphere_texture)
 gradient.set_shader_parameter("catalog",star_texture)
 _configure_cloud_cache(low_quality)
 dome.material_override=gradient
 dome.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 dome.extra_cull_margin=180.
 add_child(dome)
 # Positions available for probes; actual discs are evaluated in the sky shader.
 sun=Node3D.new();sun.name="SunEphemeris";add_child(sun)
 moon=Node3D.new();moon.name="MoonEphemeris";add_child(moon)
 update_reference(0.,0.)
 refresh_clouds_now()

func _configure_cloud_cache(low_quality:bool)->void:
 cloud_view=SubViewport.new()
 cloud_view.disable_3d=true
 cloud_view.transparent_bg=true
 cloud_view.size=Vector2i(512,512) if low_quality else Vector2i(768,768)
 cloud_view.render_target_clear_mode=SubViewport.CLEAR_MODE_NEVER
 cloud_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
 add_child(cloud_view)
 cloud_rect=ColorRect.new();cloud_rect.mouse_filter=Control.MOUSE_FILTER_IGNORE
 cloud_bake=ShaderMaterial.new();cloud_bake.shader=CloudBake
 cloud_bake.set_shader_parameter("radiance",atmosphere_texture)
 cloud_bake.set_shader_parameter("cloud_density",cloud_volume)
 cloud_bake.set_shader_parameter("cloud_steps",6 if low_quality else 10)
 cloud_bake.set_shader_parameter("atlas_size",Vector2(cloud_view.size))
 cloud_rect.material=cloud_bake;cloud_view.add_child(cloud_rect)
 gradient.set_shader_parameter("cloud_atlas",cloud_view.get_texture())

func _queue_cloud(now:float,force_full:bool=false)->void:
 var full:=force_full or now<cached_time or now-cached_time>3. or absf(cloud_cover-cached_cover)>.14 or absf(formation-cached_formation)>.30
 if not full and now-cached_time<cache_refresh:return
 cached_time=now;cached_cover=cloud_cover;cached_formation=formation
 cloud_bake.set_shader_parameter("sun_direction",solar_vector)
 cloud_bake.set_shader_parameter("weather_seconds",now)
 cloud_bake.set_shader_parameter("cloud_cover",cloud_cover)
 cloud_bake.set_shader_parameter("formation",formation)
 cloud_bake.set_shader_parameter("world_seed",world_seed)
 var w:=float(cloud_view.size.x)
 var height:=float(cloud_view.size.y)
 var column_width:=w/float(cache_columns)
 cloud_rect.position=Vector2.ZERO if full else Vector2(float(tile)*column_width,0.)
 cloud_rect.size=Vector2(w if full else column_width,height)
 tile=(tile+1)%cache_columns
 cloud_view.render_target_update_mode=SubViewport.UPDATE_ONCE

func refresh_clouds_now()->void:
 _queue_cloud(clock_seconds,true)

static func _texture(data:String)->ImageTexture:
 var im:=Image.new()
 im.load_png_from_buffer(Marshalls.base64_to_raw(data))
 return ImageTexture.create_from_image(im)

static func _make_volume(data:String)->ImageTexture3D:
 var img:=Image.new()
 img.load_png_from_buffer(Marshalls.base64_to_raw(data))
 img.convert(Image.FORMAT_R8)
 var layers:Array[Image]=[]
 for z in range(48):
  layers.append(img.get_region(Rect2i(0,z*48,48,48)))
 var volume:=ImageTexture3D.new()
 volume.create(Image.FORMAT_R8,48,48,48,false,layers)
 return volume

static func _v(a:Array)->Vector3:
 return Vector3(a[0],a[1],a[2])

static func _apparent(v:Vector3)->Vector3:
 # NOAA reference refraction model, piecewise correction in arcseconds.
 var h:=rad_to_deg(asin(v.y))
 var t:=tan(deg_to_rad(h))
 var r:=0.
 if h>85.:return v
 if h>5.:r=58.1/t-.07/pow(t,3.)+.000086/pow(t,5.)
 elif h>=-.575:r=1735.+h*(-518.2+h*(103.4+h*(-12.79+h*.711)))
 else:r=-20.772/t
 var apparent:=deg_to_rad(h+r/3600.)
 var horizontal:=Vector2(v.x,v.z).normalized()*cos(apparent)
 return Vector3(horizontal.x,sin(apparent),horizontal.y)

func _ephemeris()->Array:
 return Data.EPHEMERIS

func update_reference(shift_fraction:float,seconds:float)->Vector3:
 var p:=clampf(shift_fraction,0.,1.)*156.
 var i:=mini(floori(p),155)
 var k:=clampf(p-float(i),0.,1.)
 var ephemeris:=_ephemeris()
 var a:Array=ephemeris[i];var b:Array=ephemeris[i+1]
 solar_vector=_apparent(_v(a[0]).lerp(_v(b[0]),k).normalized())
 lunar_vector=_apparent(_v(a[1]).lerp(_v(b[1]),k).normalized())
 var r:Array=a[2];var s:Array=b[2]
 var matrix:=Basis(_v(r[0]).lerp(_v(s[0]),k),_v(r[1]).lerp(_v(s[1]),k),_v(r[2]).lerp(_v(s[2]),k)).orthonormalized()
 gradient.set_shader_parameter("local_to_equatorial",matrix.transposed())
 var sr:=lerpf(a[4],b[4],k);var mr:=lerpf(a[5],b[5],k)
 lunar_fraction=lerpf(a[3],b[3],k)
 solar_elevation=rad_to_deg(asin(solar_vector.y));lunar_elevation=rad_to_deg(asin(lunar_vector.y))
 gradient.set_shader_parameter("sun_direction",solar_vector)
 gradient.set_shader_parameter("moon_direction",lunar_vector)
 gradient.set_shader_parameter("sun_radius",sr)
 gradient.set_shader_parameter("moon_radius",mr)
 gradient.set_shader_parameter("lunar_fraction",lunar_fraction)
 clock_seconds=seconds
 gradient.set_shader_parameter("weather_seconds",seconds)
 sun.position=solar_vector*90.;moon.position=lunar_vector*90.
 _visibility(sr,mr)
 var mass:=1./(sin(deg_to_rad(maxf(solar_elevation,0.)))+.50572*pow(6.07995+maxf(solar_elevation,0.),-1.6364))
 solar_mass=mass
 gradient.set_shader_parameter("solar_mass",solar_mass)
 var diffuse:=smoothstep(-9.,1.5,solar_elevation)
 surface_light=Color(exp(-mass*.050),exp(-mass*.087),exp(-mass*.16)).lerp(Color("#b1c8ee"),1.-diffuse)
 return solar_vector if solar_elevation>-.833 else lunar_vector

func _visibility(sr:float,mr:float)->void:
 sun.visible=solar_vector.y> -sr and cloud_cover<.68
 moon.visible=lunar_vector.y> -mr and cloud_cover<.68

func apply_atmosphere(value:float,flash:float=0.,new_formation:float=1.,seed_value:float=0.)->void:
 cloud_cover=clampf(value,0.,1.)
 formation=clampf(new_formation,0.,3.);world_seed=seed_value
 gradient.set_shader_parameter("strike_flash",flash)
 _queue_cloud(clock_seconds)
 _visibility(float(gradient.get_shader_parameter("sun_radius")),float(gradient.get_shader_parameter("moon_radius")))


func direct_transmittance(mode:float,rain:float)->float:
 # Cloud optical thickness is high inside stratus/convection. A small
 # unresolved clear-solid-angle term preserves broad diffuse penumbra
 # without giving storm scenes a clean, clear-sky directional shadow.
 var coverage:=lerpf(0.,.985,smoothstep(.92,2.1,mode))
 var tau:=lerpf(2.,11.,smoothstep(1.,3.,mode))*(.76+.24*rain)
 var mu:=maxf(.23,solar_vector.y)
 return (1.-coverage)+coverage*exp(-tau/mu)
