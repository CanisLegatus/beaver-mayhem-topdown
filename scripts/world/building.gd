extends Node2D
const Layouts=preload("res://scripts/world/layouts.gd")
var game
var data={}
var walls=[]
var furniture=[]
var dividers=[]
var roof:Node2D
var roof_alpha=1.0
var reveal=false
var textures={}
var modular=false
var door_position=Vector2(120,290)
var resident_positions=[]
func setup(g,info):
 game=g;data=info;position=data.rect.position;texture_repeat=CanvasItem.TEXTURE_REPEAT_ENABLED
 for type in ["shed","bed","table","bar","wardrobe","chair","stove"]:
  if game!=null and ResourceLoader.exists("res://assets/"+type+".png"):textures[type]=game.assets.get_texture(type)
 modular=not data.get("cells",[]).is_empty()
 if modular:
  setup_modular();return
 var size=data.rect.size
 door_position=Vector2(120,size.y)
 # South-facing 88-unit doorway and unobstructed central aisle.
 walls=[Rect2(0,0,size.x,12),Rect2(0,0,12,size.y),Rect2(size.x-12,0,12,size.y),Rect2(0,size.y-12,76,12),Rect2(164,size.y-12,size.x-164,12)]
 var rng=RandomNumberGenerator.new();rng.seed=data.seed
 if data.type in ["house","cabin"]:
  var partition=rng.randi_range(126,158)
  walls.append(Rect2(12,partition,58,9));walls.append(Rect2(170,partition,58,9))
  furniture=[{"rect":Rect2(22,25,57,84),"type":"bed"},{"rect":Rect2(176,22,40,68),"type":"wardrobe"},{"rect":Rect2(24,188,47,49),"type":"table"}]
 elif data.type=="tavern":
  furniture=[{"rect":Rect2(22,28,60,78),"type":"bar"},{"rect":Rect2(175,170,44,48),"type":"table"},{"rect":Rect2(22,185,42,48),"type":"table"},{"rect":Rect2(181,240,23,25),"type":"chair"}]
 elif data.type=="shop":
  furniture=[{"rect":Rect2(20,25,53,75),"type":"wardrobe"},{"rect":Rect2(175,25,43,100),"type":"bar"},{"rect":Rect2(23,186,44,44),"type":"table"}]
 else:
  furniture=[{"rect":Rect2(22,35,50,65),"type":"wardrobe"},{"rect":Rect2(177,35,40,50),"type":"stove"},{"rect":Rect2(25,200,45,45),"type":"table"}]
 if rng.randf()<.5:furniture.append({"rect":Rect2(180,110,25,28),"type":"chair"})
 if rng.randf()<.5:
  for f in furniture:f.rect.position.x=data.rect.size.x-f.rect.end.x
 for rect in walls:add_solid(rect)
 for item in furniture:add_solid(item.rect)
 roof=Node2D.new();roof.texture_repeat=CanvasItem.TEXTURE_REPEAT_ENABLED;roof.z_index=3500;add_child(roof);roof.draw.connect(draw_roof)
func add_solid(rect:Rect2):
 var body=StaticBody2D.new();body.set_meta("solid_rect",rect);body.position=rect.get_center();body.collision_layer=1;body.collision_mask=0
 var collision=CollisionShape2D.new();var shape=RectangleShape2D.new();shape.size=rect.size;collision.shape=shape;body.add_child(collision);add_child(body)
func blocked(world_pos:Vector2,padding=18.0)->bool:
 var p=world_pos-position
 for rect in walls:
  if rect.grow(padding).has_point(p):return true
 for f in furniture:
  if f.rect.grow(padding).has_point(p):return true
 return false
func _process(dt):
 if not is_instance_valid(game.player):return
 var rect=Rect2(position,data.rect.size)
 var distance=game.player.position.distance_to(rect.get_center())
 if (contains_floor(game.player.position) if modular else rect.grow(40).has_point(game.player.position)) or distance<185:reveal=true
 elif not rect.grow(90).has_point(game.player.position) and distance>230:reveal=false
 roof_alpha=move_toward(roof_alpha,0.0 if reveal else 1.0,dt*3.2)
 roof.modulate.a=roof_alpha
func _draw():
 if modular:
  draw_modular();return
 draw_floor(Rect2(Vector2.ZERO,data.rect.size))
 for f in furniture:
  if textures.has(f.type):draw_texture_rect(textures[f.type],f.rect.grow(4),false)
  else:draw_style_box(game.log_style,f.rect)
 for rect in walls:
  draw_wall(rect)
 draw_rect(Rect2(230,90,10,37),Color("edc780"))
 draw_line(Vector2(80,282),Vector2(160,282),Color("e5c58b"),3)
func draw_roof():
 var f=preload("res://scripts/world/terrain.gd").style(self,position+data.rect.size*.5)
 var category={"tavern":"tavern","workshop":"workshop","shop":"armory"}.get(data.type,"house")
 if f=="spacex" and game.level.model.generation>=4:
  draw_campus_roof(category)
  return
 var art=game.assets.get_texture("building_"+f+"_"+category)
 if art!=null:
  if modular:
   # Clip the generated roof material to the existing footprint to retain readable walls.
   for cell in data.cells:
    var tile=Rect2(Vector2(cell)*40,Vector2(40,40))
    var source=Rect2(tile.position/data.rect.size*art.get_size(),tile.size/data.rect.size*art.get_size())
    roof.draw_texture_rect_region(art,tile,source)
  else:roof.draw_texture_rect(art,Rect2(Vector2.ZERO,data.rect.size),false)
  roof.draw_string(ThemeDB.fallback_font,Vector2(18,55),category.to_upper(),HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color("fff0cf"))
  return
 if modular:
  draw_modular_roof();return
 if textures.has("shed"):roof.draw_texture_rect(textures.shed,Rect2(-10,-10,260,310),false,Color("a3b9b1") if data.type=="tavern" else Color.WHITE)
 roof.draw_string(ThemeDB.fallback_font,Vector2(48,165),data.type.to_upper(),HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color("f2cd91"))

func draw_campus_roof(category:String):
 var area=Rect2(Vector2.ZERO,data.rect.size)
 if modular and data.form!="rectangle":
  for cell in data.cells:
   var tile=Rect2(Vector2(cell)*40,Vector2.ONE*40)
   roof.draw_rect(tile,Color("3f5260"))
   roof.draw_rect(tile.grow(-2),Color("526671"),false,1)
  return
 roof.draw_rect(area,Color("25313a"))
 roof.draw_rect(area.grow(-7),Color("b4bfbe"))
 roof.draw_rect(area.grow(-16),Color("435663"))
 var center=area.get_center()
 var panels=Rect2(center-Vector2(54,33),Vector2(108,66))
 roof.draw_rect(panels,Color("2a3846"))
 for i in range(3):
  var strip=Rect2(panels.position+Vector2(7+i*33,7),Vector2(28,52))
  roof.draw_rect(strip,Color("477281"))
  roof.draw_rect(strip,Color("6ba0aa"),false,1)
 var led=Color("48d6e9") if category!="tavern" else Color("ef70cb")
 roof.draw_line(Vector2(18,20),Vector2(80,20),led,3)
 roof.draw_line(area.end-Vector2(18,20),area.end-Vector2(80,20),led,3)
 if category!="house":roof.draw_string(ThemeDB.fallback_font,Vector2(28,54),category.to_upper(),HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color("ecfcff"))

func contains_floor(p:Vector2)->bool:
 return Layouts.contains(data,p-position) if modular else data.rect.has_point(p)
func setup_modular():
 door_position=Layouts.door(data)
 var rng=RandomNumberGenerator.new();rng.seed=data.seed
 var estate=data.type=="mansion"
 for cell in data.cells:
  var p=Vector2(cell)*40
  for offset in [Vector2i(0,-1),Vector2i(-1,0),Vector2i(1,0),Vector2i(0,1)]:
   if cell+offset in data.cells:continue
   var r=Rect2(p,Vector2(40,9)) if offset.y==-1 else Rect2(p+Vector2(0,31),Vector2(40,9)) if offset.y==1 else Rect2(p,Vector2(9,40)) if offset.x==-1 else Rect2(p+Vector2(31,0),Vector2(9,40))
   var is_door=offset.y==1 and absf(r.get_center().x-door_position.x)<61 and absf(r.end.y-data.rect.size.y)<1
   # Mansion courtyard has open, 150-unit arcades through the shared street corridors.
   var global_r=Rect2(position+r.position,r.size)
   var local=global_r.get_center()-Vector2(Vector2i(position/800))*800
   var arcade=estate and (absf(local.x-400)<76 or absf(local.y-440)<86)
   if not is_door and not arcade:walls.append(r)
 # Partial room dividers have a three-tile doorway for real collision/navigation clearance.
 for row in range(3,int(data.rect.size.y/40),3):
  var run=[]
  for x in range(int(data.rect.size.x/40)+1):
   var present=Vector2i(x,row) in data.cells and Vector2i(x,row-1) in data.cells
   if present:run.append(x)
   if not present and not run.is_empty():
    if run.size()>=5:
     var middle=run[run.size()/2]*40+20
     var left=run[0]*40+9
     var right=(run[-1]+1)*40-9
     for r in [Rect2(left,row*40,middle-60-left,8),Rect2(middle+60,row*40,right-middle-60,8)]:
      var local=position+r.get_center()-Vector2(Vector2i(position/800))*800
      if r.size.x>0 and not (estate and (absf(local.x-400)<100 or absf(local.y-440)<110)):
       walls.append(r);dividers.append(r)
    run=[]
 # Furniture sits along outer room corners; wide halls remain empty.
 for cell in data.cells:
  var p=Vector2(cell)*40
  if cell.x%3!=0 or cell.y%3!=0:continue
  if cell+Vector2i(1,0) not in data.cells or cell+Vector2i(0,1) not in data.cells:continue
  if p.distance_to(door_position)<115:continue
  var local=position+p-Vector2(Vector2i(position/800))*800
  if estate and (absf(local.x-400)<100 or absf(local.y-440)<110):continue
  var type="bed" if data.type in ["house","cabin","mansion"] else "table" if data.type=="tavern" else "wardrobe" if data.type in ["shop","barn"] else "stove"
  var room_width=0
  for x in range(int(data.rect.size.x/40)):
   if Vector2i(x,cell.y) in data.cells:room_width+=1
  var width=24 if room_width<=3 else 39
  # Wing rooms have a 120-unit width; compact furnishings preserve their raster aisle.
  if cell+Vector2i(3,0) not in data.cells:width=24
  var r=Rect2(p+Vector2(12,12),Vector2(width,42))
  var clear=true
  for wall in walls:
   if wall.grow(20).intersects(r):clear=false
  if clear:furniture.append({"rect":r,"type":type})
 # Residents are placed in floor cells with actual actor clearance.
 for cell in data.cells:
  var p=Vector2(cell)*40+Vector2(20,20)
  var clear=true
  for wall in walls:
   if wall.grow(18).has_point(p):clear=false
  for f in furniture:
   if f.rect.grow(22).has_point(p):clear=false
  if clear and p.distance_to(door_position)>55:resident_positions.append(p)
 merge_walls()
 for r in walls:add_solid(r)
 for f in furniture:add_solid(f.rect)
 roof=Node2D.new();roof.texture_repeat=CanvasItem.TEXTURE_REPEAT_ENABLED;roof.z_index=3500;add_child(roof);roof.draw.connect(draw_roof)
func draw_modular():
 for cell in data.cells:
  var p=Vector2(cell)*40
  draw_floor(Rect2(p,Vector2(40,40)))
 for f in furniture:
  if textures.has(f.type):draw_texture_rect(textures[f.type],f.rect.grow(3),false)
 for r in walls:
  draw_wall(r)
 for r in walls:
  if r.size.x>=70:
   for x in range(int(r.position.x)+24,int(r.end.x)-12,80):
    draw_window(Vector2(x+12,r.position.y+4),0)
  elif r.size.y>=70:
   for y in range(int(r.position.y)+25,int(r.end.y)-12,80):draw_window(Vector2(r.position.x+4,y+12),PI/2)
 for step in range(3):draw_line(door_position+Vector2(-43,step*5),door_position+Vector2(43,step*5),Color("c2a371"),3)
 draw_line(door_position+Vector2(-35,-6),door_position+Vector2(35,-6),Color("f4d291"),3)
func draw_modular_roof():
 var tex=game.assets.get_texture("roof_v3_"+str(data.roof))
 if not tex:return
 # Continuous shingle UVs over each occupied footprint tile; no roof over courtyards.
 for c in data.cells:
  var p=Vector2(c)*40
  roof.draw_texture_rect_region(tex,Rect2(p,Vector2(40,40)),Rect2(p,Vector2(40,40)),Color.WHITE,false,false)
 for r in walls:roof.draw_rect(r.grow(3),Color("b29b70"))
 roof.draw_string(ThemeDB.fallback_font,door_position+Vector2(-46,-26),data.type.to_upper(),HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color("ffe3b0"))

func merge_walls():
 var merged=[]
 for rect in walls:
  if rect in dividers:merged.append(rect);continue
  var r=rect
  var again=true
  while again:
   again=false
   for i in range(merged.size()):
    var other=merged[i]
    if other in dividers:continue
    var horizontal=is_equal_approx(r.position.y,other.position.y) and is_equal_approx(r.size.y,other.size.y) and (is_equal_approx(r.end.x,other.position.x) or is_equal_approx(other.end.x,r.position.x))
    var vertical=is_equal_approx(r.position.x,other.position.x) and is_equal_approx(r.size.x,other.size.x) and (is_equal_approx(r.end.y,other.position.y) or is_equal_approx(other.end.y,r.position.y))
    if horizontal or vertical:r=r.merge(other);merged.remove_at(i);again=true;break
  merged.append(r)
 walls=merged

func remove_solid(rect:Rect2):
 for child in get_children():
  if child.get_meta("solid_rect",Rect2())==rect:
   if child is StaticBody2D:child.collision_layer=0
   child.queue_free()
 queue_redraw()

func draw_floor(rect:Rect2):
 var name="floor_workshop" if data.type in ["workshop","barn"] else "floor_stone" if data.type=="shop" else "floor_wood"
 var tex=game.assets.get_texture(name)
 if tex:draw_texture_rect_region(tex,rect,rect,Color.WHITE,false,false)
func draw_wall(rect:Rect2):
 var tex=game.assets.get_texture("wall_wood")
 draw_rect(rect.grow(1),Color("26382f"))
 if tex:draw_texture_rect_region(tex,rect,Rect2(rect.position,rect.size),Color.WHITE,false,false)
 draw_rect(rect,Color("bd9969"),false,1)

func draw_window(p:Vector2,angle:float):
 var tex=game.assets.get_texture("window_lamp")
 if not tex:return
 draw_set_transform(p,angle)
 draw_texture_rect(tex,Rect2(-17,-17,34,34),false)
 draw_set_transform(Vector2.ZERO)
