extends Node2D
var game
var obstacles=[]
var decoration=[]
var puddles=[]
var grain=[]
var rng=RandomNumberGenerator.new()
var textures={}
const WIDTH=1080
const HEIGHT=2480
func setup(g):
 game=g
 rng.seed=4871
 for n in ["logs","shed","tree","crate","ground"]:
  if ResourceLoader.exists("res://assets/"+n+".png"): textures[n]=load("res://assets/"+n+".png")
 add_block(Rect2(-40,-40,1160,40),"wall")
 add_block(Rect2(-40,0,40,HEIGHT),"wall")
 add_block(Rect2(WIDTH,0,40,HEIGHT),"wall")
 add_block(Rect2(-40,HEIGHT,1160,40),"wall")
 # Separate yards with passages, never an empty square arena.
 for y in [820,1580]:
  add_block(Rect2(0,y,405,26),"fence")
  add_block(Rect2(655,y,425,26),"fence")
 for r in [Rect2(110,1860,210,260),Rect2(790,1840,190,300),Rect2(70,1030,220,235),Rect2(785,1100,220,250),Rect2(90,220,235,240),Rect2(800,220,210,260)]: add_block(r,"shed")
 for r in [Rect2(405,1940,165,65),Rect2(610,1740,160,65),Rect2(345,1360,165,65),Rect2(570,1130,165,65),Rect2(380,535,155,65),Rect2(620,350,155,65)]: add_block(r,"logs")
 for p in [Vector2(355,2190),Vector2(730,2160),Vector2(370,960),Vector2(720,740),Vector2(350,310)]: add_block(Rect2(p,Vector2(58,58)),"crate")
 for p in [Vector2(320,2310),Vector2(755,2350),Vector2(320,1730),Vector2(745,1510),Vector2(320,880),Vector2(740,870),Vector2(320,160),Vector2(760,110)]: add_block(Rect2(p,Vector2(45,45)),"tree")
 for i in range(68):
  var p=Vector2(rng.randf_range(20,1060),rng.randf_range(30,2450))
  if p.x<85 or p.x>1010: decoration.append({"p":p,"size":rng.randf_range(95,160)})
 for i in range(65): puddles.append(Rect2(rng.randf_range(70,970),rng.randf_range(80,2400),rng.randf_range(20,90),rng.randf_range(7,23)))
 for i in range(1800): grain.append(Vector2(rng.randf_range(0,1080),rng.randf_range(0,2480)))
 queue_redraw()

func add_block(rect:Rect2,type:String):
 obstacles.append({"rect":rect,"type":type})
 var body=StaticBody2D.new()
 body.position=rect.get_center()
 body.collision_layer=1
 body.collision_mask=0
 var collider=CollisionShape2D.new()
 var shape=RectangleShape2D.new()
 shape.size=rect.size
 collider.shape=shape
 body.add_child(collider)
 add_child(body)

func blocked(p:Vector2,padding=22.0)->bool:
 for ob in obstacles:
  if ob.rect.grow(padding).has_point(p): return true
 return false

func _draw():
 draw_rect(Rect2(0,0,WIDTH,HEIGHT),Color("172a2b"))
 if textures.has("ground"):
  for x in range(0,WIDTH,256):
   for y in range(0,HEIGHT,256): draw_texture_rect(textures.ground,Rect2(x,y,256,256),false,Color(0.7,0.9,0.88))
 draw_rect(Rect2(335,0,430,HEIGHT),Color(0.17,0.22,0.21,0.45))
 for p in grain:
  draw_line(p,p+Vector2(3,1),Color("35413b") if int(p.y)%2==0 else Color("203737"),1)
 for r in puddles:
  draw_style_box(game.puddle_style,r)
  draw_line(r.position+Vector2(4,3),r.position+Vector2(r.size.x*0.65,3),Color(0.3,0.55,0.57,0.22),1)
 for y in [820,1580]:
  for i in range(5): draw_line(Vector2(430+i*42,y-17),Vector2(450+i*42,y+37),Color("8a7548"),6)
 for ob in obstacles:
  var r=ob.rect
  var type=ob.type
  draw_rect(Rect2(r.position+Vector2(10,13),r.size),Color(0,0,0,0.3))
  if textures.has(type):
   draw_texture_rect(textures[type],r.grow(38 if type=="tree" else 8),false)
  elif type=="fence":
   draw_rect(r,Color("5a5941"))
   for x in range(int(r.position.x),int(r.end.x),15): draw_line(Vector2(x,r.position.y-3),Vector2(x,r.end.y+3),Color("9b8660"),5)
  else: draw_rect(r,Color("122124"))
  if type=="shed":
   var lamp=r.position+Vector2(r.size.x*0.5,r.size.y+8)
   for k in range(7,0,-1): draw_circle(lamp,k*13,Color(1,0.63,0.25,0.012))
   draw_circle(lamp,4,Color("ffe4a2"))
 for d in decoration:
  if textures.has("tree"): draw_texture_rect(textures.tree,Rect2(d.p-Vector2.ONE*d.size/2,Vector2.ONE*d.size),false)
 draw_rect(Rect2(435,65,210,85),Color("263e39"))
 draw_rect(Rect2(435,65,210,85),Color("65c5a8"),false,3)
 draw_string(ThemeDB.fallback_font,Vector2(475,115),"EXIT",HORIZONTAL_ALIGNMENT_LEFT,-1,24,Color("a8e6c4"))
