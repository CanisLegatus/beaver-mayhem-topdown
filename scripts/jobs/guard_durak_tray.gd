extends Node3D
## Physical board dressing for Durak. Reads only table cards from the rules,
## never either player's hidden hand, and never changes the game state.
const Tray=preload("res://assets/jobs/guard/keeper-durak-tray.glb")
const Rules=preload("res://scripts/minigames/guard_durak_rules.gd")
const LOCATION:=Vector3(1.65,.410,-2.25)
const DOG_SEAT:=Vector3(2.20,.028,-2.25)
const PLAYER_EYE:=Vector3(.92,1.23,-2.25)
const SURFACE:=LOCATION+Vector3(0.,.004,0.)
const YAW:=PI

static func world_slot(offset:Vector3)->Vector3:return LOCATION+Basis(Vector3.UP,YAW)*offset
const TRACK_Z:=[0.0,.049,-.049,.098,-.098,.147]
var stock_mesh:Mesh
var stock_material:StandardMaterial3D
var table_cards:Dictionary={}
var slots:Dictionary={}
var pending_paw_card:=-1
# One complete face per card ID, mounted before gameplay. Hidden nodes never
# reveal the player's/dealer's hand; sync_table alone owns actual visibility.
var card_pool:Array[MeshInstance3D]=[]
var card_tweens:Dictionary={}

func setup(mesh:Mesh)->void:
 position=LOCATION;rotation.y=YAW
 stock_mesh=mesh
 stock_material=StandardMaterial3D.new()
 stock_material.albedo_color=Color("#e0cba3")
 stock_material.roughness=.82
 var source:Node3D=Tray.instantiate()
 var source_mesh:MeshInstance3D=source.find_children("*","MeshInstance3D",true,false).front()
 var felt_mesh:=ArrayMesh.new()
 for id in [1,4,5]:
  felt_mesh.add_surface_from_arrays(source_mesh.mesh.surface_get_primitive_type(id),source_mesh.mesh.surface_get_arrays(id))
  var finish:Material=source_mesh.mesh.surface_get_material(id)
  if id==1:
   var cloth:=StandardMaterial3D.new()
   cloth.resource_name="Woven keeper cloth · Durak"
   cloth.albedo_texture=load("res://assets/jobs/guard/keeper-felt-r11_albedo.png")
   cloth.normal_enabled=true
   cloth.normal_texture=load("res://assets/jobs/guard/keeper-felt-r11_normal.png")
   cloth.normal_scale=.30
   cloth.roughness=.95
   cloth.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
   # The original tray UVs are not metre-based. Triplanar repeats the
   # woven fibre over the real small surface regardless of UV packing.
   cloth.uv1_triplanar=true;cloth.uv1_scale=Vector3.ONE*4.0
   finish=cloth
  felt_mesh.surface_set_material(felt_mesh.get_surface_count()-1,finish)
 source.free()
 var stand:=MeshInstance3D.new();stand.mesh=felt_mesh
 stand.name="CardStand"
 add_child(stand)
 for id in range(36):
  var card:=_card(id)
  card.hide();card_pool.append(card)

func _slot(i:int,defending:bool)->Vector3:
 return Vector3(-.017 if defending else .041,.006,slot_offset(i))

static func slot_offset(i:int)->float:return TRACK_Z[clampi(i,0,5)]

func _card(id:int)->MeshInstance3D:
 var mesh:=MeshInstance3D.new()
 mesh.name="PlayedCard_%d"%id
 mesh.mesh=stock_mesh
 mesh.material_override=stock_material
 var face:=Label3D.new();face.shaded=true
 face.text=Rules.name_card(id)
 face.font_size=42
 face.pixel_size=.0076
 face.outline_size=0
 face.modulate=Color("#6a302a") if Rules.suit(id) in [1,2] else Color("#211a14")
 face.position=Vector3(0.,.016,.005)
 face.rotation_degrees.x=-90.
 mesh.add_child(face)
 add_child(mesh)
 mesh.scale=Vector3.ONE*.039
 mesh.rotate_y(PI/2.)
 return mesh

func sync_table(pairs:Array,actor:int=-1,kind:StringName=&"",committed_card:int=-1,await_contact:=false)->void:
 var next:Dictionary={}
 for i in mini(pairs.size(),6):
  var row:Array=pairs[i]
  for side in range(2):
   var id:int=row[side]
   if id<0:continue
   var where:=_slot(i,side==1)
   next[id]=where
   if not table_cards.has(id):
    if id>=card_pool.size():continue
    var visual:=card_pool[id]
    _stop_slide(id)
    table_cards[id]=visual
    visual.position=where
    visual.show()
    if id==committed_card and kind in [&"attack",&"defend"] and visible:
     visual.position.x=-.113 if actor==Rules.DOG else .117
     visual.position.y=.019
     if await_contact:pending_paw_card=id
     else:_slide(visual,where,.25 if actor==Rules.DOG else .21)
   elif slots.get(id)!=where:
    table_cards[id].position=where
 for id:int in table_cards.keys():
  if not next.has(id):
   _stop_slide(id)
   table_cards[id].hide()
   table_cards.erase(id)
   if pending_paw_card==id:pending_paw_card=-1
 slots=next

func _stop_slide(id:int)->void:
 var old:Tween=card_tweens.get(id)
 if is_instance_valid(old):old.kill()
 card_tweens.erase(id)

func _slide(card:MeshInstance3D,where:Vector3,duration:float)->void:
 var id:=int(String(card.name).trim_prefix("PlayedCard_"))
 _stop_slide(id)
 var move:=create_tween()
 card_tweens[id]=move
 move.tween_property(card,"position",where,duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func release_paw(immediate:=false)->void:
 var id:=pending_paw_card
 pending_paw_card=-1
 if id<0 or not table_cards.has(id) or not slots.has(id):return
 if immediate:table_cards[id].position=slots[id]
 else:_slide(table_cards[id],slots[id],.22)
