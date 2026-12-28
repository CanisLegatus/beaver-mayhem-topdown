extends SceneTree
const PowerFixture=preload("res://tests/guard_power_fixture.gd")
# Actual integrated production Table, not an isolated graphics mock.
# Headless checks material wiring / simulated rain / local fixture state;
# native CI frames and physical phone frame time remain separate evidence.
const Guard=preload("res://scripts/jobs/freecell_table.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Supply=preload("res://scripts/jobs/guard_supply.gd")
const Weather=preload("res://scripts/jobs/guard_weather.gd")
var total:=0
var failed:=0
func _initialize()->void:_test.call_deferred()
func ck(v:bool,what:String)->void:
 total+=1
 if not v:failed+=1;printerr("FAIL YARD R12: ",what)
func _test()->void:
 var seed_value:=1
 for i in range(1,1000):
  var forecast:=Weather.forecast(i,Watch.DURATION)
  if forecast.kind=="rain" and forecast.start<100. and forecast.end>200.:
   seed_value=i;break
 root.size=Vector2i(1280,720)
 var t:=Guard.new();t.supply_stock=Supply.fresh();root.add_child(t)
 t.setup(Watch.create_shift(4,seed_value),func(_action):pass,false)
 for i in 6:await physics_frame
 t.set_process(false)
 var original_size:Vector2i=t.viewport.size
 var y=t.yard
 var f:Dictionary=t.weather.plan
 ck(f.kind=="rain","real seeded rainy forecast")
 var foliage_count:=0;var old_visible:=0;var total_leaf_indices:=0;var pbr_count:=0
 for mesh:MeshInstance3D in t.space.find_children("*","MeshInstance3D",true,false):
  var label:=String(mesh.name)
  if label.begins_with("R12") and label.ends_with("leaves"):
   foliage_count+=1
   var m:=mesh.material_override as StandardMaterial3D
   ck(m!=null and m.albedo_texture!=null and m.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR and m.alpha_scissor_threshold>=.5 and m.billboard_mode==BaseMaterial3D.BILLBOARD_DISABLED,"fixed world alpha-cutout "+label)
   ck(not mesh.has_node("WalkCollision") and mesh.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"noncollision and batched leaf shadow budget")
   if mesh.mesh!=null:total_leaf_indices+=mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size()
  elif label.ends_with("leaf2") or label.ends_with("leaf3") or label.ends_with("leaves") or label.begins_with("Batched Distant desaturated tree"):
   if mesh.visible and not (label.begins_with("Rear corner planting strips") or label.begins_with("keeper-shell-r11")):old_visible+=1;print("OLD CANOPY VISIBLE ",label)
  if mesh.mesh==null:continue
  for i in mesh.mesh.get_surface_count():
   var mat:=mesh.get_active_material(i) as StandardMaterial3D
   if mat==null or mat.albedo_texture==null:continue
   if mat.albedo_texture.resource_path.contains("/guard/r12/") and not mat.resource_name.contains("foliage"):
    pbr_count+=1
    ck(mat.normal_enabled and mat.normal_texture!=null and mat.roughness_texture!=null and mat.texture_filter==BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC,"real PBR scan maps "+label)
 ck(foliage_count>=6 and total_leaf_indices>1000 and old_visible==0,"old polygon canopy hidden and new world clusters cover front/rear/district")
 ck(pbr_count>=12,"actual new material scan maps on yard mesh surfaces")
 PowerFixture.all_on(t)
 t.night.seconds=float(f.start)+43.
 t.weather.observe(t.night.seconds);y.observe(t.night,.1);t._refresh_environment()
 ck(t.weather.rain>.55 and y.practical_dial>.80 and y.lamp.visible and y.lamp.light_energy>2.9 and y.sack_spot.light_energy>2.5,"warm physical rain-dusk pools")
 ck(y.workshop_spots.size()==2 and y.workshop_spots.all(func(l):return l.visible and l.light_energy>3.),"rear workshop fixture pools")
 ck(y.wet_surfaces.size()>=4,"front and rear physical paving materials actually bound")
 for row:Dictionary in y.wet_surfaces:
  ck(row.material.normal_enabled and row.material.normal_texture!=null and row.material.roughness_texture!=null and row.material.roughness<.36 and row.material.albedo_color.r<row.color.r,"actual wet PBR retains detail and lowers roughness")
 ck(float(t.weather.wet_mat.get_shader_parameter("lamp_power"))>.75,"view-dependent wet reflection receives real practical power")
 print("R12 rain dusk seconds=",t.night.seconds," rain=",t.weather.rain," dial=",y.practical_dial," omni=",y.lamp.light_energy," focused=",y.sack_spot.light_energy," rear=",[y.workshop_spots[0].light_energy,y.workshop_spots[1].light_energy]," wet roughness=",y.wet_surfaces[0].material.roughness)
 t.set_guard_power_available(false);t.weather.observe(t.night.seconds);y.observe(t.night,.1);t._refresh_environment()
 ck(not y.lamp.visible and not y.sack_spot.visible and is_zero_approx(y.lamp.light_energy) and is_zero_approx(y.sack_spot.light_energy),"center point and downlight off in outage")
 ck(y.yard_spots.all(func(l):return not l.visible and is_zero_approx(l.light_energy)) and not y.street_lamp.visible and is_zero_approx(y.street_lamp.light_energy),"street and gate off")
 ck(y.workshop_spots.all(func(l):return not l.visible and is_zero_approx(l.light_energy)) and is_zero_approx(y.workshop_glass.emission_energy_multiplier) and is_zero_approx(y.lamp_glass.emission_energy_multiplier),"workshop and physical lenses off")
 ck(is_zero_approx(float(t.weather.wet_mat.get_shader_parameter("lamp_power"))),"wet approximate lamp reflection zero in blackout")
 print("R12 blackout dial=",y.practical_dial," omni=",y.lamp.light_energy," focused=",y.sack_spot.light_energy," reflected=",t.weather.wet_mat.get_shader_parameter("lamp_power"))
 t.set_guard_power_available(true)
 ck(not y.lamp.visible and not y.sack_spot.visible,"mains repair leaves individual yard lamps off")
 PowerFixture.all_on(t);t.night.seconds=Watch.DURATION*.52;t.weather.observe(t.night.seconds);y.observe(t.night,.1);t._refresh_environment()
 ck(y.practical_dial>.85 and y.sack_spot.light_energy>2.8 and y.workshop_spots.all(func(l):return l.visible and l.light_energy>3.),"night restores powered practical pools")
 ck(t.viewport.size==original_size,"native resolution untouched")
 print("R12 night seconds=",t.night.seconds," darkness=",y.darkness(t.night.seconds)," dial=",y.practical_dial," omni=",y.lamp.light_energy," focused=",y.sack_spot.light_energy," vegetation meshes=",foliage_count," vegetation vertex count=",total_leaf_indices," PBR surfaces=",pbr_count)
 print("YARD R12 FINISH ",total-failed,"/",total," headless=",DisplayServer.get_name()=="headless")
 quit(0 if failed==0 else 1)
