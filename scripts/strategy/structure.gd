extends Node2D
var runtime
var territory_id=""
var cell=Vector2i.ZERO
var colliders=[]
func setup(r,id):
 runtime=r;territory_id=id;cell=r.state.territories[id].cell;z_index=15
 # Use the existing free road corridor's edge, never overwrite a house or evidence.
 position=r.state.territories[id].site
func _process(_dt):
 var t=runtime.state.territories[territory_id]
 var fort=t.buildings.get("fort",{})
 var active=fort.get("hp",0)>0
 if active and colliders.is_empty():
  for offset in [Vector2(-70,0),Vector2(70,0)]:
   var p=global_position+offset
   if runtime.game.level.blocked(p,16):continue
   var body=StaticBody2D.new();body.position=offset;body.collision_layer=1;body.set_meta("field_object",self)
   var c=CollisionShape2D.new();var shape=RectangleShape2D.new();shape.size=Vector2(20,65);c.shape=shape;body.add_child(c);add_child(body);colliders.append(body)
  runtime.game.level.nav_revision+=1
 elif not active and not colliders.is_empty():
  for b in colliders:b.queue_free()
  colliders.clear();runtime.game.level.nav_revision+=1
func damage(amount):
 var t=runtime.state.territories[territory_id]
 if t.buildings.has("fort"):t.buildings.fort.hp=maxf(0,t.buildings.fort.hp-amount)
 queue_redraw()
func _draw():
 var t=runtime.state.territories[territory_id];var i=0
 for kind in t.buildings:
  var b=t.buildings[kind];var p=Vector2((i%2)*64-32,(i/2)*52)
  var tint=Color.WHITE if b.hp>0 else Color(.3,.3,.3,.65)
  if kind=="fort":
   var timber=runtime.game.assets.get_texture("logs")
   for x in [-70,70]:
    for y in [-22,0,22]:
     if timber:draw_texture_rect(timber,Rect2(Vector2(x-23,y-20),Vector2(46,40)),false,tint)
    draw_line(Vector2(x,-32),Vector2(x,-58),Color("edcf96"),3)
    draw_colored_polygon(PackedVector2Array([Vector2(x,-58),Vector2(x+20,-53),Vector2(x,-46)]),runtime.State.COLORS[t.owner])
   draw_rect(Rect2(-46,-55,92,5),Color("49372e"))
   draw_rect(Rect2(-46,-55,92*b.hp/100.0,5),Color("b5cc88"))
  else:
   var art={"barracks":"timber","workshop":"workbench","resource":"sawmill_machine","technology":"turret_base"}.get(kind,"logs")
   var tex=runtime.game.assets.get_texture(art)
   if tex:draw_texture_rect(tex,Rect2(p-Vector2(26,26),Vector2(52,52)),false,tint)
  draw_string(ThemeDB.fallback_font,p+Vector2(-30,72+i*14),kind+" "+str(b.level),HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("ead5a0"));i+=1

func navigation_rects()->Array:
 var result=[]
 for body in colliders:
  if is_instance_valid(body) and not body.is_queued_for_deletion():result.append(Rect2(body.global_position-Vector2(10,32.5),Vector2(20,65)))
 return result

func record_attacker(allegiance):
 if allegiance=="player":runtime.state.aggression(runtime.state.territories[territory_id].owner)
