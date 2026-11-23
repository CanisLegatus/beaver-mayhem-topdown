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
var road_meshes=[]
var ground_mesh
var ground_texture
var build_stage=0
var build_index=0
var build_complete=false
var published=false
func begin_setup(g,info):
 game=g;data=info;texture_repeat=CanvasItem.TEXTURE_REPEAT_ENABLED
 for name in ["tree","logs","crate","ground","forest_ground","field_ground","town_ground","water"]:
  if ResourceLoader.exists("res://assets/"+name+".png"):textures[name]=game.assets.get_texture(name)
func setup(g,info):
 begin_setup(g,info)
 while not build_step():pass
 if is_inside_tree():publish()
func build_step()->bool:
 if build_stage==0:
  if build_index<data.buildings.size():
   var node=Building.new();node.setup(game,data.buildings[build_index]);add_child(node);buildings.append(node);build_index+=1;return false
  build_stage=1;build_index=0
 if build_stage==1:
  if build_index<data.props.size():add_prop(data.props[build_index]);build_index+=1;return false
  build_stage=2
 if build_stage==2:
  if preload("res://scripts/world/navigation.gd").repair_step(self):build_stage=3
  return false
 if build_stage==3:
  var rng=RandomNumberGenerator.new();rng.seed=game.level.model.cell_seed(data.cell,14)
  for i in range(15):decorations.append(Rect2(Vector2(data.cell)*800+Vector2(rng.randf_range(0,780),rng.randf_range(0,780)),Vector2(rng.randf_range(15,65),rng.randf_range(4,13))))
  build_stage=4;build_complete=true;queue_redraw()
 return build_complete
func publish(incremental=false):
 if published:return
 published=true
 var case_view=preload("res://scripts/investigation/presentation.gd").new();add_child(case_view);case_view.setup(game,data.cell,incremental)
func add_prop(p):
 var size=Vector2(26,26) if p.type.begins_with("tree") else Vector2(60,34) if p.type in ["logs","timber","tractor","cart","fallen_tree","workbench","sawmill_machine"] else Vector2(30,30)
 var rect=Rect2(p.position-size/2,size)
 props.append({"rect":rect,"type":p.type,"scale":p.scale,"angle":p.get("angle",0)})
 textures[p.type]=game.assets.get_texture(p.type)
 if p.type in ["wheat","corn","flowers","roots","garden"]:return
 var body=StaticBody2D.new();body.position=p.position;body.collision_layer=1;body.collision_mask=0
 var c=CollisionShape2D.new();var shape=RectangleShape2D.new();shape.size=size;c.shape=shape;body.add_child(c);add_child(body)
func blocked(p:Vector2,padding=18.0)->bool:
 for prop in props:
  if prop.type not in ["wheat","corn","flowers","roots","garden"] and prop.rect.grow(padding).has_point(p):return true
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
 if not build_complete:return
 var base=Vector2(data.cell)*800
 preload("res://scripts/world/terrain.gd").draw_ground(self,game.level.model,data.cell)
 var puddle_tex=game.assets.get_texture("puddle")
 if puddle_tex and (game.level.model.generation<4 or game.level.model.owner_at(data.cell) in ["neutral","beaver"]):
  for puddle in decorations:
   var side=maxf(puddle.size.x,puddle.size.y)*1.4
   draw_set_transform(puddle.get_center(),sin(puddle.position.x)*PI)
   draw_texture_rect(puddle_tex,Rect2(-Vector2.ONE*side/2,Vector2.ONE*side),false,Color(.35,.6,.65,.3))
  draw_set_transform(Vector2.ZERO)
 # Draw the ground shadow pass together to avoid interleaving untextured
 # geometry with every prop texture in the Compatibility renderer.
 for prop in props:
  if not prop_visible(prop):continue
  draw_set_transform(prop.rect.get_center()+Vector2(3,6),0,Vector2(1,.65))
  draw_circle(Vector2.ZERO,20*prop.scale,Color(0,0,0,.2))
 draw_set_transform(Vector2.ZERO)
 for prop in props:
  if not prop_visible(prop):continue
  var r=prop.rect
  var faction_style=preload("res://scripts/world/terrain.gd").style(self,r.get_center())
  var replacement=""
  if faction_style=="spacex" and prop.type in ["logs","timber","fallen_tree","workbench","sawmill_machine","tractor","cart","fence","well","hay"]:
   replacement="tech_campus_"+str(2 if prop.type in ["workbench","sawmill_machine","tractor","cart"] else 3 if prop.type in ["fence","well"] else 0)
  elif faction_style=="beaver" and prop.type in ["tractor","cart","hay","workbench","sawmill_machine"]:replacement="decor_beaver_0"
  var chosen=game.assets.get_texture(replacement) if replacement!="" else textures.get(prop.type)
  if chosen:
   var extent=preload("res://scripts/systems/prop_art.gd").dimensions(prop.type)
   var native=chosen.get_size()
   var size=native/maxf(native.x,native.y)*maxf(extent.x,extent.y)*prop.scale
   draw_set_transform(r.get_center(),prop.angle)
   draw_texture_rect(chosen,Rect2(-size/2,size),false)
   draw_set_transform(Vector2.ZERO)

 for site in data.get("district_sites",[]):preload("res://scripts/world/district_landscape.gd").draw_objects(self,site)
 if game.level.model.generation>=4:return
 for offset in [Vector2(280,300),Vector2(520,330),Vector2(290,620),Vector2(610,490)]:
  var point=base+offset
  var f=preload("res://scripts/world/terrain.gd").style(self,point)
  var index=[Vector2(280,300),Vector2(520,330),Vector2(290,620),Vector2(610,490)].find(offset)
  var tex=game.assets.get_texture(("tech_campus_" if f=="spacex" else "decor_"+f+"_")+str(index))
  if tex and not game.level.blocked(point,18):draw_texture_rect(tex,Rect2(point-Vector2(28,28),Vector2(56,56)),false)

func prop_visible(prop)->bool:
 return not (game.low_quality and prop.type in ["flowers","wheat","corn"] and int(prop.rect.position.x)%3==0)
