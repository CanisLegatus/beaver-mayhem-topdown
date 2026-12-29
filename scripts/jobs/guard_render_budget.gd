extends Node3D
## Static, conservative occlusion only. This node contains no visual assets
## and never changes gameplay collision, simulation, sound, or scene resolution.
## Actual door/window openings are deliberately never filled by occluders.
const WALL_Y0:=.045
const WALL_Y1:=2.405
const THICK:=.04
var enabled:=false

func setup(viewport:Viewport)->void:
 var flags:=OS.get_cmdline_user_args()
 enabled=not "--guard-no-occlusion" in flags
 if not enabled:return
 name="GuardStaticOcclusion"
 if is_instance_valid(viewport):
  viewport.use_occlusion_culling=true
  _tune_distant.call_deferred()
 # Inside the 90 mm timber shell; stay inset from the model's silhouette.
 _box("Left wall",Vector3(-2.695,1.225,-2.67),Vector3(THICK,2.36,3.38))
 _box("Right wall",Vector3(2.695,1.225,-2.67),Vector3(THICK,2.36,3.38))
 # Front door x[-2.39,-1.61], y[.02,2.06], window x[-.825,.825], y[1.20,1.84].
 # Larger than the true openings: frames and open leaves cannot be hidden.
 for span:Array in [[-2.61,-2.44],[-1.56,-.88],[.88,2.61]]:
  _wall_z("Front opaque span",-4.445,span[0],span[1],WALL_Y0,WALL_Y1)
 _wall_z("Above front door",-4.445,-2.38,-1.62,2.11,WALL_Y1)
 _wall_z("Below window",-4.445,-.82,.82,WALL_Y0,1.15)
 _wall_z("Above window",-4.445,-.82,.82,1.89,WALL_Y1)
 # Rear opening x±.379, y[.02,1.90]: no dynamic occluder across it.
 _wall_z("Rear left",-.895,-2.61,-.44,WALL_Y0,WALL_Y1)
 _wall_z("Rear right",-.895,.44,2.61,WALL_Y0,WALL_Y1)
 _wall_z("Rear header",-.895,-.37,.37,1.96,WALL_Y1)
 # Occlude sky above the solid timber ceiling, preserving actual hatch
 # aperture as a conservative hole even though the hatch is currently closed.
 # Roof slopes, windows, moving gates and thin foliage are NOT occluders.
 _box("Ceiling right",Vector3(.88,2.49,-2.67),Vector3(3.43,.018,3.34))
 # Original, fixed portions of the front refuse fence only. Leave the staff
 # gate, new vehicle gate and side crossings outside the proxy bounds.
 for flank:float in [-1.,1.]:
  for span:Array in [[-18.60,-16.96],[-15.50,-6.90]]:
   _box("Fixed side fence",Vector3(flank*8.,1.005,(span[0]+span[1])*.5),Vector3(.007,1.55,span[1]-span[0]))
 _wall_z("Front fixed long fence",-18.68,-7.90,4.43,.23,1.78,.008)
 _wall_z("Front fixed short fence",-18.68,5.86,7.90,.23,1.78,.008)

func _ready()->void:
 # The table can be assembled off-tree (e.g. low/high dog fixture).
 # Defer the viewport-only operation until it actually has a viewport.
 if enabled:
  var viewport:=get_viewport()
  if is_instance_valid(viewport):viewport.use_occlusion_culling=true
  _tune_distant.call_deferred()

func _wall_z(label:String,z:float,x0:float,x1:float,y0:float,y1:float,depth:=THICK)->void:
 _box(label,Vector3((x0+x1)*.5,(y0+y1)*.5,z),Vector3(x1-x0,y1-y0,depth))

func _box(label:String,at:Vector3,extent:Vector3)->void:
 var shape:=BoxOccluder3D.new();shape.size=extent
 var node:=OccluderInstance3D.new();node.name=label;node.occluder=shape
 node.position=at;add_child(node)

func _tune_distant()->void:
 # Importer already generated mesh LODs. Change distance bias only on the
 # far static district, never props or characters that can be inspected.
 var scope:=get_parent().get_parent()
 var district:=scope.find_child("LayeredNeighborhood",true,false)
 if not is_instance_valid(district):return
 for mesh:MeshInstance3D in district.find_children("*","MeshInstance3D",true,false):
  if mesh.mesh!=null:mesh.lod_bias=.85

const PORTALS:=[
 [Vector3(-2.46,.02,-4.51),Vector3(-1.54,2.13,-4.29)],
 [Vector3(-.92,1.10,-4.51),Vector3(.92,1.94,-4.29)],
 [Vector3(-.48,.02,-1.05),Vector3(.48,1.99,-.83)]
]

static func sky_could_be_visible(camera:Camera3D)->bool:
 if not is_instance_valid(camera) or camera.projection!=Camera3D.PROJECTION_PERSPECTIVE:return true
 var eye:=camera.global_position
 if absf(eye.x)>2.58 or eye.y<.10 or eye.y>2.38 or eye.z< -4.28 or eye.z> -1.02:return true
 # Test all potential openings even if a leaf is currently closed. Opening
 # a door or looking toward it must never trigger a stale full-atlas refresh.
 var planes:=camera.get_frustum()
 var inside:=eye-camera.global_basis.z*(camera.near+(camera.far-camera.near)*.5)
 # Support point of each AABB is the exact maximum signed plane distance
 # over its eight corners. Keep bounds as authored float32 corner coordinates.
 for bounds:Array in PORTALS:
  var lo:Vector3=bounds[0];var hi:Vector3=bounds[1]
  var rejected:=false
  for plane:Plane in planes:
   var side:=1. if plane.distance_to(inside)>=0. else -1.
   var n:=plane.normal*side
   var corner:=Vector3(hi.x if n.x>=0. else lo.x,hi.y if n.y>=0. else lo.y,hi.z if n.z>=0. else lo.z)
   if side*plane.distance_to(corner)<-.025:rejected=true;break
  if not rejected:return true
 return false
