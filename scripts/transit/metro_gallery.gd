extends RefCounted
## Local platform kit + carriage + a sliding pool of 8 m tunnel vaults.
## The carriage stays at world scale through each 480 m leg. Only the empty
## station is recycled, behind over 100 m of opaque tunnel and a real bend.
const Direct=preload("res://scripts/transit/metro_direct_link.gd")
const Express=preload("res://scripts/transit/metro_express_spec.gd")
const Track=preload("res://scripts/transit/metro_double_track.gd")
const LinkSpec=preload("res://scripts/transit/metro_interchange.gd")
const Y:=-6.4
const Z:=29.32
const SPAN:=480.
# Presentation scale only: fare, world distance, run duration and arrival clocks are unchanged.
const VISUAL_SPAN_SCALE:=1.85
const VAULT_LENGTH:=12.
const TUNNEL_ART_DIR:="res://assets/metro/tunnel_native/"
var tunnel_batches:Dictionary={}
const Car=preload("res://scripts/transit/metro_vehicle.gd")
var vehicle:=Car.new()
var other_vehicle:=Car.new()
var link=preload("res://scripts/transit/metro_interchange.gd").new()
var service_legend:=""
var neighbour_legend:=""
var neighbour_run:=""
const TURN_RUN:=150.
const TURN_RADIUS:=65.
const TURN_EXTRA:=2.*TURN_RUN+PI*TURN_RADIUS
# A closed balloon loop, not a rotation of the car on straight tracks.
# It first continues beyond the stop, turns with a tangent into an
# off-platform bypass, and gently converges to the opposite track.
const LOOP_RUN:=46.
const LOOP_RADIUS:=34.
const LOOP_MERGE:=116.
const LOOP_EXTRA:=2.*LOOP_RUN+PI*LOOP_RADIUS
const STYLES:={
 "delyanka":["94502f","eaa259","ffe0aa"],"zaprud":["224f6e","4eabca","c4ebff"],
 "plotina":["156260","daa753","ffecca"],"zarech":["2e416b","aaacdc","e9eaff"],
 "kosmo":["3b385f","9db6ed","cadeff"],"sosny":["205347","8bbc82","fff0c2"],
 "rynok":["912f28","d59854","ffdaa3"],"lug":["586230","bdda82","fff5c3"],
 "depo":["702834","e37855","ffc9a6"]}
var cabin=preload("res://scripts/transit/metro_cabin.gd").new()
var platform:=Node3D.new()
var riders=preload("res://scripts/transit/metro_commuters.gd").new()
var arch:Array[Node3D]=[]
var styles:Array[Material]=[]
var shell_finish := ShaderMaterial.new()
var fare_finish := ShaderMaterial.new()
var ballast_finish := ShaderMaterial.new()
const FINISH_ATLASES := {
 "beaver":preload("res://assets/metro/station_surfaces/beaver.png"),
 "redneck":preload("res://assets/metro/station_surfaces/redneck.png"),
 "spacex":preload("res://assets/metro/station_surfaces/spacex.png"),
 "neutral":preload("res://assets/metro/station_surfaces/neutral.png"),
 "outcast":preload("res://assets/metro/station_surfaces/outcast.png"),
}
var fascia:=StandardMaterial3D.new()
var accent:=StandardMaterial3D.new()
var lamp:=StandardMaterial3D.new()
var pool:SpotLight3D
var bounce:OmniLight3D
var wayfinding:Array[Label3D]=[]
var destination:Array[Label3D]=[]
var route_cache:=""
var direction_cache:=0
var gate_light:=StandardMaterial3D.new()
var batch_count:=0
var static_pieces:=0
var origin:=0.
var moved:=false
var completed_span:=SPAN
var service_label_cache:=""
var recycled:=false
var vault_index:=-10000
var tag:=""
var roof:Node3D
var bend:=0.
var speed:=0.
var s
var warm:=Color.WHITE
var direct_kit:Node3D
var terminal_cover:MeshInstance3D
var express_landing_infill:Node3D
var direct_sign:Label3D
var direct_belt:ShaderMaterial
var direct_returning:=false
var passage_kit:Node3D
var district_kits:Dictionary={}
var architecture_tag:=""
const AuthoredHall=preload("res://scripts/transit/metro_authored_hall.gd")
var authored
var authored_enabled:=false
var stock_masked:=false

func refresh_portals()->void:
 if not authored_enabled or not authored:return
 var west:bool=s.services_plan.enabled and not s.services_plan.adjacent(-1).is_empty()
 var east:bool=s.services_plan.enabled and not s.services_plan.adjacent(1).is_empty()
 authored.configure(authored.family,west,east,is_instance_valid(direct_kit) and direct_kit.visible)

func _isolate_station_decor(root:Node)->void:
 # Keep real occupants, trains, moving gates, functional signage and tunnel vaults.
 # Change the visibility layers of old decor instead of retoggling entire dynamic hall nodes each frame.
 if root==authored or root==s.gate_fin or root==other or root==s.train:return
 if root.name.begins_with("Passenger") or root.name=="NamedDunya":return
 if root is MeshInstance3D or root is MultiMeshInstance3D:root.layers=0
 if root is Light3D:root.light_cull_mask=0;root.shadow_enabled=false
 for n in root.get_children():_isolate_station_decor(n)

var exhibit_lights:Array[OmniLight3D]=[]
var wing_lights:Array[OmniLight3D]=[]
var wing_light_home:Array[Vector3]=[]
var station_art = preload("res://scripts/transit/metro_station_art.gd").new()
var station_atelier=preload("res://scripts/transit/metro_station_atelier.gd").new()
var lane_deck:Node3D
var other:Node3D
var other_doors:MultiMesh
var other_last_slide:=-1.
var other_cab_geometry:=0
var lane_doors_signs:Array[Label3D]=[]
var lane_offer_revision:Array[int]=[-1,-1]
var leg_sign:=1.
var station_role:=""
var profile_meshes:Array[MultiMesh]=[]
var profile_fixtures:Node3D
var profile_badges:Array[Label3D]=[]


func install(host,env:Environment)->void:
 s=host
 platform.name="StationArchitecture"
 s.root_3d.add_child(platform)
 for child in s.root_3d.get_children():
  if child==platform or child==s.train or child==s.audio or not child is Node3D or child is Camera3D or child is WorldEnvironment:continue
  if child is AudioStreamPlayer3D and child not in [s.escalator_audio,s.platform_audio,s.chatter_audio]:continue
  child.reparent(platform,false)
 for source in [s.platform_audio,s.escalator_audio,s.chatter_audio]:
  if is_instance_valid(source) and source.get_parent()!=platform:source.reparent(platform,false)
 env.ambient_light_color=Color("#b9c9de")
 env.ambient_light_energy=.245
 env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
 env.tonemap_exposure=1.13
 env.tonemap_white=3.1
 env.fog_enabled=true;env.fog_light_color=Color("#111c26")
 env.fog_density=.009;env.fog_sky_affect=0.
 fascia.roughness=.28;fascia.metallic=.29
 accent.roughness=.28;accent.metallic=.52
 for m in [lamp,gate_light]:
  m.emission_enabled=true;m.emission_energy_multiplier=1.35
 for index in 4:
  var m:=StandardMaterial3D.new()
  m.vertex_color_use_as_albedo=true
  m.roughness=[.72,.24,.31,.52][index]
  m.metallic=[0.,.58,.16,0.][index]
  if index==3:m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
  styles.append(m)
 # Re-aim two existing shadowless platform fixtures at the paired reliefs.
 # No new lights: coverage now includes the previously dark opposite deck.
 for f in platform.get_children():
  if not f is OmniLight3D:continue
  if absf(f.position.z-22.)>.01 or absf(f.position.y-(Y+3.56))>.01:continue
  if absf(absf(f.position.x)-8.)>.01:
   wing_lights.append(f);wing_light_home.append(f.position)
   continue
  var near:bool=f.position.x<0.
  f.position=Vector3(-10. if near else 10.,Y+2.60,17.90 if near else Track.MIRROR-17.90)
  f.light_energy=1.62;f.omni_range=5.;exhibit_lights.append(f)
 _init_surface_materials()
 _building()
 _landing_returns()
 _two_tracks()
 if s.game.level.model.generation==Express.GENERATION:_direct_shaft()
 _track_backdrop()
 if s.services_plan.enabled:
  _extended_hall()
  link.install(self)
  vehicle.install(s.train,s.operator_id,_has_municipal_consist())
 else:_car()
 _cast()
 _mount_platform_profiles()
 station_art.install(platform)
 station_atelier.install(platform,s.FONT,s.game.transit_network.stops)
 _batch(s.legacy_entrance,shell_finish)
 _batch(s.legacy_platform_trim,shell_finish)
 _batch(s.track_shell,shell_finish)
 _batch(s.concourse_hardware,fare_finish)
 for tread in s.steps:tread.material_override=fare_finish
 _theme(s.current_stop)
 _batch(platform)
 if not s.services_plan.enabled:_batch(s.train)
 _proxy_car()
 _tunnel()
 if authored_enabled:
  _isolate_station_decor(platform)
  env.ambient_light_color=Color("#c5cac8");env.ambient_light_energy=.46
 riders.install(s,platform)
 s.camera.far=69. if OS.has_feature("mobile") else 88.

func _init_surface_materials()->void:
 shell_finish.shader=preload("res://scripts/transit/metro_shell_finish.gdshader")
 fare_finish.shader=shell_finish.shader
 ballast_finish.shader=shell_finish.shader
 fare_finish.set_shader_parameter("local_scale",.83)
 ballast_finish.set_shader_parameter("surface_role",3)
 ballast_finish.set_shader_parameter("local_scale",.56)

func _piece(parent:Node3D,p:Vector3,d:Vector3,c:String,finish:=0)->MeshInstance3D:
 var mesh:MeshInstance3D=s._box(p,d,c,0.,parent)
 mesh.set_meta("finish",finish)
 return mesh

func _custom(parent:Node3D,p:Vector3,d:Vector3,mat:StandardMaterial3D)->MeshInstance3D:
 var mesh:MeshInstance3D=s._box(p,d,"ffffff",0.,parent)
 mesh.material_override=mat
 mesh.set_meta("independent",true)
 return mesh

func _label(parent:Node3D,p:Vector3,heading:float,pitch:float)->Label3D:
 var glyph:=Label3D.new()
 glyph.font=s.FONT;glyph.font_size=52;glyph.pixel_size=pitch
 glyph.modulate=Color("#ffe5a8");glyph.outline_size=0
 glyph.position=p;glyph.rotation.y=heading;glyph.shaded=false
 parent.add_child(glyph)
 return glyph

func _building()->void:
 # Honey-brass directional lines lead from the kiosk to the platform.
 for side in [-1.,1.]:
  _piece(s.legacy_entrance,Vector3(side*1.08,.015,-.4),Vector3(.048,.011,8.5),"dbb878",1)
  _piece(s.legacy_entrance,Vector3(side*4.77,1.1,-1.7),Vector3(.07,.08,11.38),"d49d64",1)
  _piece(s.legacy_entrance,Vector3(side*4.74,3.21,-1.75),Vector3(.16,.055,11.35),"ffdda1",3)
  for z in range(-7,4,2):
   _piece(s.legacy_entrance,Vector3(side*4.73,2.,z),Vector3(.13,2.4,.065),"313934",1)
  # Rail and the warm hairline along the escalator tunnel.
  var slope:=atan2(6.4,12.)
  for pair in [[.22,"99663e"],[.56,"ffd28b"],[1.6,"2c3b42"]]:
   var edge:=_piece(s.legacy_entrance,Vector3(side*2.15,float(pair[0])-3.2,10.),Vector3(.085,.072,13.55),pair[1],3 if pair[0]==.56 else 1)
   edge.rotation.x=slope
  for i in 12:
   var z:=4.42+i
   _piece(s.legacy_entrance,Vector3(side*1.89,s._floor(Vector2(0,z))+.3,z),Vector3(.21,.10,.46),"f5d992",3)
 # Perforated kiosk grille, lit fares and two distinct card reader lights.
 for i in 16:_piece(s.concourse_hardware,Vector3(-4.58+.14*i,.56,-1.794),Vector3(.056,.9,.047),"336462",1)
 _piece(s.concourse_hardware,Vector3(-3.55,2.23,-3.15),Vector3(2.56,.54,.09),"122e38",2)
 var kiosk_sign:Label3D=s._sign("КАССА    /    8",Vector3(-3.55,2.23,-3.21),.0035,PI,platform)
 kiosk_sign.double_sided=false
 _custom(platform,Vector3(0,1.49,2.24),Vector3(.37,.04,.027),gate_light)
 # Brushed steel on the gates, edge nosings and jambs.
 for x in [-3.32,-1.52,1.52,3.32]:
  _piece(s.concourse_hardware,Vector3(x,.46,2.28),Vector3(.22,.91,.93),"536878",1)
  _piece(s.concourse_hardware,Vector3(x,1.02,2.28),Vector3(.23,.18,.96),"a8a395",1)
 for sign in [-1.,1.]:
  _custom(s.legacy_platform_trim,Vector3(sign*9.,Y+2.86,17.41),Vector3(9.85,.56,.11),fascia)
  wayfinding.append(_label(s.legacy_platform_trim,Vector3(sign*9.,Y+2.88,17.49),0.,.004))
  for j in 17:
   var x:float=sign*(4.4+.55*j)
   if absf(x)>7.55 and absf(x)<12.5:continue # leave a clear sightline to the exhibits
   _piece(s.legacy_platform_trim,Vector3(x,Y+2.,16.71),Vector3(.048,3.68,.24),"354346",1)
  for x in [4.,8.,12.]:
   # The metallic shoe casts a real contact shadow; station enamel inlay.
   _piece(s.legacy_platform_trim,Vector3(sign*x,Y+.15,17.1),Vector3(.88,.29,.88),"394443",1)
   _custom(s.legacy_platform_trim,Vector3(sign*x,Y+1.92,17.47),Vector3(.55,2.98,.115),fascia)
   _custom(s.legacy_platform_trim,Vector3(sign*x,Y+1.92,17.54),Vector3(.067,2.98,.035),accent)
   _piece(s.legacy_platform_trim,Vector3(sign*x,Y+3.44,17.1),Vector3(1.08,.16,.96),"b79268",1)
  # Vault ribs and indirect light follow the length of the platform.
  for i in 5:
   var a:=.13+float(i)*.28
   var z:float=22.3+sign*4.24*sin(a)
   var h:float=Y+2.92+1.02*cos(a)
   var panel:=_piece(s.legacy_platform_trim,Vector3(-4.2,h,z),Vector3(21.0,.18,1.22),"596369",1)
   panel.rotation.x=sign*.25*sin(a)
   _piece(s.legacy_platform_trim,Vector3(-4.2,h-.106,z),Vector3(21.0,.035,.038),"27373b",1)
  _custom(s.legacy_platform_trim,Vector3(0,Y+3.47,22.3+sign*2.54),Vector3(28.8,.046,.16),lamp)
 _custom(platform,Vector3(0,Y+1.42,31.75),Vector3(33.8,.11,.08),accent)
 for i in range(-12,13,3):
  _piece(platform,Vector3(i,Y+.022,25.79),Vector3(1.61,.018,.081),"fce694",3)
  _piece(platform,Vector3(i,Y+.016,25.47),Vector3(1.48,.013,.26),"9c8b58",1)
  for j in 7:_piece(platform,Vector3(i-.6+.2*j,Y+.029,25.47),Vector3(.088,.02,.225),"d6b764",1)
  _custom(platform,Vector3(i,Y+2.,31.745),Vector3(2.92,.17,.08),fascia)
 for i in range(-14,15,2):
  _piece(s.legacy_platform_trim,Vector3(i,Y+.010,22.12),Vector3(.50,.005,6.11),"5c6262",2)
 _custom(platform,Vector3(0,Y+2.58,15.78),Vector3(4.62,.49,.1),fascia)
 wayfinding.append(_label(platform,Vector3(0,Y+2.59,15.70),PI,.0038))
 # Track-side utility conduit and recognizable station motifs.
 roof=Node3D.new();platform.add_child(roof)
 for x in range(-12,13,4):
  _custom(roof,Vector3(x,Y+3.69,22.),Vector3(.093,.52,.093),accent)
  _custom(roof,Vector3(x,Y+3.34,22.),Vector3(1.7,.1,.4),lamp)
  _custom(roof,Vector3(x,Y+3.43,22.),Vector3(1.94,.085,.58),fascia)
 for z in [27.95,30.77]:
  _piece(platform,Vector3(0,Y-.5,z),Vector3(35.,.15,.095),"b1b8c2",1)

func _two_tracks()->void:
 # The station shares one structural shell. The second roadbed is visible
 # across the intermediate piers, not another instanced station or map scene.
 lane_deck=Node3D.new();lane_deck.name="TrackTwoPlatform";platform.add_child(lane_deck)
 _piece(s.track_shell,Vector3(0,Y-.14,47.98),Vector3(29.,.27,11.25),"6e7971",2)
 _piece(s.track_shell,Vector3(0,Y+1.90,52.92),Vector3(29.1,4.04,.24),"486365")
 _piece(lane_deck,Vector3(0,Y+.022,Track.MIRROR-26.23),Vector3(29.,.037,.31),"dbb364",3)
 _piece(s.track_shell,Vector3(0,Y-1.11,Track.FAR_Z),Vector3(68.,.27,5.60),"202b30").set_meta("ballast",true)
 for offset in [-.69,.69]:
  _piece(lane_deck,Vector3(0,Y-1.,Track.FAR_Z+offset),Vector3(69.,.13,.13),"87908c",1).set_meta("running_steel",true)
 for x in range(-34,35):_piece(lane_deck,Vector3(x,Y-1.01,Track.FAR_Z),Vector3(.23,.10,2.31),"413b36")
 for x in range(-15,16,3):
  _piece(s.legacy_platform_trim,Vector3(x,Y+1.76,51.5),Vector3(.54,3.53,.52),"81958d")
  _piece(lane_deck,Vector3(x,Y+1.37,34.5),Vector3(.66,4.82,.68),"4b6a67")
  _piece(s.legacy_platform_trim,Vector3(x,Y+3.24,48.08),Vector3(1.98,.042,.15),"e6fcf1",3)
  _piece(lane_deck,Vector3(x,Y-.028,42.81),Vector3(1.12,.032,.29),"e9bd78",1)
  _piece(s.legacy_platform_trim,Vector3(x,Y+3.23,51.79),Vector3(2.64,.035,.086),"aec9b8",3)
 for x in [-10.,9.]:
  _piece(s.legacy_platform_trim,Vector3(-x,Y+.46,Track.MIRROR-19.15),Vector3(2.65,.14,.51),"5b6358",2)
 if s.game.level.model.generation==Express.GENERATION:
  # Open only the aperture for the physical escalator shaft. The same
  # reusable deck still has a closed roof at stops without that shaft.
  _piece(s.track_shell,Vector3(-5.,Y+4.1,39.475),Vector3(23.,.18,4.65),"203539")
  _piece(s.track_shell,Vector3(-6.851,Y+4.1,47.525),Vector3(19.298,.18,11.45),"203539")
  _piece(s.track_shell,Vector3(5.831,Y+4.1,47.525),Vector3(1.338,.18,11.45),"203539")
  terminal_cover=_piece(lane_deck,Vector3(4.,Y+4.1,47.525),Vector3(2.324,.18,11.45),"203539")
  terminal_cover.set_meta("independent",true)
  terminal_cover.material_override=shell_finish
 else:_piece(s.track_shell,Vector3(-5.0,Y+4.1,45.2),Vector3(23.0,.18,16.1),"203539")
 passage_kit=Node3D.new();passage_kit.name="AcrossTracks";platform.add_child(passage_kit)
 var raised:=Y+Track.BRIDGE_LIFT
 var half_span:=(Track.MIRROR-2.*Track.LANDING)*.5
 _piece(passage_kit,Vector3(Track.BRIDGE_X,raised-.096,Track.MIRROR*.5),Vector3(2.30,.192,2.*half_span+.12),"496466",2)
 for ledge in [-1.,1.]:
  var x:float=Track.BRIDGE_X+ledge*1.08
  _piece(passage_kit,Vector3(x,raised+.96,Track.MIRROR*.5),Vector3(.10,.087,2.*half_span),"d0bf97",1)
  for i in 14:
   var z:=Track.LANDING+.78+float(i)*(2.*half_span-1.56)/13.
   _piece(passage_kit,Vector3(x,raised+.48,z),Vector3(.08,.94,.078),"686e59",1)
   if i%2==0:_piece(passage_kit,Vector3(x,raised+.52,z+.45),Vector3(.045,.75,.86),"506c70",2)
 for deck in [Track.LANDING,Track.MIRROR-Track.LANDING]:
  for i in 24:
   var x:=Track.RAMP_START+float(i)*.22
   var y:=Track.floor_at(Vector2(x,deck))
   _piece(passage_kit,Vector3(x,y-.028,deck),Vector3(.225,.19,2.12),"68847d",2)
   if i%4==0:
    for side in [-1.,1.]:
     _piece(passage_kit,Vector3(x,y+.44,deck+side*1.00),Vector3(.051,.88,.051),"b3b0a1",1)
  for side in [-1.,1.]:
   var rail:=_piece(passage_kit,Vector3(9.55,Y+2.98,deck+side*1.0),Vector3(6.60,.08,.08),"cebb99",1)
   rail.rotation.z=atan2(Track.BRIDGE_LIFT,5.09)
  _piece(passage_kit,Vector3(7.2,Y+2.56,deck-.58),Vector3(.071,.42,2.36),"214349",2)
 # The passage and opposite platform share two common finishes.
 # Keep their blackbody/metal tints in instance colour, not draw calls.
 for piece in passage_kit.get_children():
  if piece is MeshInstance3D:piece.reparent(lane_deck,false)
 for piece in lane_deck.get_children():
  if piece is MeshInstance3D and piece.get_meta("finish",0)!=3:piece.set_meta("finish",0)
 _batch(lane_deck,shell_finish)
 s._sign("ПУТЬ 2 · ПЕРЕХОД",Vector3(7.10,Y+2.56,Track.LANDING-.58),.00296,-PI/2,platform)
 s._sign("ПУТЬ 1 · В ГОРОД",Vector3(7.10,Y+2.56,Track.MIRROR-Track.LANDING-.58),.00296,-PI/2,platform)
 for side in 2:
  var sign_z:=21.0 if side==0 else Track.MIRROR-21.0
  var label:=_label(platform,Vector3(0,Y+2.81,sign_z),0. if side==0 else PI,.0032)
  label.text="ПУТЬ %d"%[side+1]
  lane_doors_signs.append(label)
 for k in ["redneck","beaver","spacex"]:
  var kit:=Node3D.new();kit.name=k+"Architecture";platform.add_child(kit)
  for px in range(-12,10,4):
   if absi(px)>=8:continue # display bays keep their original structural columns only
   for zp in [19.68,Track.MIRROR-19.68]:
    if k=="redneck":
     # Braced timber truss and repeated angled supports. Warm open cells.
     for side in [-1.,1.]:
      var post:=_piece(kit,Vector3(px+.5*side,Y+1.93,zp),Vector3(.29,4.01,.36),"765940")
      post.rotation.z=side*.26
      var truss:=_piece(kit,Vector3(px+side,Y+3.51,zp),Vector3(2.15,.24,.31),"a46d48",1)
      truss.rotation.z=side*.20
     _piece(kit,Vector3(px,Y+3.61,zp+.14),Vector3(1.52,.065,.235),"ffcf8b",3)
    elif k=="spacex":
     # Original dark ceramic yokes, overhead ribs and cool pin lights.
     # Not a real-company badge or one of the other skins recoloured.
     var upright:=_piece(kit,Vector3(px-.51,Y+1.63,zp),Vector3(.37,3.42,.58),"152737")
     upright.rotation.z=-.16
     var prong:=_piece(kit,Vector3(px+.73,Y+2.59,zp-.28),Vector3(.265,1.89,.62),"425b72",1)
     prong.rotation.z=.58
     _piece(kit,Vector3(px+.21,Y+3.44,zp-.60),Vector3(2.13,.32,1.18),"202c43",2)
     _piece(kit,Vector3(px+.45,Y+3.241,zp-.54),Vector3(1.43,.052,.19),"a7d8ff",3)
    else:
     # Flood-control arches, pale glazed upper blocks and broad river grilles.
     _piece(kit,Vector3(px,Y+1.88,zp),Vector3(.64,3.53,.49),"97b2ac",2)
     _piece(kit,Vector3(px,Y+2.98,zp),Vector3(2.69,.51,.30),"547f83",2)
     _piece(kit,Vector3(px,Y+3.10,zp+.16),Vector3(2.41,.046,.076),"c9e7df",3)
     for j in 5:
      _piece(kit,Vector3(px-.88+.44*j,Y+.74,zp+.18),Vector3(.063,.93,.057),"c2936c",1)
  if k=="spacex":
   # Dark powder coating shares the opaque batch; retain its cold pin lights.
   for mesh in kit.get_children():
    if mesh.get_meta("finish",0)!=3:mesh.set_meta("finish",0)
  _batch(kit);district_kits[k]=kit

func _landing_returns()->void:
 # Finish the ragged opening where the entrance meets the descent.
 # The stepped path starts at z=4.2 and is all between x -1.40 and 1.40.
 # The alternate route at x=4 has its own small operable visual infill.
 var total_range:=Vector2(-5.04,5.04)
 var returns:Array[Vector2]=[Vector2(total_range.x,-1.50),Vector2(1.50,2.88)]
 for panel:Vector2 in returns:
  var x:=(panel.x+panel.y)*.5
  _piece(s.track_shell,Vector3(x,1.56,4.27),Vector3(panel.y-panel.x,3.8,.14),"765c4d")
  _piece(s.track_shell,Vector3(x,.10,4.16),Vector3(panel.y-panel.x,.19,.07),"594a41")
  _piece(s.track_shell,Vector3(x,2.72,4.18),Vector3(panel.y-panel.x,.103,.08),"a38756")
 _piece(s.track_shell,Vector3(0,3.42,4.28),Vector3(10.08,.40,.22),"77594a")
 express_landing_infill=Node3D.new();express_landing_infill.name="InactiveExpressLandingFinish"
 platform.add_child(express_landing_infill)
 _piece(express_landing_infill,Vector3(3.96,1.47,4.28),Vector3(2.16,3.62,.14),"665445")
 _batch(express_landing_infill,shell_finish)

func _track_backdrop()->void:
 # Both sides of the island between the tracks are visible from waiting
 # zones and carriage windows. Keep the raised crossing aperture exactly
 # as wide as before, and keep every addition away from both rail envelopes.
 var backdrop:=Node3D.new()
 backdrop.name="FinishedTracksideBackdrop"
 platform.add_child(backdrop)
 var edges:=Vector2(Track.BRIDGE_X-Track.HALF_WALK-.28,Track.BRIDGE_X+Track.HALF_WALK+.28)
 for limit:Vector2 in [Vector2(-14.53,edges.x),Vector2(edges.y,14.53)]:
  var length:=limit.y-limit.x
  if length < .09:continue
  var x:=(limit.x+limit.y)*.5
  _piece(backdrop,Vector3(x,Y+1.58,34.50),Vector3(length,5.34,.23),"595049")
  for side:float in [-1.,1.]:
   _piece(backdrop,Vector3(x,Y-0.77,34.5+side*.155),Vector3(length,.47,.091),"48392f")
   _piece(backdrop,Vector3(x,Y+3.75,34.5+side*.155),Vector3(length,.27,.12),"614b3b")
   for yy:float in [Y-.28,Y+1.08,Y+2.86]:
    _piece(backdrop,Vector3(x,yy,34.5+side*.145),Vector3(length,.095,.075),"614b3b",1)
   for bay in range(ceili(length/3.2)):
    var px:=limit.x+.49+bay*3.2
    if px>limit.y-.36:continue
    _piece(backdrop,Vector3(px,Y+1.2,34.50+side*.165),Vector3(.171,3.8,.107),"574839")
    _piece(backdrop,Vector3(px+.91,Y+2.87,34.5+side*.187),Vector3(1.02,.04,.055),"b9a375",3)
 # Cover the track trench fully, except the published pedestrian shaft
 # and white space around the raised bridge. The visual ceiling is
 # split into disjoint pieces; nothing overlays the bridge traversal.
 var vault_runs:Array[Vector2]=[Vector2(-27.94,edges.x),Vector2(edges.y,27.94)]
 if is_instance_valid(direct_kit):
  vault_runs=[Vector2(-27.94,2.77),Vector2(5.23,edges.x),Vector2(edges.y,27.94)]
 for limit:Vector2 in vault_runs:
  var length:=limit.y-limit.x
  _piece(backdrop,Vector3((limit.x+limit.y)*.5,Y+3.96,34.51),Vector3(length,.17,16.35),"485059")
  for rib:float in [limit.x+.10,limit.y-.10]:
   _piece(backdrop,Vector3(rib,Y+3.86,34.51),Vector3(.14,.11,16.33),"60523f")
 # The portal opening itself is not a blank matte. Wrap walls/soffits
 # along the straight 6 m immediately before the moving tunnel pool.
 for lane:float in [Track.NEAR_Z, Track.FAR_Z]:
  for side:float in [-1.,1.]:
   for z_delta:float in [-2.84,2.84]:
    _piece(backdrop,Vector3(side*30.94,Y+1.27,lane+z_delta),Vector3(5.5,4.30,.16),"26373f")
   _piece(backdrop,Vector3(side*31.15,Y+3.46,lane),Vector3(5.9,.18,5.87),"41515c")
   _piece(backdrop,Vector3(side*28.28,Y+3.55,lane),Vector3(.37,.45,6.14),"61737c",1)
   for z_delta:float in [-2.88,2.88]:
    _piece(backdrop,Vector3(side*28.28,Y+1.28,lane+z_delta),Vector3(.37,4.3,.33),"61737c",1)
 _batch(backdrop,shell_finish)

func _direct_shaft()->void:
 direct_kit=Node3D.new();direct_kit.name="DirectTrackTwo";platform.add_child(direct_kit)
 direct_belt=ShaderMaterial.new()
 direct_belt.shader=preload("res://scripts/transit/metro_direct_belt.gdshader")
 styles.append(direct_belt)
 for section in [[Direct.TOP,18.],[18.,31.],[31.,Direct.FALL],[Direct.FALL,Direct.BOTTOM-.50],[Direct.BOTTOM-.50,Direct.BOTTOM]]:
  var a:float=section[0];var b:float=section[1]
  var start:=Direct.elevation(a);var end:=Direct.elevation(b)
  var length:=Vector2(b-a,end-start).length()
  var tilt:=atan2(start-end,b-a)
  var z:=(a+b)*.5
  var y:=(start+end)*.5
  var tread:=_piece(direct_kit,Vector3(Direct.X,y-.078,z),Vector3(2.14,.156,length+.018),"4c5450",4)
  tread.rotation.x=tilt
  for side in [-1.,1.]:
   var shoulder:=Direct.X+float(side)*1.03
   var wall:=_piece(direct_kit,Vector3(shoulder,y+1.12,z),Vector3(.095,2.24,length+.012),"2a3e42")
   wall.rotation.x=tilt
   var rail:=_piece(direct_kit,Vector3(shoulder-float(side)*.065,y+.93,z),Vector3(.055,.058,length+.012),"e2b65b",3)
   rail.rotation.x=tilt
  if b-a>2.:
   var ceiling:=_piece(direct_kit,Vector3(Direct.X,y+2.34,z),Vector3(2.21,.12,length+.016),"293139")
   ceiling.rotation.x=tilt
   var lamp_strip:=_piece(direct_kit,Vector3(Direct.X,y+2.26,z),Vector3(.085,.029,length-.35),"bedac9",3)
   lamp_strip.rotation.x=tilt
 for z:float in [Direct.TOP,Direct.BOTTOM]:
  _piece(direct_kit,Vector3(Direct.X,Direct.elevation(z)+.017,z),Vector3(2.16,.026,.13),"c4a364")
 for z in [8.,24.,39.,49.]:
  s._light(Vector3(Direct.X,Direct.elevation(z)+2.1,z),"aaccc2",.74,5.6,direct_kit)
 direct_sign=_label(direct_kit,Vector3(Direct.X,2.42,Direct.TOP+.05),PI,.0027)
 s._sign("←  ПУТЬ 2      ПУТЬ 1  ↑",Vector3(0,2.98,3.54),.0032,PI,direct_kit)
 s._sign("В ГОРОД  ↑",Vector3(Direct.X,Y+2.32,Direct.BOTTOM+1.50),.004,PI,direct_kit)
 s._sign("ПЛАТФОРМА  →",Vector3(Direct.X,Y+1.92,Direct.BOTTOM+1.27),.0032,PI,direct_kit)
 _batch(direct_kit,shell_finish)

func _extended_hall()->void:
 # Two 56 m decks for the long three-car sets. The uncovered centre
 # aperture above the pre-existing footbridge stays clear on both levels.
 for sign_x in [-1.,1.]:
  var x:float=21.25*sign_x
  for side in 2:
   var deck_length:=26.38-LinkSpec.MOUTH
   var deck_centre:=LinkSpec.MOUTH+deck_length*.5
   var z:=deck_centre if side==0 else Track.MIRROR-deck_centre
   var edge:=26.23 if side==0 else Track.MIRROR-26.23
   _piece(s.track_shell,Vector3(x,Y-.13,z),Vector3(13.5,.26,deck_length),"596e6d")
   _piece(s.track_shell,Vector3(x,Y+4.1,z),Vector3(13.5,.2,deck_length),"273341")
   _piece(platform,Vector3(x,Y+.02,edge),Vector3(13.5,.04,.32),"f6c96e",3)
   _piece(s.track_shell,Vector3(sign_x*27.77,Y+1.94,z),Vector3(.34,3.91,11.45),"365360")
   for k in range(15,28,3):
    _piece(platform,Vector3(sign_x*k,Y+3.81,z),Vector3(1.95,.115,.16),"d3f7fe",3)
    _piece(platform,Vector3(sign_x*k,Y+.025,edge+(.44 if side else -.44)),Vector3(1.3,.02,.11),"f8c76f",3)
  _piece(s.track_shell,Vector3(x,Y+1.9,52.92),Vector3(13.5,4.04,.24),"466172")
  _piece(s.track_shell,Vector3(sign_x*16.55,Y+1.84,16.),Vector3(4.1,3.68,.22),"375468")
  _piece(s.track_shell,Vector3(sign_x*24.7,Y+1.84,16.),Vector3(6.55,3.68,.22),"375468")
  _piece(s.track_shell,Vector3(x,Y+1.58,34.5),Vector3(13.50,5.34,.25),"233544")
  _piece(platform,Vector3(x,Y+2.45,34.33),Vector3(9.3,.125,.08),"ffd08f",3)
  _piece(platform,Vector3(x,Y+2.45,34.67),Vector3(9.3,.125,.08),"ffd08f",3)

func _car()->void:
 var train:Node3D=s.train
 # A long dark window mask, warm light bands, inset cab and steel bumpers.
 for sign in [-1.,1.]:
  var x:float=sign*8.15
  _piece(train,Vector3(x,1.53,0),Vector3(.21,1.47,4.14),"121e29",2)
  _piece(train,Vector3(x+sign*.14,1.48,0),Vector3(.06,.97,3.58),"24445b",1)
  _piece(train,Vector3(x+sign*.18,1.46,0),Vector3(.018,1.07,.075),"60757b",1)
  _piece(train,Vector3(x+sign*.035,.35,0),Vector3(.33,.56,4.12),"183b50",2)
  _piece(train,Vector3(x+sign*.14,.762,0),Vector3(.085,.075,4.03),"e2ce96",3)
  for edge in [-1.,1.]:
   var cheek:=_piece(train,Vector3(x,1.25,edge*2.12),Vector3(.25,2.36,.41),"274950",1)
   cheek.rotation.y=sign*edge*.66
   _piece(train,Vector3(x+sign*.24,.65,edge*1.42),Vector3(.08,.14,.53),"fff2ce" if sign<0. else "f75b39",3)
  _piece(train,Vector3(x+sign*.14,2.2,0),Vector3(.055,.34,2.83),"101b23",2)
  destination.append(_label(train,Vector3(x+sign*.18,2.19,0),sign*PI*.5,.0031))
  _piece(train,Vector3(0,2.63,sign*2.267),Vector3(16.,.13,.14),"183544",1)
  _piece(train,Vector3(0,.067,sign*2.30),Vector3(15.91,.083,.05),"ebb971",1)
  _piece(train,Vector3(0,2.36,sign*.91),Vector3(15.38,.043,.115),"ffefca",3)
  _piece(train,Vector3(0,2.47,sign*1.1),Vector3(15.65,.094,.72),"232f39",1)
 for x in [-6.9,-2.5,2.5,6.9]:
  var w:=2.17 if absf(x)>6. else 3.04
  for y in [.34,.78]:
   _piece(train,Vector3(x,y,-2.332),Vector3(w,.044,.04),"cee2da",1)
  _piece(train,Vector3(x,.63,-2.339),Vector3(w,.072,.036),"f1ba6d",1)
  _piece(train,Vector3(x,1.00,-2.31),Vector3(w,.042,.076),"182328",2)
  _piece(train,Vector3(x,1.75,-2.31),Vector3(w,.046,.081),"182328",2)
  for side in [-1.,1.]:
   _piece(train,Vector3(x+side*(w*.5-.043),1.37,-2.31),Vector3(.08,.775,.081),"182328",2)
 for mark in s.MARKS:
  _piece(train,Vector3(mark,.017,-2.08),Vector3(1.73,.021,.12),"ffb54d",3)
  _piece(train,Vector3(mark,2.372,-2.344),Vector3(2.41,.335,.044),"142530",2)
  destination.append(_label(train,Vector3(mark,2.362,-2.38),PI,.0027))
  _piece(train,Vector3(mark,2.231,-2.13),Vector3(2.22,.264,.05),"132a33",2)
  var inner:=_label(train,Vector3(mark,2.234,-2.08),0.,.0022)
  inner.set_meta("next_stop",true)
  destination.append(inner)
 cabin.install(self)

func cabin_clear(p:Vector2)->bool:
 return vehicle.clear(p) if s.services_plan.enabled else cabin.clear(p)

func _has_municipal_consist()->bool:
 var pack=s.game.level.model.world_pack
 return pack!=null and pack.metropolis!=null

func _proxy_car()->void:
 # Same footprint, voids and timing as the service across the tracks.
 # This is an exterior mesh, not a second 3D viewport/cabin/PA/crowd.
 other=Node3D.new();other.name="NeighbourConsist";s.root_3d.add_child(other)
 if s.services_plan.enabled:
  other_vehicle.install(other,s.operator_id,_has_municipal_consist())
  other.hide()
  return
 for band in [[-.09,.18,"34494d"],[2.63,.17,"183544"]]:
  _piece(other,Vector3(0,band[0],0),Vector3(16.18,band[1],4.36),band[2],2)
 for sign in [-1.,1.]:
  _piece(other,Vector3(sign*8.1,1.33,0),Vector3(.19,2.47,4.39),"31525a",2)
  _piece(other,Vector3(sign*8.204,1.72,0),Vector3(.035,.96,3.67),"193546")
  for z in [-1.43,1.43]:
   _piece(other,Vector3(sign*8.22,.66,z),Vector3(.048,.17,.48),"f8dfb0" if sign<0 else "db5c3f",3)
  for band in [[.54,1.06,"406e71"],[2.22,.74,"acc4b4"],[1.40,.72,"253d4a"]]:
   if sign<0.:continue
   _piece(other,Vector3(0,band[0],2.20),Vector3(16.0,band[1],.10),band[2])
 for x:float in [-6.90,-2.50,2.50,6.90]:
  var width:=2.14 if absf(x)>6. else 3.08
  _piece(other,Vector3(x,.57,-2.18),Vector3(width,1.04,.10),"407379")
  _piece(other,Vector3(x,1.68,-2.18),Vector3(width,1.18,.10),"345561")
  _piece(other,Vector3(x,2.20,-2.21),Vector3(width,.16,.10),"a0bbae")
 _piece(other,Vector3(0,2.46,-2.19),Vector3(16.12,.36,.10),"a0bbae")
 # Run the distant silhouette through one material, leave only signal lamps
 # unlit, and put all moving leaves AND windows into one additional draw.
 for mesh in other.get_children():
  if mesh.get_meta("finish",0)!=3:mesh.set_meta("finish",0)
 _batch(other)
 other_cab_geometry=other.get_child_count()
 other_doors=MultiMesh.new()
 other_doors.transform_format=MultiMesh.TRANSFORM_3D
 other_doors.use_colors=true
 other_doors.mesh=BoxMesh.new()
 other_doors.instance_count=s.doors.size()*2
 other_doors.custom_aabb=AABB(Vector3(-8.,0.,-2.36),Vector3(16.,2.28,.28))
 for i in s.doors.size():
  other_doors.set_instance_color(2*i,Color("a0afa2"))
  other_doors.set_instance_color(2*i+1,Color("30525f"))
 var door_node:=MultiMeshInstance3D.new()
 door_node.name="DoorLod"
 door_node.multimesh=other_doors;door_node.material_override=styles[0]
 door_node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 other.add_child(door_node)
 _update_other_leaves(0.)
 other.hide()

func hide_other()->void:
 if is_instance_valid(other):other.hide()

func show_other(active_side:int,clock)->void:
 if not is_instance_valid(other):return
 var side:=1-active_side
 other.visible=clock.visible() and platform.visible and s.pose.y>=15.
 if not other.visible:return
 other.position=Vector3(origin+clock.offset()*Track.sign_of(side),Y,Track.z(side))
 other.rotation.y=Track.heading(side)
 if s.services_plan.enabled:
  if neighbour_run!=clock.current.run_id:
   neighbour_run=clock.current.run_id
   neighbour_legend=s._track_offer(side)
  other_vehicle.sync(clock.current.operator_id,clock.slide,neighbour_legend)
 else:_update_other_leaves(clock.slide)

func _update_other_leaves(slide:float)->void:
 if is_equal_approx(slide,other_last_slide):return
 other_last_slide=slide
 var leaf_basis:=Basis.from_scale(Vector3(.865,2.16,.084))
 var glass_basis:=Basis.from_scale(Vector3(.55,.77,.027))
 for i in s.doors.size():
  var sign_x:float=-1. if i%2==0 else 1.
  var x:float=s.MARKS[i/2]+sign_x*(.437+.79*slide)
  other_doors.set_instance_transform(2*i,Transform3D(leaf_basis,Vector3(x,1.10,-2.205)))
  other_doors.set_instance_transform(2*i+1,Transform3D(glass_basis,Vector3(x,1.51,-2.253)))


func _cast()->void:
 # One downlight follows the nearest bank of high-level fixtures. Static
 # fill and emissive strips approximate indirect bounce on mobile.
 pool=SpotLight3D.new();platform.add_child(pool)
 pool.rotation.x=-PI*.5;pool.spot_range=8.
 pool.spot_angle=57.;pool.spot_attenuation=1.2
 pool.light_energy=2.2;pool.shadow_enabled=not OS.has_feature("mobile")
 pool.shadow_bias=.04;pool.shadow_normal_bias=.55
 bounce=OmniLight3D.new();s.train.add_child(bounce)
 bounce.position=Vector3(0,1.58,-1.47);bounce.omni_range=5.8
 bounce.light_color=Color("#ffbc72");bounce.light_energy=.24

func static_batch_footprint()->int:
 # Visible groups in the station hierarchy and detailed car. Tunnel
 # segments are measured separately; mutually exclusive themes aren't
 # double charged. This is submission count, not frame time.
 return _count_batches(platform)+_count_batches(s.train)+_count_batches(other)

func static_active_design_batches()->int:
 var batches:=batch_count-other_cab_geometry
 for node in district_kits.values():
  if not node.visible:batches-=_count_batches(node,true)
 for node in [s.legacy_platform_trim,s.legacy_entrance]:
  if not node.visible:batches-=_count_batches(node,true)
 return batches

func _count_batches(parent:Node3D,include_hidden:=false)->int:
 if not include_hidden and not parent.visible:return 0
 var count:=int(parent is MultiMeshInstance3D)
 for child in parent.get_children():
  if child is Node3D:count+=_count_batches(child,include_hidden)
 return count

func _mount_platform_profiles()->void:
 # Two compact batches rebuilt by transform on a station change only.
 # Which arrangement is installed is defined by route use, not palette.
 profile_fixtures=Node3D.new();profile_fixtures.name="StationProgramme"
 platform.add_child(profile_fixtures)
 for finish in [0,3]:
  var mesh:=MultiMesh.new()
  mesh.transform_format=MultiMesh.TRANSFORM_3D
  mesh.use_colors=true;mesh.mesh=BoxMesh.new()
  mesh.instance_count=44;mesh.visible_instance_count=0
  var batch:=MultiMeshInstance3D.new()
  batch.multimesh=mesh;batch.material_override=styles[finish]
  batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  profile_fixtures.add_child(batch)
  profile_meshes.append(mesh)
 for side in 2:
  var q:=_label(profile_fixtures,Vector3(0,Y+2.84,19.51 if side==0 else 49.49),0. if side==0 else PI,.0025)
  q.modulate=Color("#daedee")
  profile_badges.append(q)

func profile_mount(at:Vector3,scale:Vector3,turn:float)->Vector3:
 var basis:=Basis(Vector3(0,0,1),turn)
 var rotated:=basis.x.abs()*scale.x+basis.y.abs()*scale.y+basis.z.abs()*scale.z
 if Track.bridge_plan_blocked(at,rotated):at.z=19.95 if at.z<Track.MIRROR*.5 else Track.MIRROR-19.95
 return at

func _profile_slot(batch:int,i:int,at:Vector3,scale:Vector3,turn:float,tone:Color)->void:
 var mesh:MultiMesh=profile_meshes[batch]
 mesh.set_instance_transform(i,Transform3D(Basis(Vector3(0,0,1),turn).scaled_local(scale),profile_mount(at,scale,turn)))
 mesh.set_instance_color(i,tone)

func _layout_profile(stop_id:String)->void:
 var routes:=0
 var terminal:=false
 for row:Dictionary in s.game.transit_network.lines:
  if row.mode!="metro" or row.get("service_class","")=="express" or stop_id not in row.stop_ids:continue
  routes+=1
  terminal=terminal or (not row.get("circular",false) and stop_id in [row.stop_ids.front(),row.stop_ids.back()])
 station_role="interchange" if routes>1 else ("terminal" if terminal else "local")
 var lamps_count:=0
 var structure_count:=0
 var seed_variant:=posmod(stop_id.hash(),3)
 var metals:=Color("#546d72") if architecture_tag!="redneck" else Color("#65513c")
 var title:="ПЕРЕСАДОЧНЫЙ УЗЕЛ" if routes>1 else ("КОНЕЧНАЯ · ВЫХОД В ГОРОД" if terminal else "РАЙОННАЯ СТАНЦИЯ")
 for badge in profile_badges:badge.text=title
 for lane in 2:
  var z:=23.1 if lane==0 else Track.MIRROR-23.1
  var wall:=18.56 if lane==0 else Track.MIRROR-18.56
  if routes>1:
   # Raised, diagonal gallery ribs with suspended paired transfer beacons.
   for x:float in [-11.,-5.5,0.,5.5,11.]:
    for sign:float in [-1.,1.]:
     _profile_slot(0,structure_count,Vector3(x+sign*.91,Y+3.78,z),Vector3(1.92,.17,4.02),sign*.32,metals)
     structure_count+=1
     _profile_slot(1,lamps_count,Vector3(x+sign*.70,Y+3.32,z+sign*.47),Vector3(.8,.055,.89),0.,warm.lerp(Color("#a3dffe"),.42))
     lamps_count+=1
  elif terminal:
   # The perimeter reads like an end-of-line concourse: tall shutter banks
   # against outer walls and lights extending across the platform width.
   for i in 11:
    var x:=-12.1+i*2.43
    _profile_slot(0,structure_count,Vector3(x,Y+2.22,wall),Vector3(.32,2.78,.073),0.,metals)
    structure_count+=1
    if i%2!=seed_variant%2:continue
    _profile_slot(1,lamps_count,Vector3(x,Y+3.29,z),Vector3(.113,.064,3.27),0.,warm.lerp(Color("#ff9f59"),.26))
    lamps_count+=1
  else:
   # Short local stops use recognisable islands rather than a continuous
   # vault. Offsetting their positions also varies two stops of one faction.
   for x:float in [-9.8,-3.3,3.3,9.8]:
    var offset:=(float(seed_variant)-1.)*.43
    _profile_slot(0,structure_count,Vector3(x+offset,Y+3.27,z-.95+offset),Vector3(2.27,.13,1.28),0.,metals)
    structure_count+=1
    _profile_slot(1,lamps_count,Vector3(x+offset,Y+3.15,z-.95+offset),Vector3(1.91,.045,.16),0.,warm)
    lamps_count+=1
 profile_meshes[0].visible_instance_count=structure_count
 profile_meshes[1].visible_instance_count=lamps_count

var prepared_hall:Node3D
var retired_hall:Node3D
var prepared_swaps:=0
var prepare_slice_max_us:=0
var last_theme_us:=0

func _prepare_next_hall()->void:
 if is_instance_valid(retired_hall):
  if retired_hall.get_child_count()>0:
   var child:=retired_hall.get_child(0);retired_hall.remove_child(child);child.queue_free()
  else:retired_hall.queue_free();retired_hall=null
 if not s.moving or recycled or not authored_enabled or not is_instance_valid(authored):return
 var owner:=str(s.services_plan.owners.get(s.next_stop.id,s.next_stop.get("faction","neutral")))
 owner=AuthoredHall.family_of(owner)
 if owner==authored.family:return
 if not is_instance_valid(prepared_hall):
  prepared_hall=AuthoredHall.new();prepared_hall.hide();platform.add_child(prepared_hall)
  prepared_hall.begin_prepare(owner)
 if prepared_hall.family==owner and prepared_hall.prepare_active:
  var started:=Time.get_ticks_usec()
  prepared_hall.pump_prepare()
  prepare_slice_max_us=maxi(prepare_slice_max_us,Time.get_ticks_usec()-started)

func _theme(stop:Dictionary)->void:
 var profile_started:=Time.get_ticks_usec()
 tag=str(stop.id)
 if is_instance_valid(direct_kit):
  var destination:=""
  var public_name:=""
  for row in s.game.transit_network.lines:
   if not Express.is_express(row) or stop.id not in row.stop_ids:continue
   if stop.id==row.stop_ids.back():destination=str(s.game.transit_network.stop(row.stop_ids.front()).get("name",""))
   public_name=str(stop.name)
   break
  direct_kit.visible=not public_name.is_empty()
  terminal_cover.visible=not direct_kit.visible
  direct_sign.text="ПУТЬ 2 · ВЫСАДКА" if destination.is_empty() else ("ПУТЬ 2 · "+destination.to_upper())
 express_landing_infill.visible=not is_instance_valid(direct_kit) or not direct_kit.visible
 var style=String(stop.get("faction",""))
 if style.is_empty() and stop.has("cell"):style=s.game.level.model.owner_at(stop.cell)
 if style.is_empty():
  var point:Vector2=stop.get("position",Vector2.ZERO)
  style=s.game.level.model.owner_at(Vector2i((point/800.).floor()))
 # Physical architecture is baked to its founding district, not to the visiting operator.
 architecture_tag=style
 # The load-bearing district kit and platform remain the original build.
 # Reversible fittings (frontage, exhibition, lamps) follow the territorial
 # operator from this visit's snapshot, never the transient foreign train.
 var steward:String=str(s.services_plan.owners.get(tag,style)) if s.services_plan.enabled else style
 authored_enabled=AuthoredHall.exists_for(steward)
 if authored_enabled:
  if authored==null:
   authored=AuthoredHall.new();platform.add_child(authored)
  var west:bool=s.services_plan.enabled and not s.services_plan.adjacent(-1).is_empty()
  var east:bool=s.services_plan.enabled and not s.services_plan.adjacent(1).is_empty()
  if is_instance_valid(prepared_hall):
   if prepared_hall.prepare_ready and prepared_hall.family==AuthoredHall.family_of(steward):
    prepared_swaps+=1
    if is_instance_valid(retired_hall):retired_hall.queue_free()
    retired_hall=authored;retired_hall.hide()
    authored=prepared_hall;prepared_hall=null;authored.show()
   else:
    # Very rapid test/skip or failed background request: correct authored
    # hall still takes priority over showing incomplete art.
    prepared_hall.queue_free();prepared_hall=null
  authored.configure(steward,west,east,is_instance_valid(direct_kit) and direct_kit.visible)
  station_art.entrance_style=steward
  if not stock_masked:
   _isolate_station_decor(platform);stock_masked=true
 else:
  if is_instance_valid(prepared_hall):prepared_hall.queue_free();prepared_hall=null
  station_art.apply(stop, steward)
 var has_platform_art: bool = authored_enabled or not station_art.platform_source.is_empty()
 station_atelier.apply(stop, steward, not has_platform_art)
 s.legacy_platform_trim.visible=not has_platform_art
 roof.visible=not has_platform_art
 var atlas:Texture2D=FINISH_ATLASES.get(steward,FINISH_ATLASES.neutral)
 for finish in [shell_finish,fare_finish,ballast_finish]:
  finish.set_shader_parameter("finish_atlas",atlas)
 for k in district_kits:district_kits[k].visible=k==style and not has_platform_art
 s.legacy_entrance.visible=station_art.entrance_style.is_empty()
 for tread in s.steps:tread.visible=s.legacy_entrance.visible
 var creek: bool = station_art.entrance_style=="beaver"
 if is_instance_valid(s.audio):s.audio.style_descent(s.escalator_audio, creek)
 for source in s.entry_lights:
  source.light_color=Color("#ffe0ad") if creek else (Color("#d0ddd1") if source.position.z<4.2 else Color("#d9ddd1"))
  source.light_energy=1.38 if creek else 1.17
 var key:=str(stop.get("pa_key",""))
 var palette:Array=STYLES[key] if STYLES.has(key) else STYLES.values()[absi(tag.hash())%STYLES.size()]
 fascia.albedo_color=Color(palette[0]);accent.albedo_color=Color(palette[1])
 warm=Color(palette[2])
 # Keep station-specific enamel values but visibly related faction wayfinding.
 fascia.albedo_color=station_atelier.swatches[1].lerp(fascia.albedo_color,.18)
 accent.albedo_color=station_atelier.swatches[4].lerp(accent.albedo_color,.12)
 warm=station_atelier.swatches[5].lerp(warm,.12)
 for f in exhibit_lights:
  f.light_color=Color.WHITE.lerp(warm,.55)
  f.light_energy=({"beaver":1.98,"redneck":1.90,"spacex":1.76,"neutral":1.68,"outcast":1.78}).get(steward,1.62) if has_platform_art else 1.62
 _light_wings(steward, not station_art.wing_source.is_empty())
 _layout_profile(tag)
 if has_platform_art:
  for mesh in profile_meshes:mesh.visible_instance_count=0
 lamp.albedo_color=warm;lamp.emission=warm
 pool.light_color=warm
 for label in wayfinding:label.text=str(stop.name)
 for label in s.station_signs:label.text=str(stop.name)
 # Three distinct overhead profiles: high line, staggered hanging ribbon,
 # and compressed canopy. They have separate light and baffle silhouettes.
 var design:=absi(tag.hash())%3
 roof.scale=Vector3(1.,1.,[1.,2.,.68][design])
 roof.position.z=22.*(1.-roof.scale.z)
 for j in roof.get_child_count()/3:
  var h:=.28*sin(j*1.6) if design==1 else (-.18 if design==2 else .0)
  for k in 3:
   var n:Node3D=roof.get_child(3*j+k)
   n.position.y=Y+[3.69,3.34,3.43][k]+h

 last_theme_us=Time.get_ticks_usec()-profile_started

func _light_wings(steward: String, has_wings: bool) -> void:
 # Four existing shadowless sources move to the four authored end bays.
 # No new lights or moving sources per frame. Old layouts retain the
 # original six platform luminaires when their art is missing.
 var tints := {"beaver":"ffca8d","redneck":"ffd7af","spacex":"9ee3fc","neutral":"cbd5ac","outcast":"edaf86"}
 var gains := {"beaver":1.72,"redneck":1.78,"spacex":1.72,"neutral":2.37,"outcast":2.18}
 for i in wing_lights.size():
  var light := wing_lights[i]
  var home := wing_light_home[i]
  var near := absf(home.x)>8.
  light.position=Vector3(signf(home.x)*22.25,Y+2.94,19.5 if near else Track.MIRROR-19.5) if has_wings else home
  light.light_color=Color(tints.get(steward,"d6dedb")) if has_wings else Color("#c5d5c7")
  light.light_energy=gains.get(steward,1.80) if has_wings else 1.2
  light.omni_range=9.4 if has_wings else 6.
  light.omni_attenuation=1.27 if has_wings else 1.35

func _batch(parent:Node3D,override_finish:Material=null)->void:
 # Collapse hundreds of static panels by finish. One shared native BoxMesh
 # and instance colours per finish, no per-frame mesh rebuilding.
 var batches:={}
 for child in parent.get_children():
  if not child is MeshInstance3D or not child.mesh is BoxMesh:continue
  if child==s.gate_fin or child in s.steps or child.get_meta("independent",false):continue
  var finish:int=child.get_meta("finish",3 if child.material_override is StandardMaterial3D and child.material_override.emission_enabled else 0)
  if override_finish!=null:
   if child.get_meta("ballast",false):finish=-2
   elif child.get_meta("running_steel",false):finish=1
   elif finish not in [3,4]:finish=-1
  if not batches.has(finish):batches[finish]=[]
  batches[finish].append(child)
 for finish in batches:
  var list:Array=batches[finish]
  var models:=MultiMesh.new()
  models.transform_format=MultiMesh.TRANSFORM_3D
  models.use_colors=true
  models.mesh=BoxMesh.new();models.instance_count=list.size()
  for i in list.size():
   var item:MeshInstance3D=list[i]
   var t:=item.transform
   t.basis=t.basis.scaled_local(item.mesh.size)
   models.set_instance_transform(i,t)
   models.set_instance_color(i,item.material_override.albedo_color if item.material_override is StandardMaterial3D else Color.WHITE)
   parent.remove_child(item)
   item.free()
  var node:=MultiMeshInstance3D.new();node.multimesh=models
  node.material_override=ballast_finish if finish==-2 else (override_finish if finish==-1 else styles[finish])
  if finish<0:node.set_meta("station_surface","ballast" if finish==-2 else "architecture")
  if OS.has_feature("mobile") or finish>=3:node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  parent.add_child(node)
  static_pieces+=list.size();batch_count+=1

func _tunnel()->void:
 var base:=Node3D.new();s.root_3d.add_child(base)
 if s.services_plan.enabled:
  # Each original Sculta tunnel module has no end face. All repetitions of
  # one style share a single draw batch per material surface, not 15 scene copies.
  for style in ["beaver","redneck","spacex","outcast","neutral","track"]:
   var art:=load(TUNNEL_ART_DIR+style+".scn") as PackedScene
   if art==null:push_error("Missing tunnel art "+style);continue
   var imported:=art.instantiate()
   var mesh_node:MeshInstance3D=imported if imported is MeshInstance3D else imported.find_children("*","MeshInstance3D",true,false)[0]
   var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=mesh_node.mesh;mm.instance_count=15;mm.visible_instance_count=0
   var batch:=MultiMeshInstance3D.new();batch.name="TunnelArt_"+style;batch.multimesh=mm;batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
   batch.layers=2
   s.root_3d.add_child(batch);tunnel_batches[style]=batch;imported.free()
  # The cabin light must not shine through its walls onto the distant bore.
  bounce.light_cull_mask &= ~2
  for source in s.train.find_children("*","Light3D",true,false):
   if source not in s.headlights:source.light_cull_mask &= ~2
  arch.append(base)
  for i in range(1,15):
   var row:=Node3D.new();arch.append(row);s.root_3d.add_child(row)
  return
 # Elliptical masonry, steel conduits, sleepers and warm maintenance lamps.
 for i in 12:
  var a:=2.*PI*float(i)/12.
  var tile:=_piece(base,Vector3(0,1.08+2.99*cos(a),3.49*sin(a)),Vector3(8.24,.18,2.0),"18242e")
  tile.rotation.x=a
  var arc:=_piece(base,Vector3(-3.92,1.08+2.82*cos(a),3.31*sin(a)),Vector3(.22,.22,1.99),"354650",1)
  arc.rotation.x=a
 for z in [-1.,1.]:
  for h in [.66,.77,1.91]:
   _piece(base,Vector3(0,h,z*2.93),Vector3(8.16,.058,.068),"95775f",1)
  _piece(base,Vector3(0,-.8,z*.79),Vector3(8.12,.15,.12),"909699",1).set_meta("running_steel",true)
  _piece(base,Vector3(0,1.42,z*2.91),Vector3(1.48,.27,.12),"354652",1)
  _piece(base,Vector3(0,1.43,z*2.83),Vector3(1.24,.14,.08),"ffcf81",3)
  _piece(base,Vector3(0,1.09,z*2.94),Vector3(.14,.28,.09),"cd9559",1)
 _pool_vaults(base)

func _pool_vaults(base:Node3D)->void:
 _batch(base,shell_finish);arch.append(base)
 for i in range(1,15):
  var row:Node3D=base.duplicate()
  arch.append(row);s.root_3d.add_child(row)

func _tunnel_owner(stop:Dictionary)->String:
 var owner:=str(s.services_plan.owners.get(stop.get("id",""),stop.get("faction","neutral")))
 return owner if owner in ["beaver","redneck","spacex","outcast","neutral"] else "neutral"

func _vault_style(distance:float,span:float)->String:
 return _tunnel_owner(s.next_stop if s.moving and distance>=span*.5 else s.current_stop)

func _publish_tunnels()->void:
 if tunnel_batches.is_empty():return
 var counts:Dictionary={}
 for style in tunnel_batches:counts[style]=0
 for row in arch:
  if not row.visible:continue
  var style:String=row.get_meta("style","neutral")
  var k:int=counts[style];tunnel_batches[style].multimesh.set_instance_transform(k,row.transform);counts[style]=k+1
  var track_basis:=Basis(Vector3.UP,row.rotation.y).scaled_local(Vector3(row.scale.x,1.,1.))
  k=counts.track;tunnel_batches.track.multimesh.set_instance_transform(k,Transform3D(track_basis,row.position));counts.track=k+1
 for style in tunnel_batches:tunnel_batches[style].multimesh.visible_instance_count=counts[style]

# Smooth S-curve, level and tangent to both straight platform approaches.
func _curve(d:float)->float:
 var span:float=completed_span if s.moving else s.leg_span
 var t:=clampf((d-48.)/maxf(1.,span-96.),0.,1.)
 var wave:=sin(PI*t)
 var amplitude:=28.
 if s.services_plan.enabled:
  # Bound curvature even between two unusually close district entrances.
  amplitude=minf(24.,pow(maxf(0.,span-96.),2.)*.00012)
 return amplitude*sin(2.*PI*t)*wave*wave

func _rail_z(d:float)->float:
 var side:float=Track.z(s.track_side)
 if s.moving and s.leg_side!=s.track_side:side=lerpf(side,Track.z(s.leg_side),smoothstep(completed_span*.28,completed_span*.71,d))
 return side+_curve(d)

func _vaults(world_x:float)->void:
 var size:=VAULT_LENGTH if s.services_plan.enabled else 8.
 var centre:=floori(world_x/size)
 if vault_index==centre:return
 vault_index=centre
 for i in arch.size():
  var row:=arch[i]
  var x:=size*(centre+i-7)+size*.5
  var d:float=(origin-x)*leg_sign
  var from_platform:float=absf(x-platform.position.x)
  # Start the open continuation behind the station's modeled x=46.91 m
  # aperture. 42m row centres give a 36-48m overlap without an end wall.
  row.visible=from_platform>=(42. if s.services_plan.enabled else 18.)
  if not row.visible:continue
  var a:=_rail_z(d-size*.5*leg_sign);var b:=_rail_z(d+size*.5*leg_sign)
  row.position=Vector3(x,Y,(a+b)*.5)
  row.rotation.y=atan2(b-a,size)
  var width:=1.045+.25*smoothstep(60.,110.,from_platform) if s.services_plan.enabled else 1.
  row.scale=Vector3(Vector2(size,b-a).length()/size+.002,1.,width)
  if s.services_plan.enabled:row.set_meta("style",_vault_style(d,completed_span))
 _publish_tunnels()

func _turn_point(at:float,old_side:int)->Vector2:
 var start_z:=Track.z(old_side)
 var swoop:=Track.sign_of(old_side)
 if s.services_plan.enabled:
  if at<=TURN_RUN:return Vector2(origin-swoop*at,start_z)
  if at<TURN_RUN+PI*TURN_RADIUS:
   var angle:=(at-TURN_RUN)/TURN_RADIUS
   return Vector2(origin-swoop*(TURN_RUN+TURN_RADIUS*sin(angle)),start_z+swoop*TURN_RADIUS*(1.-cos(angle)))
  var distance:=at-TURN_RUN-PI*TURN_RADIUS
  # Converge smoothly before reaching the opposite station's approach.
  var range_end:=maxf(1.,TURN_RUN+completed_span-40.)
  var curve:=lerpf(start_z+swoop*2.*TURN_RADIUS,Track.z(1-old_side),smoothstep(0.,range_end,distance))
  return Vector2(origin+swoop*(distance-TURN_RUN),curve)
 var circle_len:=PI*LOOP_RADIUS
 if at<=LOOP_RUN:return Vector2(origin-swoop*at,start_z)
 if at<LOOP_RUN+circle_len:
  var theta:=(at-LOOP_RUN)/LOOP_RADIUS
  return Vector2(origin-swoop*(LOOP_RUN+LOOP_RADIUS*sin(theta)),start_z+swoop*LOOP_RADIUS*(1.-cos(theta)))
 var run:=at-LOOP_RUN-circle_len
 var z:=lerpf(start_z+swoop*2.*LOOP_RADIUS,Track.z(1-old_side),smoothstep(0.,LOOP_MERGE,run))
 return Vector2(origin+swoop*(run-LOOP_RUN),z+_curve(run-LOOP_RUN))

func _turn_vaults(d:float,side:int)->void:
 var size:=VAULT_LENGTH if s.services_plan.enabled else 8.
 var centre:=floori(d/size)
 var key:=20000+centre
 if vault_index==key:return
 vault_index=key
 for i in arch.size():
  var row:=arch[i]
  var at:=size*(centre+i-7)+size*.5
  var a:=_turn_point(at-size*.5,side)
  var b:=_turn_point(at+size*.5,side)
  var mid:=_turn_point(at,side)
  var dist:=absf(mid.x-platform.position.x)
  var lateral:=absf(mid.y-Track.z(s.leg_side))
  row.visible=dist>=(42. if s.services_plan.enabled else 18.) or lateral>13.
  if not row.visible:continue
  row.position=Vector3(mid.x,Y,mid.y)
  row.rotation.y=atan2(a.y-b.y,b.x-a.x)
  # A rigid 54m train sweeps sideways on the return balloon: use ample
  # clearance there, then taper back to the same station aperture.
  var width:=1.045+2.8*maxf(smoothstep(60.,130.,dist),smoothstep(13.,35.,lateral)) if s.services_plan.enabled else 1.
  row.scale=Vector3(maxf(1.,a.distance_to(b)/size)+.034,1.,width)
  if s.services_plan.enabled:row.set_meta("style",_vault_style(at,completed_span+TURN_EXTRA))
 _publish_tunnels()

func position_train()->void:
 var d:=0.
 var side:=int(s.track_side)
 var heading:=Track.heading(side)
 var turning:bool=s.moving and s.leg_side!=side
 if s.moving:
  leg_sign=Track.sign_of(s.leg_side)
  var progress:float=s.travel/maxf(.1,s.leg_seconds)
  completed_span=s.leg_span*(VISUAL_SPAN_SCALE if s.services_plan.enabled else 1.)
  var length:=completed_span+(TURN_EXTRA if s.services_plan.enabled else LOOP_EXTRA) if turning else completed_span
  d=length*.5*(1.-cos(PI*progress))
  speed=length*.5*PI*sin(PI*progress)/s.leg_seconds
  if d>=(length*.54 if not s.services_plan.enabled or not turning else TURN_RUN) and not recycled:
   recycled=true
   platform.position.x=origin-leg_sign*completed_span
   _theme(s.next_stop)
   riders.reset_platform(s)
   vault_index=-10000
  moved=true
 else:
  if moved:
   moved=false;recycled=false
   origin-=leg_sign*completed_span
   platform.position.x=origin
   vault_index=-10000
   if tag!=s.current_stop.id:_theme(s.current_stop)
  var arrived_sign:=Track.sign_of(side)
  if leg_sign!=arrived_sign:vault_index=-10000
  leg_sign=arrived_sign
  d=-s.train.position.x
  speed=0.
 if turning:
  var point:=_turn_point(d,side)
  var before:=_turn_point(d-1.,side)
  var after:=_turn_point(d+1.,side)
  var tangent:=after-before
  s.train.position=Vector3(point.x,Y,point.y)
  s.train.rotation.y=atan2(tangent.y,-tangent.x)
  bend=clampf((after.y+before.y-2.*point.y)*6.,-1.,1.)
  _turn_vaults(d,side)
 else:
  var x:=origin-d*leg_sign
  s.train.position=Vector3(x,Y,_rail_z(d))
  s.train.rotation.y=heading+atan2((_rail_z(d+1.)-_rail_z(d-1.))*leg_sign,2.)
  bend=clampf((_rail_z(d+5.)+_rail_z(d-5.)-2.*_rail_z(d))*3.,-1.,1.)
  _vaults(x)
 platform.visible=absf(platform.position.x-s.train.position.x)<74. or not s.moving
 if turning and s.services_plan.enabled and absf(s.train.position.z-Track.z(s.leg_side))>38.:platform.visible=false
 # Outside: advertise the same terminus as the station. Inside: the next
 # stop, even if the express is reversing at the end of the line.
 var target:=str(s.next_stop.get("id",""))
 var route_id:=str(s.line.get("id",""))
 if not target.is_empty() and (target!=route_cache or direction_cache!=s.direction or route_id!=service_label_cache):
  route_cache=target;direction_cache=s.direction;service_label_cache=route_id
  var ids:Array=s.line.stop_ids
  var terminal:Dictionary=s.game.transit_network.stop(ids.back() if s.direction>0 else ids.front())
  var express:bool=s.line.get("service_class","")=="express"
  if s.services_plan.enabled:service_legend=str(s.line.name).trim_prefix("Метро ")+" · "+str(s.terminal_name)
  for panel in destination:
   var name:String=s.next_stop.name if panel.get_meta("next_stop",false) else str(terminal.get("name",s.next_stop.name))
   panel.text=("ЭКСПРЕСС · "+name) if express else name

 if s.services_plan.enabled:
  var observer:=Track.canonical(s.pose,s.track_side).x if s.boarding else 999.
  vehicle.sync(s.operator_id,s.door_slide,service_legend,observer)
 for q in lane_doors_signs.size():
  var revision:int=s.rail_clocks[q].revision
  if lane_offer_revision[q]!=revision:
   lane_offer_revision[q]=revision
   lane_doors_signs[q].text="ПУТЬ %d  /  %s"%[q+1,s._track_offer(q)]


func step(dt:float)->void:
 _prepare_next_hall()
 # The stairs enclosure hides the platform rooms from the booth. Cull both
 # their pieces and labels there, but never the wayfinding ahead at the
 # lower end of the escalator. In tunnels the entire platform is culled.
 if is_instance_valid(direct_belt) and direct_returning!=s.arriving:
  direct_returning=s.arriving
  direct_belt.set_shader_parameter("direction",-1. if direct_returning else 1.)
 var station_levels:bool=s.boarding or s.pose.y>=10.5
 lane_deck.visible=station_levels
 passage_kit.visible=station_levels
 profile_fixtures.visible=station_levels
 if not authored_enabled:station_art.step(s.pose.y, s.boarding)
 riders.step(s,dt)
 if not s.boarding:
  s.camera.position.x+=platform.position.x
 else:
  var p:=Track.canonical(s.pose,s.track_side)
  var local:=Vector3(p.x,s.camera.position.y-Y,p.y-Z)
  s.camera.position=s.train.transform*local
  s.camera.rotation.y+=s.train.rotation.y-Track.heading(s.track_side)
  s.camera.rotation.z+=bend*.032*(s.feedback.motion_scale if s.feedback!=null else 1.)
  if s.moving:
   var cruise:=smoothstep(2.,40.,speed)
   var softness:float=(.35 if vehicle.faction=="spacex" else 1.)*(s.feedback.motion_scale if s.feedback!=null else 1.)
   # Low-amplitude damped ride motion; no jumps or camera warp.
   var jitter:=Vector3(.007*sin(s.phase*19.0),.010*sin(s.phase*12.3),.015*sin(s.phase*7.8))*cruise*softness
   s.camera.position+=s.train.basis*jitter
   s.camera.rotation.z+=.009*sin(s.phase*6.2)*cruise*softness
 if authored_enabled:
  authored.update_camera(s.camera)
  if authored.annex:
   authored.annex.advance(dt,s.pose if not s.boarding and s.pose.y<4.2 else Vector2.INF)
 var platform_dist:float=absf(platform.position.x-s.train.position.x)
 var dark:=smoothstep(15.,32.,platform_dist) if s.moving else 0.
 var lamp_phase:=absf(fposmod(s.train.position.x,8.)-4.)
 var pulse:=1.-smoothstep(.2,2.9,lamp_phase)
 if not s.services_plan.enabled:cabin.step(s,dark,pulse)
 var rider:=Track.canonical(s.pose,s.track_side)
 if s.boarding:
  # Reuse the one existing shadowless bounce. Lighting follows the overhead
  # supply circuit rather than popping from left to right with the passenger.
  # Tunnel pulses are an accent above a useful minimum, never the only light.
  var worn:bool=vehicle.faction=="neutral" and _has_municipal_consist()
  bounce.position=Vector3(clampf(rider.x,-24.,24.),2.40,-.18)
  bounce.omni_range=8.1 if worn else 10.1
  bounce.light_color=Color("dfd0a6") if worn else (Color("ffdfaf") if vehicle.faction=="beaver" else Color("e1e9e9"))
  bounce.light_energy=(1.68 if worn else 2.45)+dark*pulse*(.29 if worn else .52)
 else:
  bounce.position=Vector3(clampf(rider.x,-22.,22.) if s.services_plan.enabled else clampf(rider.x,-6.,6.),1.58,1.66 if rider.y>Z else -1.66)
  bounce.omni_range=5.8;bounce.light_color=Color("ffbc72")
  bounce.light_energy=.18+(1.-dark)*.37+dark*pulse*1.72
 if platform.visible:
  # The opposite platform's two batches aren't submitted in the upper
  # concourse; in a leg the whole station is behind an occluded bend.
  lane_deck.visible=s.pose.y>15.4 or s.boarding
  var top:float=3.48 if s.pose.y<4.2 else Y+3.46
  var lamp_z:=22.2 if s.pose.y<Track.MIRROR*.5 else Track.MIRROR-22.2
  pool.position=Vector3(s.pose.x*.78,top,-1.6 if s.pose.y<4.2 else lamp_z)
  pool.visible=s.pose.y<4.2 or s.pose.y>15.8
  var card:=Color("#63ebb8") if s.ticket else Color("#dc6c48")
  gate_light.albedo_color=card;gate_light.emission=card
