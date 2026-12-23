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

func configure(style:String,west_open:bool,east_open:bool,express:bool)->void:
 style=family_of(style)
 if style!=family:
  for child in get_children():
   remove_child(child);child.queue_free()
  parts.clear();lamp_ids.clear();lamps.clear();light_marks.clear()
  family=style
  var prefix:=ROOT+family+"/"
  for key in BOUNDS:
   if not ResourceLoader.exists(prefix+"near/"+key+".scn","PackedScene"):continue
   var h:=Node3D.new();h.name=key;add_child(h)
   if key in ["bridge","interchange","interchange_west"]:h.position.y=-6.4
   var near_node:=required(style,key,"near")
   var far_node:=required(style,key,"far") if ResourceLoader.exists(prefix+"far/"+key+".scn","PackedScene") else null
   h.add_child(near_node)
   if far_node:h.add_child(far_node);far_node.hide()
   parts[key]={"holder":h,"near":near_node,"far":far_node,"at_far":false}
  annex=Annex.new();annex.name="Doors";add_child(annex);annex.install(family,prefix)
  var lamp_file:=prefix+"lights.json"
  if FileAccess.file_exists(lamp_file):
   var data=JSON.parse_string(FileAccess.get_file_as_string(lamp_file))
   if data is Dictionary:light_marks=data.get("lights",[])
  for i in mini(6,light_marks.size()):
   var l:=OmniLight3D.new();l.shadow_enabled=false;l.omni_attenuation=1.36;add_child(l);lamps.append(l);lamp_ids.append(-1)
  last_lamp_pos=Vector3.INF
 west=west_open;east=east_open;direct=express;last_eye=Vector3.INF
 name="AuthoredStation_"+family

func blocked(p:Vector2)->bool:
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
  var ids:=range(light_marks.size())
  ids.sort_custom(func(i,j):
   var ai:Array=light_marks[i][0];var aj:Array=light_marks[j][0]
   return eye.distance_squared_to(Vector3(ai[0],ai[1],ai[2]))<eye.distance_squared_to(Vector3(aj[0],aj[1],aj[2])))
  var rem:=ids.slice(0,lamps.size());var free:Array[int]=[]
  for i in lamps.size():
   if lamp_ids[i] in rem:rem.erase(lamp_ids[i])
   else:free.append(i)
  for i in free.size():
   var slot:=free[i];var idx:int=rem[i];var m:Array=light_marks[idx];var p:Array=m[0];var lamp:=lamps[slot]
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
