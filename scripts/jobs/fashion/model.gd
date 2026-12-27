extends Node3D
const Body=preload("res://assets/jobs/fashion/beaver-runway.glb")
var actor:Node3D
var rig:Skeleton3D
var anim:AnimationPlayer
var pieces:Dictionary={}
var cloth:Array[Material]=[]
var base_colors:Array[Color]=[]
var look_now:Array=[]
var stains:Array[MeshInstance3D]=[]
var active_clip=""
func _ready()->void:
 actor=Body.instantiate();add_child(actor)
 rig=actor.find_children("*","Skeleton3D",true,false)[0]
 anim=actor.find_children("*","AnimationPlayer",true,false)[0]
 for child in actor.find_children("*","MeshInstance3D",true,false):pieces[str(child.name)]=child
 # physical squashed tomato spots fixed on the garment's chest, not on HUD.
 var anchor:=BoneAttachment3D.new();anchor.bone_name="chest";rig.add_child(anchor)
 for i in 4:
  var v:=MeshInstance3D.new();var plate:=SphereMesh.new()
  plate.radius=.045;plate.height=.09;plate.radial_segments=9;plate.rings=4
  var s:=StandardMaterial3D.new();s.albedo_color=Color("#b81c31");s.roughness=.54
  v.mesh=plate;v.material_override=s;v.scale=Vector3(.14,1.,1.4)
  v.position=Vector3(.20,-.11-.07*float(i/2),-.09+.16*float(i%2))
  anchor.add_child(v);stains.append(v);v.hide()
 equip([0,0,0,0,0])
func equip(look:Array)->void:
 look_now=look.duplicate()
 var slots=["Top","Pants","Shoes","Hair","Makeup"]
 cloth.clear();base_colors.clear()
 for slot in 5:
  for i in 3:
   var name=slots[slot]+str(i)
   if not pieces.has(name):continue
   var m:MeshInstance3D=pieces[name];m.visible=look[slot]==i
   if slot==0 and m.visible:
    for s in m.mesh.get_surface_count():
     var mat:StandardMaterial3D=m.mesh.surface_get_material(s).duplicate()
     m.set_surface_override_material(s,mat);cloth.append(mat);base_colors.append(mat.albedo_color)
func stain(amount:int)->void:
 for i in stains.size():stains[i].visible=amount>i
 for i in cloth.size():cloth[i].albedo_color=base_colors[i].lerp(Color("#b92b28"),.15*mini(4,amount))
func _frame(clip:String,t:float)->void:
 if active_clip!=clip:anim.play(clip);anim.pause();active_clip=clip
 var len=anim.get_animation(clip).length
 anim.seek(fposmod(t,maxf(.001,len)),true)
func style_walk(_distance:float,t:float,_weight:=1.0,dodge:=0.0)->void:
 _frame("catwalk",t);actor.rotation.z=-dodge*.12
func pose(t:float,spin:=false)->void:
 _frame("pose" if spin else "idle",t)
 actor.rotation.z=0.
 if spin:rotation.y=-PI/2.+t*TAU
