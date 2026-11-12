extends Node2D
var game
var data={}
var walls=[]
var furniture=[]
var roof:Node2D
var roof_alpha=1.0
var reveal=false
var textures={}
func setup(g,info):
 game=g;data=info;position=data.rect.position
 for type in ["shed","bed","table","bar","wardrobe","chair","stove"]:
  if ResourceLoader.exists("res://assets/"+type+".png"):textures[type]=game.assets.get_texture(type)
 var size=data.rect.size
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
 for rect in walls:add_solid(rect,true)
 for item in furniture:add_solid(item.rect,false)
 roof=Node2D.new();roof.z_index=3500;add_child(roof);roof.draw.connect(draw_roof)
func add_solid(rect:Rect2,shadow:bool):
 var body=StaticBody2D.new();body.position=rect.get_center();body.collision_layer=1;body.collision_mask=0
 var collision=CollisionShape2D.new();var shape=RectangleShape2D.new();shape.size=rect.size;collision.shape=shape;body.add_child(collision);add_child(body)
 if shadow:
  var occ=LightOccluder2D.new();var polygon=OccluderPolygon2D.new()
  polygon.polygon=PackedVector2Array([rect.position,Vector2(rect.end.x,rect.position.y),rect.end,Vector2(rect.position.x,rect.end.y)])
  occ.occluder=polygon;add_child(occ)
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
 if rect.grow(40).has_point(game.player.position) or distance<185:reveal=true
 elif distance>230:reveal=false
 roof_alpha=move_toward(roof_alpha,0.0 if reveal else 1.0,dt*3.2)
 roof.modulate.a=roof_alpha
func _draw():
 draw_rect(Rect2(Vector2.ZERO,data.rect.size),Color("705b42"))
 for y in range(12,290,17):draw_line(Vector2(12,y),Vector2(228,y),Color("4b4032"),2)
 for f in furniture:
  if textures.has(f.type):draw_texture_rect(textures[f.type],f.rect.grow(4),false)
  else:draw_style_box(game.log_style,f.rect)
 for rect in walls:
  draw_rect(rect,Color("b69b6b"));draw_rect(rect.grow(-3),Color("5c4c37"))
 draw_rect(Rect2(230,90,10,37),Color("edc780"))
 draw_line(Vector2(80,282),Vector2(160,282),Color("e5c58b"),3)
func draw_roof():
 if textures.has("shed"):roof.draw_texture_rect(textures.shed,Rect2(-10,-10,260,310),false,Color("a3b9b1") if data.type=="tavern" else Color.WHITE)
 roof.draw_string(ThemeDB.fallback_font,Vector2(48,165),data.type.to_upper(),HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color("f2cd91"))
