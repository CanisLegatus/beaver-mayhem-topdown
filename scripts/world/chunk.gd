extends Node2D
const Building=preload("res://scripts/world/building.gd")
var game
var data
var props=[]
var buildings=[]
var nav:AStarGrid2D
var textures={}
var decorations=[]
var npcs=[]
var reachable={}
var ground_mesh
var ground_texture
func setup(g,info):
 game=g;data=info;texture_repeat=CanvasItem.TEXTURE_REPEAT_ENABLED
 for name in ["tree","logs","crate","ground","forest_ground","field_ground","town_ground","water"]:
  if ResourceLoader.exists("res://assets/"+name+".png"):textures[name]=game.assets.get_texture(name)
 for b in data.buildings:
  var node=Building.new();node.setup(game,b);add_child(node);buildings.append(node)
  if node.modular:
   var candidates=node.resident_positions
   var max_residents=3 if b.type in ["tavern","mansion"] else 1
   for i in range(mini(max_residents,candidates.size())):
    var index=int((i+1)*candidates.size()/float(max_residents+1))
    index=mini(index,candidates.size()-1)
    var pos=b.rect.position+candidates[index]
    if pos.distance_to(game.level.model.trump.position)<90:continue
    var npc=preload("res://scripts/systems/npc.gd").new()
    npc.setup(game,"keeper",pos);npc.set_meta("shop_type",b.type)
    npc.role="merchant" if b.type in ["tavern","shop"] and i==0 else "worker" if b.type in ["workshop","barn"] else "resident"
    npc.room=node;npc.home=pos;npc.roam_target=pos
    npc.visual.modulate=[Color("c7d9ca"),Color("d9ba97"),Color("94b7be")][i%3]
    add_child(npc);npcs.append(npc)
 for p in data.props:
  var size=Vector2(26,26) if p.type.begins_with("tree") else Vector2(60,34) if p.type in ["logs","timber","tractor","cart"] else Vector2(30,30)
  var rect=Rect2(p.position-size/2,size)
  props.append({"rect":rect,"type":p.type,"scale":p.scale,"angle":p.get("angle",0)})
  textures[p.type]=game.assets.get_texture(p.type)
  if p.type in ["wheat","corn","flowers"]:continue
  var body=StaticBody2D.new();body.position=p.position;body.collision_layer=1;body.collision_mask=0
  var c=CollisionShape2D.new();var shape=RectangleShape2D.new();shape.size=size;c.shape=shape;body.add_child(c);add_child(body)
  if p.type.begins_with("tree"):
   var oc=LightOccluder2D.new();var poly=OccluderPolygon2D.new();poly.polygon=PackedVector2Array([Vector2(-14,-10),Vector2(14,-10),Vector2(14,13),Vector2(-14,13)]);oc.occluder=poly;body.add_child(oc)
 preload("res://scripts/world/navigation.gd").repair(self)
 # Validate residents against the same navigation raster used by live actors.
 var base=Vector2(data.cell)*800
 for npc in npcs.duplicate():
  var old=npc.position
  var valid=false
  var room=npc.room
  for candidate in room.resident_positions:
   var cell=Vector2i((room.position+candidate-base)/40)
   if not nav.is_in_boundsv(cell) or nav.is_point_solid(cell):continue
   var p=base+Vector2(cell)*40+Vector2(20,20)
   if not room.contains_floor(p) or blocked(p,19):continue
   if not reachable.has(cell):continue
   var occupied=false
   for other in npcs:
    if other!=npc and other.position.distance_to(p)<50:occupied=true
   if occupied:continue
   npc.position=p;npc.home=p;npc.roam_target=p;valid=true;break
  if not valid:
   npcs.erase(npc);npc.queue_free()
 var rng=RandomNumberGenerator.new();rng.seed=game.level.model.cell_seed(data.cell,14)
 for i in range(15):decorations.append(Rect2(Vector2(data.cell)*800+Vector2(rng.randf_range(0,780),rng.randf_range(0,780)),Vector2(rng.randf_range(15,65),rng.randf_range(4,13))))
 queue_redraw()
func blocked(p:Vector2,padding=18.0)->bool:
 for prop in props:
  if prop.type not in ["wheat","corn","flowers"] and prop.rect.grow(padding).has_point(p):return true
 for b in buildings:
  if b.blocked(p,padding):return true
 return false
func steer(pos:Vector2,target:Vector2)->Vector2:
 var base=Vector2(data.cell)*800
 var local_target=target-base
 var outside=false
 if local_target.x<0 or local_target.x>=800 or local_target.y<0 or local_target.y>=800:
  outside=true
  var dir=target-(base+Vector2(400,440))
  if absf(dir.x)>absf(dir.y):local_target=Vector2(820 if dir.x>0 else -20,440)
  else:local_target=Vector2(400,820 if dir.y>0 else -20)
 if outside and pos.distance_to(base+local_target)<100:return (base+local_target-pos).normalized()
 var source=Vector2i(clampi(int((pos.x-base.x)/40),0,19),clampi(int((pos.y-base.y)/40),0,19))
 var dest=Vector2i(clampi(int(local_target.x/40),0,19),clampi(int(local_target.y/40),0,19))
 if nav.is_point_solid(source):return (target-pos).normalized()
 if nav.is_point_solid(dest):
  for offset in [Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1)]:
   if nav.is_in_boundsv(dest+offset) and not nav.is_point_solid(dest+offset):dest+=offset;break
 if nav.is_point_solid(dest):return Vector2.ZERO
 var path=nav.get_point_path(source,dest)
 if path.size()>1:return (path[1]-pos).normalized()
 return ((base+local_target if outside else target)-pos).normalized()
func _draw():
 var base=Vector2(data.cell)*800
 preload("res://scripts/world/terrain.gd").draw_ground(self,game.level.model,data.cell)
 for puddle in decorations:draw_style_box(game.puddle_style,puddle)
 for prop in props:
  if game.low_quality and prop.type in ["flowers","wheat","corn"] and int(prop.rect.position.x)%3==0:continue
  var r=prop.rect
  draw_rect(Rect2(r.position+Vector2(6,7),r.size),Color(0,0,0,.25))
  if textures.has(prop.type) and textures[prop.type]:
   var size=Vector2(115,145)*prop.scale if prop.type.begins_with("tree") else Vector2(66,66)*prop.scale
   if prop.type in ["wheat","corn"]:size=Vector2(110,110)
   draw_set_transform(r.get_center(),prop.angle)
   draw_texture_rect(textures[prop.type],Rect2(-size/2,size),false)
   draw_set_transform(Vector2.ZERO)
