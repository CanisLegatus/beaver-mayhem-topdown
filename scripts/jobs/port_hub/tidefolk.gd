extends Node3D
## Original complete Tidefolk rigs. Separate tissue, sockets, webbed feet and
## garment parts move at actual pivots; no generic beaver or sphere puppet.
const RIGS=[
 preload("res://assets/jobs/port_hub/silt-keeper.glb"),
 preload("res://assets/jobs/port_hub/pearl-scribe.glb"),
 preload("res://assets/jobs/port_hub/brine-warden.glb")
]
var art:Node3D
var joints:Dictionary={}
var archetype:=0
func equip(look:Array)->void:
 var role:=posmod(int(look[0]),RIGS.size()) if not look.is_empty() else 0
 if is_instance_valid(art) and role==archetype:return
 if is_instance_valid(art):art.free()
 archetype=role
 art=RIGS[archetype].instantiate();add_child(art)
 joints.clear()
 for name_code in ["Torso","Head","ArmL","ArmR","FootL","FootR","Tentacle0","Tentacle1","Tentacle2","Tentacle3","Tentacle4","Tentacle5","Tentacle6","Tentacle7"]:
  var joint:=art.find_child("P_"+name_code,true,false) as Node3D
  if joint!=null:joints[name_code]={"bone":joint,"position":joint.position,"rotation":joint.rotation}

func _bend(key:String,delta:Vector3,lift:=Vector3.ZERO)->void:
 if not joints.has(key):return
 var p:Dictionary=joints[key]
 p.bone.rotation=p.rotation+delta;p.bone.position=p.position+lift

func _mantle(t:float,weight:float)->void:
 for i in 8:
  var slow:=sin(t*2.15+i*.43+float(archetype)*.51)
  var lag:=cos(t*3.2+i*.74)
  _bend("Tentacle"+str(i),Vector3(slow*.081,lag*.094,slow*.070)*weight)

func style_walk(_d:float,t:float,_weight:=1.,_dodge:=0.)->void:
 var k:=t*TAU*1.35
 var swing:=sin(k);var bob:=absf(cos(k))*.019
 _bend("Torso",Vector3(.013*sin(k*.5),.012*swing,.032*cos(k)),Vector3(0,bob,0))
 _bend("Head",Vector3(.026*sin(k),.035*sin(k*.5),-.020*swing),Vector3(0,bob,0))
 _bend("FootL",Vector3(-.26*swing,0,0),Vector3(0,maxf(0.,-.091*swing),.155*cos(k)))
 _bend("FootR",Vector3(.26*swing,0,0),Vector3(0,maxf(0.,.091*swing),-.155*cos(k)))
 _bend("ArmL",Vector3(.29*swing,0,.026),Vector3(0,bob,0))
 _bend("ArmR",Vector3(-.29*swing,0,-.026),Vector3(0,bob,0))
 _mantle(t,1.4)

func pose(t:float,_working:=false)->void:
 var breath:=.012*sin(t*1.72)
 _bend("Torso",Vector3(.017*sin(t*.71),0.,.019*sin(t*.52)),Vector3(0,breath,0))
 _bend("Head",Vector3(.07*cos(t*.81),.14*sin(t*.51),.056*cos(t*.63)),Vector3(0,breath,0))
 _bend("ArmL",Vector3(.09*sin(t*.72),0,.072),Vector3(0,breath,0))
 _bend("ArmR",Vector3(-.16*sin(t*.96),.08*sin(t*.31),-.073),Vector3(0,breath,0))
 _bend("FootL",Vector3.ZERO);_bend("FootR",Vector3.ZERO)
 _mantle(t,1.0)
