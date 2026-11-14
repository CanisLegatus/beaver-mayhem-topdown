extends Node2D
var runtime
var territory_id=""
var cell=Vector2i.ZERO
var walls=[]
func setup(r,id):
 runtime=r;territory_id=id;var t=r.state.territories[id];cell=t.cell;position=t.base.rect.position;z_index=25
 # Real three-sided interior, a wide south doorway and a solid computer desk.
 for rect in [Rect2(0,0,180,8),Rect2(0,0,8,90),Rect2(172,0,8,90),Rect2(0,82,55,8),Rect2(125,82,55,8),Rect2(73,20,34,14)]:
  var body=StaticBody2D.new();body.position=rect.get_center();body.collision_layer=1;body.collision_mask=0;body.set_meta("field_object",self)
  var shape=CollisionShape2D.new();var box=RectangleShape2D.new();box.size=rect.size;shape.shape=box;body.add_child(shape);add_child(body);walls.append(rect)
func _process(_dt):queue_redraw()
func terminal_position()->Vector2:return global_position+Vector2(90,54)
func navigation_rects()->Array:
 var result=[]
 for wall in walls:result.append(Rect2(position+wall.position,wall.size))
 return result
func record_attacker(f):
 if f=="player":runtime.state.aggression(runtime.state.territories[territory_id].owner)
func damage(amount):
 var t=runtime.state.territories[territory_id];t.base_hp=maxf(0,t.base_hp-amount)
 if t.base_hp<=0:t.sabotaged_until=maxf(t.sabotaged_until,runtime.state.time+300)
func _draw():
 var t=runtime.state.territories[territory_id];var color=runtime.State.COLORS[t.owner]
 var appearance=runtime.state.styles.at(position+Vector2(90,45));var ground=runtime.game.assets.get_texture("ground_"+appearance)
 var parking=Rect2(t.base.parking.position-position,t.base.parking.size)
 if ground:draw_texture_rect(ground,parking,true)
 else:draw_rect(parking,Color("4a4c40"))
 draw_rect(parking,Color("abac85"),false,3)
 var drive=Rect2(t.base.driveway.position-position,t.base.driveway.size)
 draw_rect(drive,Color("68614a"))
 for slot in t.base.slots:
  var p=slot-position
  draw_rect(Rect2(p-Vector2(39,95),Vector2(78,190)),Color("c5bc8a"),false,2)
 draw_string(ThemeDB.fallback_font,parking.position+Vector2(8,18),"FLEET",HORIZONTAL_ALIGNMENT_LEFT,-1,14,color)
 if ground:draw_texture_rect(ground,Rect2(0,0,180,90),true)
 draw_rect(Rect2(8,8,164,74),Color("716247").darkened(.3 if t.base_hp>0 else .65))
 var logs=runtime.game.assets.get_texture("ground_spacex" if appearance=="spacex" else "logs")
 for wall in walls:
  if wall.size.x<40 and wall.size.y<20:continue
  if logs:draw_texture_rect(logs,wall.grow(4),false,Color(.8,.8,.8))
  else:draw_rect(wall,Color("9a7f54"))
 draw_rect(Rect2(73,20,34,14),Color("273c40"));draw_rect(Rect2(78,10,24,17),Color("0c1820"));draw_rect(Rect2(81,13,18,10),Color("65dfc0") if t.base_hp>0 else Color("994334"))
 draw_line(Vector2(155,0),Vector2(155,-43),Color("edd9a1"),3)
 draw_colored_polygon(PackedVector2Array([Vector2(155,-43),Vector2(185,-35),Vector2(155,-23)]),color)
 draw_string(ThemeDB.fallback_font,Vector2(4,-9),"HQ  "+t.district,HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("f5d8a4"))
 draw_rect(Rect2(0,97,180,4),Color("482e28"));draw_rect(Rect2(0,97,180*t.base_hp/400.0,4),color)
 if runtime.game.player.position.distance_to(terminal_position())<110:draw_string(ThemeDB.fallback_font,Vector2(25,127),"E / COMPUTER",HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("8df1d9"))
