extends RefCounted
## Pure presentation: hinge targets, board coordinates, materials for interactive states
## and all gameplay collision remain with their authoritative stages.
static func mount(parent:Node3D,id:String,p:=Vector3.ZERO,scale_:Vector3=Vector3.ONE,yaw:=0.0)->Node3D:
 var model:=load("res://assets/interior_craft/"+id+".scn") as PackedScene
 if not model:return null
 var n:=model.instantiate() as Node3D
 n.name="Craft_"+id;n.position=p;n.scale=scale_;n.rotation.y=yaw;parent.add_child(n)
 return n
