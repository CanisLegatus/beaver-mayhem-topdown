extends Node3D
## Production assembly for the five modeled station families. Coordinates are hall-local:
## a 60 m interline handover moves the parent, not the avatar or the train.
const ROOT := "res://assets/metro/production/"
const FAMILIES := ["beaver","redneck","spacex","outcast","neutral"]
const Annex := preload("res://scripts/transit/metro_annex.gd")
const Occupancy := preload("res://scripts/transit/metro_prop_bounds.gd")
const RADIUS := .19
## Distance tests are from the whole section, not its origin (important on the long island platforms).
const BOUNDS := {
 "entry":Rect2(-5.4,-8.,10.8,12.4),"facilities":Rect2(4.85,-7.8,6.4,11.9),
 "city_jamb":Rect2(.8,-9.6,.6,1.4),"passagedress_west":Rect2(-41.,8.35,23.,8.1),
 "city":Rect2(-1.5,-11.,6.4,3.8),"shaft":Rect2(-2.7,3.8,5.4,12.7),
 "platform":Rect2(-28.,14.,56.,41.),"bridge":Rect2(6.7,22.,8.1,25.),
 "interchange":Rect2(18.5,8.35,23.,8.1),"interchange_west":Rect2(-41.5,8.35,23.,8.1),
 "galleryjoint":Rect2(17.,13.,5.,4.),"galleryjoint_west":Rect2(-22.,13.,5.,4.),
 "passagedress":Rect2(-21.,8.,62.,47.),"direct":Rect2(2.6,3.5,2.8,48.),
 "direct_shutter":Rect2(2.6,3.8,2.8,.5),"direct_cover":Rect2(2.5,50.,3.,3.),
 "shutter_west":Rect2(-21.7,14.,3.4,2.),"shutter_east":Rect2(18.3,14.,3.4,2.),
 }
const BELOW:=["platform","bridge","interchange","interchange_west","galleryjoint","galleryjoint_west","shutter_east","shutter_west"]
const UPPER:=["entry","city","city_jamb","facilities"]
var family:=""
var parts:Dictionary={}
var annex
var lamps:Array[OmniLight3D]=[]
var light_marks:Array=[]
var lamp_ids:Array[int]=[]
var last_eye:=Vector3.INF
var last_forward:=Vector3.ZERO
var last_lamp_pos:=Vector3.INF
var _lamp_points:=PackedVector3Array()
var _lamp_dist:=PackedFloat64Array()
var _lamp_active:=PackedByteArray()
var east:=false
var west:=false
var direct:=false

static func family_of(value:String)->String:return value if value in FAMILIES else "neutral"

static func exists_for(value:String)->bool:
 return ResourceLoader.exists(ROOT+family_of(value)+"/near/platform.scn","PackedScene")

func required(style:String,id:String,lod:String)->Node3D:
 var path:=ROOT+style+"/"+lod+"/"+id+".scn"
 var model:=load(path) as PackedScene
 if not model:return null
 return model.instantiate() as Node3D

# One inactive destination copy is assembled a section at a time in the
# opaque tunnel. No scene/theme content is removed from the destination.
var prepare_keys:Array=[]
var prepare_paths:Array[String]=[]
var prepare_requests:Dictionary={}
var prepared_resources:Dictionary={}
var prepare_ready:=false
var prepare_active:=false
var prepare_failed:=false

func _reset_family(style:String)->void:
 for child in get_children():
  remove_child(child);child.queue_free()
 parts.clear();lamp_ids.clear();lamps.clear();light_marks.clear()
 family=style

func _build_part(style:String,key:String)->void:
 var prefix:=ROOT+style+"/"
 if not ResourceLoader.exists(prefix+"near/"+key+".scn","PackedScene"):return
 var h:=Node3D.new();h.name=key;add_child(h)
 if key in ["bridge","interchange","interchange_west"]:h.position.y=-6.4
 var near_node:=required(style,key,"near")
 var far_node:=required(style,key,"far") if ResourceLoader.exists(prefix+"far/"+key+".scn","PackedScene") else null
 if key=="facilities":
  var craft=preload("res://scripts/visual/interior_craft.gd")
  craft.mount(near_node,"annex_"+style)
  if style=="beaver":craft.mount(near_node,"beaver_washroom")
 if key in ["entry","platform"]:
  var stow:Dictionary={
   "beaver":[Vector3(-3.55,.76,-1.69),Vector3(-8.14,-5.91,16.04)],
   "redneck":[Vector3(1.87,.016,-6.91),Vector3(-6.87,-6.39,15.77)],
   "spacex":[Vector3(-3.89,1.09,-1.776),Vector3(-2.70,-5.32,53.42)],
   "outcast":[Vector3(3.54,.685,-7.12),Vector3(4.44,-5.72,15.52)],
   "neutral":[Vector3(-4.51,.005,-1.45),Vector3(-8.02,-6.395,16.22)]}
  var off:Vector3=stow[style][0 if key=="entry" else 1]
  preload("res://scripts/visual/interior_craft.gd").mount(near_node,"wares_"+style,off,Vector3.ONE*.76 if key=="entry" else Vector3.ONE,PI if style=="spacex" and key=="platform" else 0.)
 if key=="platform":
  # Elevated double-faced station cabinets above existing circulation (no added floor obstacles).
  var craft=preload("res://scripts/visual/interior_craft.gd")
  # Platform islands on the concourse side of the safe strip, oriented toward the spectator.
  for pose_:Vector3 in [Vector3(-9.45,-6.385,24.60),Vector3(-14.8,-6.385,46.32)]:
   var yaw_:float=PI if pose_.z<30.0 else 0.
   var stand:Node3D=craft.mount(near_node,"island_"+style,pose_,Vector3.ONE,yaw_+.08)
   for m in stand.find_children("*","MeshInstance3D",true,false):m.visibility_range_end=35.
  var carrier:Node3D=craft.mount(near_node,"way_"+style)
  var face=carrier.find_children("*","MeshInstance3D",true,false)[0]
  var signs:=MultiMesh.new();signs.transform_format=MultiMesh.TRANSFORM_3D;signs.mesh=face.mesh;signs.instance_count=6
  var index:=0
  for x:float in [-13.0,-2.30,13.3]:
   for z:float in [22.9,46.1]:
    signs.set_instance_transform(index,Transform3D(Basis(Vector3.UP,PI if z<30.0 else 0.),Vector3(x,-4.28,z))*face.transform);index+=1
  near_node.remove_child(carrier);carrier.free()
  var gang:=MultiMeshInstance3D.new();gang.name="SuspendedRouteCases";gang.multimesh=signs
  gang.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;gang.visibility_range_end=56.;near_node.add_child(gang)
  # Recessed edge-wing alcoves remain outside travel, ticket, transfer and train volumes.
  var alcove:Node3D=craft.mount(near_node,"bay_"+style)
  var panel=alcove.find_children("*","MeshInstance3D",true,false)[0]
  var bays:=MultiMesh.new();bays.transform_format=MultiMesh.TRANSFORM_3D;bays.mesh=panel.mesh;bays.instance_count=4
  var locations:=[Vector3(-15.45,-6.385,53.79),Vector3(-8.98,-6.385,53.88),Vector3(-15.35,-6.385,14.95),Vector3(14.8,-6.385,15.03)]
  for j in locations.size():
   bays.set_instance_transform(j,Transform3D(Basis(Vector3.UP,PI if j<2 else 0.),locations[j])*panel.transform)
  near_node.remove_child(alcove);alcove.free()
  var wing:=MultiMeshInstance3D.new();wing.name="WallArtWorkshops";wing.multimesh=bays
  wing.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;wing.visibility_range_end=63.;near_node.add_child(wing)
 if key=="facilities" and style=="outcast":preload("res://scripts/visual/interior_craft.gd").mount(near_node,"church_trestle")
 h.add_child(near_node)
 if far_node:h.add_child(far_node);far_node.hide()
 parts[key]={"holder":h,"near":near_node,"far":far_node,"at_far":false}

func _finish_family()->void:
 var prefix:=ROOT+family+"/"
 annex=Annex.new();annex.name="Doors";add_child(annex);annex.install(family,prefix)
 var lamp_file:=prefix+"lights.json"
 if FileAccess.file_exists(lamp_file):
  var data=JSON.parse_string(FileAccess.get_file_as_string(lamp_file))
  if data is Dictionary:light_marks=data.get("lights",[])
 _lamp_points.resize(light_marks.size())
 _lamp_dist.resize(light_marks.size())
 _lamp_active.resize(light_marks.size());_lamp_active.fill(0)
 for i in light_marks.size():
  var xyz:Array=light_marks[i][0]
  _lamp_points[i]=Vector3(xyz[0],xyz[1],xyz[2])
 for i in mini(6,light_marks.size()):
  var l:=OmniLight3D.new();l.shadow_enabled=false;l.omni_attenuation=1.36;add_child(l);lamps.append(l);lamp_ids.append(-1)
 last_lamp_pos=Vector3.INF

func configure(style:String,west_open:bool,east_open:bool,express:bool)->void:
 style=family_of(style)
 if style!=family:
  _reset_family(style)
  for key in BOUNDS:_build_part(style,key)
  _finish_family()
 west=west_open;east=east_open;direct=express;last_eye=Vector3.INF
 name="AuthoredStation_"+family

func begin_prepare(style:String)->void:
 style=family_of(style)
 _reset_family(style)
 prepare_keys=BOUNDS.keys()
 prepare_paths.clear();prepared_resources.clear();prepare_requests.clear()
 var prefix:=ROOT+style+"/"
 for key in BOUNDS:
  for lod in ["near","far"]:
   var path:String=prefix+str(lod)+"/"+str(key)+".scn"
   if ResourceLoader.exists(path,"PackedScene"):prepare_paths.append(path)
 for key in ["leafpublic","leafcubicle","leafjanitor"]:prepare_paths.append(prefix+"near/"+key+".scn")
 var craft:="res://assets/interior_craft/"
 for name_:String in ["annex_"+style,"wares_"+style,"island_"+style,"way_"+style,"bay_"+style]+(["beaver_washroom"] if style=="beaver" else ["church_trestle"] if style=="outcast" else []):
  prepare_paths.append(craft+name_+".scn")
 prepare_active=true;prepare_ready=false;prepare_failed=false

func pump_prepare()->void:
 if not prepare_active:return
 # Start at most one threaded request and finish at most one section in
 # each actual update. Keep resource handles until the prepared hall is used.
 for path in prepare_requests.keys():
  var status:=ResourceLoader.load_threaded_get_status(path)
  if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS:continue
  if status==ResourceLoader.THREAD_LOAD_LOADED:prepared_resources[path]=ResourceLoader.load_threaded_get(path)
  else:prepare_failed=true
  prepare_requests.erase(path)
 if prepare_failed:
  # Do not advertise a partially prepared hall. Let pending requests
  # finish and make the ordinary synchronous construction the fallback.
  prepare_paths.clear()
  if prepare_requests.is_empty():prepare_active=false;prepared_resources.clear()
  return
 if not prepare_paths.is_empty() and prepare_requests.size()<2:
  var path:String=prepare_paths.pop_front()
  if ResourceLoader.load_threaded_request(path)==OK:prepare_requests[path]=true
  else:prepare_failed=true
  return
 if not prepare_requests.is_empty() or not prepare_paths.is_empty():return
 if not prepare_keys.is_empty():
  _build_part(family,str(prepare_keys.pop_front()));return
 _finish_family();prepare_active=false;prepare_ready=true
 prepared_resources.clear()

func _exit_tree()->void:
 # Match existing rolling-stock resource request lifecycle on cancellation.
 for path in prepare_requests:ResourceLoader.load_threaded_get(path)
 prepare_requests.clear();prepare_paths.clear();prepared_resources.clear()

func blocked(p:Vector2)->bool:
 for center_:Vector2 in [Vector2(-9.45,24.60),Vector2(-14.8,46.32)]:
  if Rect2(center_-Vector2(.75,.31),Vector2(1.5,.62)).grow(RADIUS).has_point(p):return true
 for d in Occupancy.BOUNDS.get(family,[]):
  if Rect2(Vector2(d[0],d[2]),Vector2(d[1]-d[0],d[3]-d[2])).grow(RADIUS).has_point(p):return true
 return false

static func in_box(p:Vector3,a:Vector3,b:Vector3)->bool:
 return p.x>a.x and p.x<b.x and p.y>a.y and p.y<b.y and p.z>a.z and p.z<b.z

static func visible_portal(planes:Array[Plane],corners:Array)->bool:
 for plane in planes:
  var all_out:=true
  for p:Vector3 in corners:
   if plane.distance_to(p)<=.07:all_out=false;break
  if all_out:return false
 return true

static func zp(z:float,x1:float,x2:float,y1:float,y2:float)->Array:
 return [Vector3(x1,y1,z),Vector3(x2,y1,z),Vector3(x1,y2,z),Vector3(x2,y2,z)]

func _lights(eye:Vector3)->void:
 if not last_lamp_pos.is_finite() or eye.distance_squared_to(last_lamp_pos)>.18*.18:
  last_lamp_pos=eye
  # Most moves don't change the six selected sources. If no outsider
  # beats the furthest selected source, all slots provably stay put. Ties
  # still run the original sort to retain the engine's exact tie handling.
  var furthest:=-1.0;var nearest_other:=INF
  for i in _lamp_points.size():
   var d:=eye.distance_squared_to(_lamp_points[i]);_lamp_dist[i]=d
   if _lamp_active[i]:furthest=maxf(furthest,d)
   else:nearest_other=minf(nearest_other,d)
  if furthest>=0.0 and furthest<nearest_other:return
  var ids:=range(light_marks.size())
  ids.sort_custom(func(i:int,j:int):return _lamp_dist[i]<_lamp_dist[j])
  var rem:=ids.slice(0,lamps.size());var free:Array[int]=[]
  for i in lamps.size():
   if lamp_ids[i] in rem:rem.erase(lamp_ids[i])
   else:free.append(i)
  for i in free.size():
   var slot:=free[i];var idx:int=rem[i];var m:Array=light_marks[idx];var p:Array=m[0];var lamp:=lamps[slot]
   if lamp_ids[slot]>=0:_lamp_active[lamp_ids[slot]]=0
   _lamp_active[idx]=1
   lamp.position=Vector3(p[0],p[1],p[2]);lamp.light_color=Color("#"+str(m[2]));lamp.light_energy=float(m[1])*.0105;lamp.omni_range=float(m[3]);lamp_ids[slot]=idx

func update_camera(cam:Camera3D)->void:
 if not is_visible_in_tree() or not cam:return
 var v:=to_local(cam.global_position);var dir:Vector3=-cam.global_basis.z
 if last_eye.is_finite() and v.distance_squared_to(last_eye)<.001 and dir.dot(last_forward)>.99999:return
 last_eye=v;last_forward=dir;_lights(v)
 var planes:=cam.get_frustum()
 for i in planes.size():planes[i].d-=planes[i].normal.dot(global_position)
 var no_low:=in_box(v,Vector3(-5.,-.1,-7.4),Vector3(10.9,3.54,3.62)) and not visible_portal(planes,zp(4.,-2.61,2.61,-.46,4.30))
 var no_upper:=v.z>16.62 and v.y< -2.80 and not visible_portal(planes,zp(16.,-2.66,2.66,-6.84,-2.10))
 # Express terminals have a second open sightline between levels. Do not apply a single-portal proof there.
 if direct:no_low=false;no_upper=false
 for id in parts:
  var row:Dictionary=parts[id];var on:=true
  if id in ["interchange","galleryjoint"]:on=east
  if id in ["interchange_west","galleryjoint_west","passagedress_west"]:on=west
  if id=="shutter_west":on=not west
  if id=="shutter_east":on=not east
  if id=="direct":on=direct
  if id in ["direct_shutter","direct_cover"]:on=not direct
  if (no_low and (id in BELOW or id=="shaft")) or (no_upper and (id in UPPER or id=="shaft")):on=false
  row.holder.visible=on
  if on and row.far:
   var b:Rect2=BOUNDS[id];var point:=Vector2(v.x,v.z)
   var distance:=point.distance_to(point.clamp(b.position,b.end))
   var far_now:=distance>(14. if row.at_far else 18.)
   if far_now!=row.at_far:
    row.far.visible=far_now;row.near.visible=not far_now;row.at_far=far_now
 annex.visible=not no_upper
