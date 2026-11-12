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
func setup(g,info):
 game=g;data=info
 for name in ["tree","logs","crate","ground","forest_ground","field_ground","town_ground","water"]:
  if ResourceLoader.exists("res://assets/"+name+".png"):textures[name]=game.assets.get_texture(name)
 for b in data.buildings:
  var node=Building.new();node.setup(game,b);add_child(node);buildings.append(node)
  if b.type in ["tavern","shop"]:
   var pos=b.rect.position+Vector2(120,185)
   if pos.distance_to(game.level.model.tavern.position)>10 and pos.distance_to(game.level.model.trump.position)>80:
    var npc=preload("res://scripts/systems/npc.gd").new();npc.setup(game,"keeper",pos);npc.set_meta("shop_type",b.type);add_child(npc);npcs.append(npc)
 for p in data.props:
  var size=Vector2(34,34) if p.type=="tree" else Vector2(77,30) if p.type=="logs" else Vector2(38,38)
  var rect=Rect2(p.position-size/2,size)
  props.append({"rect":rect,"type":p.type,"scale":p.scale})
  var body=StaticBody2D.new();body.position=p.position;body.collision_layer=1;body.collision_mask=0
  var c=CollisionShape2D.new();var shape=RectangleShape2D.new();shape.size=size;c.shape=shape;body.add_child(c);add_child(body)
  if p.type=="tree":
   var oc=LightOccluder2D.new();var poly=OccluderPolygon2D.new();poly.polygon=PackedVector2Array([Vector2(-14,-10),Vector2(14,-10),Vector2(14,13),Vector2(-14,13)]);oc.occluder=poly;body.add_child(oc)
 nav=AStarGrid2D.new();nav.region=Rect2i(0,0,20,20);nav.cell_size=Vector2(40,40);nav.offset=Vector2(data.cell)*800+Vector2(20,20);nav.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES;nav.update()
 var rects=[]
 for prop in props:rects.append(prop.rect)
 for b in buildings:
  for wall in b.walls:rects.append(Rect2(wall.position+b.position,wall.size))
  for f in b.furniture:rects.append(Rect2(f.rect.position+b.position,f.rect.size))
 for rect in rects:
  var r=rect.grow(17)
  var first=Vector2i(ceili((r.position.x-nav.offset.x)/40),ceili((r.position.y-nav.offset.y)/40))
  var last=Vector2i(floori((r.end.x-nav.offset.x-.001)/40),floori((r.end.y-nav.offset.y-.001)/40))
  for y in range(maxi(0,first.y),mini(19,last.y)+1):
   for x in range(maxi(0,first.x),mini(19,last.x)+1):nav.set_point_solid(Vector2i(x,y),true)
 var rng=RandomNumberGenerator.new();rng.seed=game.level.model.cell_seed(data.cell,14)
 for i in range(15):decorations.append(Rect2(Vector2(data.cell)*800+Vector2(rng.randf_range(0,780),rng.randf_range(0,780)),Vector2(rng.randf_range(15,65),rng.randf_range(4,13))))
 queue_redraw()
func blocked(p:Vector2,padding=18.0)->bool:
 for prop in props:
  if prop.rect.grow(padding).has_point(p):return true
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
 var tint=game.level.model.BIOMES[data.biome].color
 var tex_name="forest_ground" if data.biome=="forest" else "field_ground" if data.biome=="field" else "town_ground"
 if textures.has(tex_name):
  for x in range(4):
   for y in range(4):draw_texture_rect(textures[tex_name],Rect2(base+Vector2(x,y)*200,Vector2.ONE*200),false,Color(.9,1,1))
 elif textures.has("ground"):draw_texture_rect(textures.ground,Rect2(base,Vector2.ONE*800),false,tint.lightened(.3))
 draw_rect(Rect2(base,Vector2.ONE*800),Color(tint,.16))
 for offset in [Vector2i(-1,0),Vector2i(1,0),Vector2i(0,-1),Vector2i(0,1)]:
  var key=data.cell+offset
  if not game.level.model.chunks.has(key):continue
  var other=game.level.model.chunks[key].biome
  if other==data.biome:continue
  var adjacent="forest_ground" if other=="forest" else "field_ground" if other=="field" else "town_ground"
  if not textures.has(adjacent):continue
  for step in range(4):
   var alpha=(4-step)*.08
   var r=Rect2(base+Vector2(step*10 if offset.x<0 else 790-step*10,0),Vector2(10,800)) if offset.x!=0 else Rect2(base+Vector2(0,step*10 if offset.y<0 else 790-step*10),Vector2(800,10))
   draw_texture_rect(textures[adjacent],r,false,Color(1,1,1,alpha))
 # Crossroads are guaranteed clear between neighboring chunks.
 draw_rect(Rect2(base+Vector2(350,0),Vector2(100,800)),Color(.31,.3,.23,.48))
 draw_rect(Rect2(base+Vector2(0,395),Vector2(800,90)),Color(.31,.3,.23,.48))
 for puddle in decorations:draw_style_box(game.puddle_style,puddle)
 for prop in props:
  var r=prop.rect
  draw_rect(Rect2(r.position+Vector2(6,7),r.size),Color(0,0,0,.25))
  if textures.has(prop.type):draw_texture_rect(textures[prop.type],r.grow(45*prop.scale if prop.type=="tree" else 5),false)
