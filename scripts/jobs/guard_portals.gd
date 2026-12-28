extends Node3D
## The authored shell contains separately exported leaf/sash mesh assemblies.
## Keep pivots, visual geometry and collision in the same live 3D space.
const FRONT_PIVOT:=Vector3(-2.39,0.,-4.40)
const FRONT_TARGET:=Vector3(-1.97,1.10,-4.40)
# True centers of the authored knobs in leaf-local metres.
const FRONT_HANDLE_INSIDE:=Vector3(.665,1.04,.086)
const FRONT_HANDLE_OUTSIDE:=Vector3(.665,1.04,-.139)
const WINDOW_LEFT:="window_left"
const WINDOW_RIGHT:="window_right"
const OPEN_DEG:=78.
var front_door:Node3D
var windows:Dictionary={}
var panes:Array[MeshInstance3D]=[]
var targets:Dictionary={}
var tweens:Dictionary={}
var moving_meshes:Array[MeshInstance3D]=[]
var opened:Dictionary={"front_door":false,WINDOW_LEFT:true,WINDOW_RIGHT:true}
var glass:ShaderMaterial
var table:Control

func setup(shell:Node3D, material:ShaderMaterial)->void:
 glass=material
 # Gather before reparenting any of the geometry.
 var authored:Array= shell.find_children("*","MeshInstance3D",true,false)
 front_door=_hinge("FrontDoorHinge",FRONT_PIVOT)
 targets["front_door"]=front_door
 for side:int in [-1,1]:
  var key:=WINDOW_LEFT if side<0 else WINDOW_RIGHT
  var sash:=_hinge("WindowLeftHinge" if side<0 else "WindowRightHinge",Vector3(side*.825,1.52,-4.435))
  windows[key]=sash;targets[key]=sash
  var pane:=MeshInstance3D.new();pane.name="OpenGlassSash" if side<0 else "RightGlassSash"
  var plane:=QuadMesh.new();plane.size=Vector2(.747,.53)
  pane.mesh=plane;pane.material_override=glass
  pane.position=Vector3(-side*.411,0,0)
  pane.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  sash.add_child(pane);panes.append(pane);moving_meshes.append(pane)
 for mesh:MeshInstance3D in authored:
  var label:=String(mesh.name)
  var parent:Node3D
  if label.begins_with("FrontDoorLeaf"):parent=front_door
  elif label.begins_with("WindowLeft"):parent=windows[WINDOW_LEFT]
  elif label.begins_with("WindowRight"):parent=windows[WINDOW_RIGHT]
  if is_instance_valid(parent):
   # Imported shell and hinges share the same ancestor even before the
   # table enters SceneTree. Compose in shell space, not global space.
   var shell_pose:=mesh.transform
   var ancestor:=mesh.get_parent() as Node3D
   while ancestor!=shell and is_instance_valid(ancestor):
    shell_pose=ancestor.transform*shell_pose
    ancestor=ancestor.get_parent() as Node3D
   assert(ancestor==shell,"Authored portal mesh must descend from shell")
   mesh.owner=null
   mesh.reparent(parent,false)
   mesh.transform=(transform*parent.transform).affine_inverse()*shell_pose
   moving_meshes.append(mesh)
 # Same open position as the pre-R14 glass/free-view baseline.
 for side:int in [-1,1]:
  var key:=WINDOW_LEFT if side<0 else WINDOW_RIGHT
  windows[key].rotation.y=side*-deg_to_rad(OPEN_DEG)

func _hinge(label:String,pivot:Vector3)->Node3D:
 var node:=Node3D.new();node.name=label;node.position=pivot;add_child(node);return node

func front_open()->bool:return bool(opened["front_door"])

func open_amount()->float:
 # Any physical opening transmits the outside bed at full gain once the
 # motion is complete. During the hinge movement the width naturally ramps.
 var gain:=clampf(absf(front_door.rotation.y)/.32,0.,1.)
 for sash:Node3D in windows.values():
  gain=maxf(gain,clampf(absf(sash.rotation.y)/.32,0.,1.))
 return gain

func target_point(key:String)->Vector3:
 if not targets.has(key):return Vector3.ZERO
 var hinge:Node3D=targets[key]
 if key=="front_door":
  var inside:=hinge.to_global(FRONT_HANDLE_INSIDE)
  var outside:=hinge.to_global(FRONT_HANDLE_OUTSIDE)
  if is_instance_valid(table) and is_instance_valid(table.camera):
   var eye:Vector3=table.camera.global_position
   return inside if eye.distance_squared_to(inside)<eye.distance_squared_to(outside) else outside
  return inside
 return hinge.to_global(Vector3(.55 if key==WINDOW_LEFT else -.55,0,0))

func valid_key(key:String)->bool:return targets.has(key)

func near(key:String,player:Vector3)->bool:
 if key=="front_door":
  # Approach from either side of the door. Do not select through a distant wall.
  return Vector2(player.x-FRONT_TARGET.x,player.z-FRONT_TARGET.z).length()<=1.28
 var hinge:Node3D=targets.get(key)
 return is_instance_valid(hinge) and absf(player.z+4.40)<=1.47 and absf(player.x-hinge.position.x)<1.02

func caption(key:String)->String:
 var name:="дверь" if key=="front_door" else ("левое окно" if key==WINDOW_LEFT else "правое окно")
 return ("Закрыть " if opened.get(key,false) else "Открыть ")+name

func toggle(key:String,player:Vector3)->bool:
 if not targets.has(key):return false
 var active:Tween=tweens.get(key)
 if is_instance_valid(active) and active.is_running():return false
 var new_open:bool=not bool(opened[key])
 if key=="front_door":
  # Never swing the actual leaf through the physical player's capsule.
  var local:=front_door.global_position
  var p:=Vector2(player.x-local.x,player.z-local.z)
  if p.y<.20 and p.x>-.22 and p.x<.96 and p.y>-.99:
   if is_instance_valid(table):table._set_notice("Отойдите от створки.",table.GOLD)
   return false
 opened[key]=new_open
 var goal:=0.
 if new_open:
  goal=1.65 if key=="front_door" else deg_to_rad(OPEN_DEG)*(1. if key==WINDOW_LEFT else -1.)
 var tween:=create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
 tweens[key]=tween
 tween.tween_property(targets[key],"rotation:y",goal,.52)
 if is_instance_valid(table) and is_instance_valid(table.supply):
  var props=table.supply.props
  # Positional one-shot swing now; a different impact exactly at closure.
  props.hinge_start(key,new_open,props.to_local(target_point(key)),-9.)
  if not new_open:
   tween.tween_callback(func():
    props.hinge_contact(key,props.to_local(target_point(key)),-7. if key=="front_door" else -11.))
 return true
