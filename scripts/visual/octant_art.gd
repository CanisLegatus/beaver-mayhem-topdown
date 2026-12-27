extends RefCounted
## Authored turnarounds. An upright screen-facing body changes its art, never its
## geometric rotation. Shared cache; actual distance, not time, drives walking.
const HeroTurn=preload("res://scripts/equipment/hero_turn.gd")
const MotionData=preload("res://scripts/visual/octant_motion_data.gd")
const CELL:=192
const CONTENT:=174.
const ROOT:="res://assets/character_octants/"
static var sheets:Dictionary={}
static var tiles:Dictionary={}
static var missing:Dictionary={}
# These seven normal surface archetypes are all exercised by the existing
# crowd mix. Do not warm bosses or the metro atlas, and never replace art.
const COMMON_SURFACE:=[ "civilian_beaver","civilian_redneck","civilian_worker","civilian_spacex","civilian_cook","district_outcast/resident","district_frontier/beaver_resident" ]
static var surface_requests:Dictionary={}
static func warm_surface_async()->void:
 for key:String in COMMON_SURFACE:
  if sheets.has(key) or missing.has(key) or surface_requests.has(key):continue
  var path:=ROOT+key.replace("/","__")+".webp"
  if ResourceLoader.exists(path) and ResourceLoader.load_threaded_request(path)==OK:surface_requests[key]=path

static func poll_surface_warm()->bool:
 for key:String in surface_requests.keys():
  var path:String=surface_requests[key]
  var state:=ResourceLoader.load_threaded_get_status(path)
  if state==ResourceLoader.THREAD_LOAD_IN_PROGRESS:continue
  if state==ResourceLoader.THREAD_LOAD_LOADED:
   var art:=ResourceLoader.load_threaded_get(path) as Texture2D
   if art!=null and art.get_width()==CELL*5 and art.get_height()%CELL==0:sheets[key]=art
  surface_requests.erase(key)
 return surface_requests.is_empty()

var bearing:=0
var phase:=0.0
var pose:=0
var distance_walked:=0.0
var changed:=true
var walking:=false

static func sheet(key:String)->Texture2D:
 if sheets.has(key):return sheets[key]
 if missing.has(key):return null
 var path:=ROOT+key.replace("/","__")+".webp"
 if not ResourceLoader.exists(path):missing[key]=true;return null
 var art:=load(path) as Texture2D
 if art==null or art.get_width()!=CELL*5 or art.get_height()%CELL!=0:
  missing[key]=true;return null
 sheets[key]=art
 return art

static func animated(key:String)->bool:
 var art:=sheet(key)
 return art!=null and art.get_height()>=3*CELL

static func moving_frames(key:String)->int:
 var art:=sheet(key)
 return maxi(0,art.get_height()/CELL-1) if art!=null else 0

static func stride_for(key:String,extent:float)->float:
 return maxf(.01,float(MotionData.STRIDE_PX.get(key,169.)) * extent/CONTENT)

static func phase_center(key:String,count:int,frame:int)->float:
 if frame<=0:return 0.
 if count==2:return .125 if frame==1 else .625
 var distances:Array=MotionData.PHASE_DISTANCES.get(key,[])
 if distances.size()==count:
  var total:float=0.;var prior:float=0.
  for i in count:
   total+=float(distances[i])
   if i<frame-1:prior+=float(distances[i])
  return (prior+.5*float(distances[frame-1]))/maxf(total,.001)
 return (float(frame)-.5)/maxf(1.,count)

static func pose_index(count:int,progress:float,moves:bool,key:="")->int:
 if not moves or count<=0:return 0
 if count==2:return [1,0,2,0][int(fposmod(progress,1.)*4.)%4]
 var distances:Array=MotionData.PHASE_DISTANCES.get(key,[])
 if distances.size()==count:
  var total:float=0.
  for d in distances:total+=float(d)
  var at:=fposmod(progress,1.)*total
  for i in count:
   at-=float(distances[i])
   if at<0.:return i+1
  return count
 return 1+mini(count-1,int(fposmod(progress,1.)*count))

static func pose_at(key:String,progress:float,moves:bool)->int:
 return pose_index(moving_frames(key),progress,moves,key)

func frame_for(key:String)->int:
 return pose_at(key,phase,walking)

static func texture(key:String,direction:int,frame:int=0)->Texture2D:
 var art:=sheet(key)
 if art==null:return null
 var col:=HeroTurn.canonical(posmod(direction,8))
 var row:=clampi(frame,0,art.get_height()/CELL-1)
 var id:="%s:%d:%d"%[key,col,row]
 if not tiles.has(id):
  var tile:=AtlasTexture.new()
  tile.atlas=art;tile.region=Rect2(col*CELL,row*CELL,CELL,CELL);tile.filter_clip=true
  tiles[id]=tile
 return tiles[id]

func advance(actual:Vector2,dt:float,aim:=Vector2.ZERO,force_face:=false,stride_distance:=82.)->void:
 var old_bearing:=bearing;var old_pose:=pose;var was_walking:=walking
 var dist:=actual.length()
 var moving:=dist/maxf(dt,.00001)>7.5 and dist<80.
 walking=moving
 if moving:
  bearing=HeroTurn.octant(actual,bearing)
  distance_walked+=dist;phase=fposmod(phase+dist/maxf(stride_distance,.01),1.)
  # Legacy public phase indicator; draw paths use the actual atlas phase count.
  pose=1+int(phase*12.)
 else:pose=0
 if force_face and aim.length_squared()>.001:bearing=HeroTurn.octant(aim,bearing)
 changed=bearing!=old_bearing or pose!=old_pose or was_walking!=walking

func render_sprite(sprite:Sprite2D,key:String,extent:float)->bool:
 var art:=texture(key,bearing,frame_for(key))
 if art==null:return false
 sprite.texture=art;sprite.flip_h=bearing>4;sprite.rotation=0.
 sprite.offset=Vector2.ZERO;sprite.scale=Vector2.ONE*extent/CONTENT
 return true

func paint(canvas:CanvasItem,key:String,at:Vector2,extent:float,tint:=Color.WHITE)->bool:
 var art:=texture(key,bearing,frame_for(key))
 if art==null:return false
 var size:=Vector2.ONE*CELL*extent/CONTENT
 canvas.draw_set_transform(at,0.,Vector2(-1. if bearing>4 else 1.,1.))
 canvas.draw_texture_rect(art,Rect2(-size*.5,size),false,tint)
 canvas.draw_set_transform(Vector2.ZERO)
 return true
