extends RefCounted
## A single metre-space scene on land and in navigation. The campaign anchors
## stay independent of this visual handoff and still map EN to real world.
const Terminal=preload("res://assets/jobs/port_hub/terminal-exterior.glb")
const Concourse=preload("res://assets/jobs/port_hub/terminal-concourse.glb")
const Pier=preload("res://assets/jobs/port_hub/pier.glb")
const Yard=preload("res://assets/jobs/port_hub/harbor-yard.glb")
const Crafts=preload("res://scripts/jobs/port_hub/moored_craft.gd")
const MaterialFit=preload("res://scripts/jobs/port_hub/skin.gd")
const BERTH_LOCAL:=Vector3(-6.5,-.96,-21.5)
const PIER_RECT:=Rect2(Vector2(-2.885,-22.87),Vector2(5.77,12.41))
static func nav_origin()->Vector3:return -BERTH_LOCAL
static func to_en(local:Vector2)->Vector2:
 return Vector2(local.x-BERTH_LOCAL.x,BERTH_LOCAL.z-local.y)
static func nav_obstacles()->Array[Rect2]:
 var rows:Array[Rect2]=[]
 # Deck, copings and vessels from the shared authored objects, in berth EN.
 # The new west bank has 7.015m of clear water to the central wooden pier.
 for face:Rect2 in [PIER_RECT,Rect2(-15.625,-40.57,5.85,31.14),
   Rect2(6.575,-40.57,5.85,31.14),Rect2(-18.69,-33.16,2.52,7.53),
   Rect2(3.12,-39.75,3.24,8.48)]:
  var left_high:=to_en(Vector2(face.position.x,face.end.y))
  rows.append(Rect2(left_high,face.size))
 return rows
static func mount_quay(parent:Node3D,local_origin:=Vector3.ZERO)->Node3D:
 var dock:=Pier.instantiate() as Node3D
 dock.name="AuthoredCentralPier";parent.add_child(dock);dock.position=local_origin
 dock.add_child(Yard.instantiate());MaterialFit.wrap(dock,false,true);Crafts.mount(dock)
 return dock
static func mount_terminal(parent:Node3D,local_origin:=Vector3.ZERO,show_through_entrance:=false)->Node3D:
 var facade:=Terminal.instantiate() as Node3D
 facade.name="AuthoredHarborTerminal";parent.add_child(facade);facade.position=local_origin
 MaterialFit.wrap(facade,false,true)
 if show_through_entrance:
  var entry:=Concourse.instantiate() as Node3D
  entry.name="VisibleConcourse";facade.add_child(entry);MaterialFit.wrap(entry,false,false)
 var title:=Label3D.new();facade.add_child(title)
 title.text="СЕВЕРНАЯ ГАВАНЬ";title.font_size=40;title.pixel_size=.010
 title.modulate=Color("#eee0b0");title.outline_size=4
 title.position=Vector3(0,3.29,-12.985);title.rotation.y=PI
 return facade
static func mount_workboat(parent:Node3D)->Node3D:
 var installed:Node3D=load("res://scripts/jobs/maritime/trawler.gd").new()
 installed.name="AssignedSever12";parent.add_child(installed)
 installed.position=BERTH_LOCAL;installed.build()
 return installed
