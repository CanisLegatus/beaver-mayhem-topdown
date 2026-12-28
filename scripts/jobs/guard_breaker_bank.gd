extends Node3D
## Nine actual individual levers from authored outdoor DIN enclosure.
const Grid=preload("res://scripts/jobs/guard_power_grid.gd")
const MODEL_PATH="res://assets/jobs/guard/keeper-outdoor-breakers-r15.glb"
const ORIGIN:=Vector3(2.76,1.4,-3.18)
const PICK_RADIUS:=.112
var grid
var toggles:Array[Node3D]=[]
var old_mask:=-1
var table
var last_motion:Tween

func setup(owner_table,power_grid)->void:
 table=owner_table;grid=power_grid
 name="GuardOutdoorCircuitPanel"
 position=ORIGIN;rotation.y=PI*.5
 var model:=load(MODEL_PATH) as PackedScene
 assert(is_instance_valid(model),"Guard breaker board model must be imported")
 if not is_instance_valid(model):return
 add_child(model.instantiate())
 # One tightly bounded solid for the slightly projecting enclosure; never a
 # separate body for tiny fasteners, labels or lever meshes.
 var body:=StaticBody3D.new();body.name="BreakerEnclosureCollision"
 body.collision_layer=1<<25;body.collision_mask=0
 var box:=CollisionShape3D.new();var shape:=BoxShape3D.new()
 shape.size=Vector3(.70,.65,.16);box.position=Vector3(0.,0.,.08);box.shape=shape
 body.add_child(box);add_child(body)
 for i in Grid.CIRCUITS.size():
  var lever:=find_child("Lever_%02d"%i,true,false) as Node3D
  assert(is_instance_valid(lever),"Missing individual lever %d"%i)
  toggles.append(lever)
 sync(true)

func near(point:Vector3)->bool:
 # Reach only from OUTSIDE the right wall, never by aiming through timber.
 return point.x>2.91 and point.x<4.36 and absf(point.z-ORIGIN.z)<.90

func valid_key(key:String)->bool:
 if not key.begins_with("breaker_"):return false
 var number:=key.trim_prefix("breaker_")
 return number.is_valid_int() and int(number)>=0 and int(number)<toggles.size()

func target_point(key:String)->Vector3:
 if not valid_key(key):return global_position
 var lever:=toggles[int(key.trim_prefix("breaker_"))]
 return lever.to_global(Vector3(0,0,.03))

func add_targets(targets:Dictionary,point:Vector3)->void:
 if not near(point):return
 for i in toggles.size():
  var key:="breaker_%d"%i
  targets[key]=[target_point(key),PICK_RADIUS]

func caption(key:String)->String:
 if not valid_key(key):return ""
 var i:=int(key.trim_prefix("breaker_"))
 return ("Выкл. " if grid.is_on(i) else "Вкл. ")+Grid.LABELS[i]

func toggle(key:String)->bool:
 if not valid_key(key):return false
 var i:=int(key.trim_prefix("breaker_"))
 if not grid.toggle(i):return false
 sync()
 return true

func sync(immediate:=false)->void:
 if not is_instance_valid(table) or toggles.is_empty():return
 var current:int=grid.mask()
 if current==old_mask and not immediate:return
 if is_instance_valid(last_motion):last_motion.kill()
 if not immediate and is_inside_tree():last_motion=create_tween().set_parallel(true)
 else:immediate=true
 for i in toggles.size():
  var lever:Node3D=toggles[i]
  var angle:float=-.38 if grid.is_on(i) else .62
  if immediate:lever.rotation.x=angle
  else:last_motion.tween_property(lever,"rotation:x",angle,.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
 old_mask=current
