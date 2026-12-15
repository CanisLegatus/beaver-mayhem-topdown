extends Node2D
var runtime
var territory_id=""
var cell=Vector2i.ZERO
var colliders=[]
var segments={}
var last_faction=""
func setup(r,id):
 runtime=r;territory_id=id;cell=r.state.territories[id].cell;position=r.state.territories[id].site;z_index=15
func board_rect(i):return Rect2(Vector2(-80 if i<3 else 60,(i%3)*23-34),Vector2(20,22))
func _process(_dt):
 var t=runtime.state.territories[territory_id]
 if not t.buildings.has("fort"):queue_redraw();return
 var fort=t.buildings.fort;var maximum=25.0*fort.level
 if not fort.has("segments"):fort.segments=[maximum,maximum,maximum,maximum,maximum,maximum]
 var current=0.0
 for hp in fort.segments:current+=hp
 var desired=fort.hp/100.0*maximum*6
 if desired<current-.1 and current>0:
  for i in range(6):fort.segments[i]*=desired/current
 for i in range(6):
  if fort.segments[i]>0 and not segments.has(i):
   var body=preload("res://scripts/strategy/fort_segment.gd").new();body.setup(self,i,board_rect(i));add_child(body);segments[i]=body;colliders.append(body);runtime.game.level.nav_revision+=1
  elif fort.segments[i]<=0 and segments.has(i):
   colliders.erase(segments[i]);segments[i].queue_free();segments.erase(i);runtime.game.level.nav_revision+=1
 queue_redraw()
func damage(amount):
 var fort=runtime.state.territories[territory_id].buildings.get("fort",{})
 if fort.is_empty():return
 for i in range(fort.get("segments",[]).size()):
  if fort.segments[i]>0:damage_segment(i,amount);return
func damage_segment(i,amount):
 var t=runtime.state.territories[territory_id];var fort=t.buildings.fort
 fort.segments[i]=maxf(0,fort.segments[i]-amount)
 var sum=0.0
 for hp in fort.segments:sum+=hp
 fort.hp=sum/(25.0*fort.level*6)*100.0
 if fort.hp<=0:
  runtime.state.event("Fort breached at "+runtime.state.place(territory_id))
  if last_faction=="player":runtime.state.sabotage(territory_id)
func navigation_rects()->Array:
 var result=[]
 for i in segments:
  if is_instance_valid(segments[i]) and not segments[i].is_queued_for_deletion():result.append(Rect2(position+board_rect(i).position,board_rect(i).size))
 return result
func record_attacker(f):
 last_faction=f
 if f=="player" and not runtime.game.record_civic_offense(self,territory_id,"damage"):
  runtime.state.aggression(runtime.state.territories[territory_id].owner)
func _draw():
 var t=runtime.state.territories[territory_id];var appearance=runtime.state.styles.at(position);var logs=runtime.game.assets.get_texture("ground_spacex" if appearance=="spacex" else "logs");var fort=t.buildings.get("fort",{})
 if not fort.is_empty():
  for i in range(6):
   var hp=fort.get("segments",[25,25,25,25,25,25])[i];var color=Color.WHITE if hp>0 else Color(.3,.25,.2,.4)
   if logs:draw_texture_rect(logs,board_rect(i).grow(6),false,color)
   if hp>0 and hp<12:draw_line(board_rect(i).position,board_rect(i).end,Color("2b201b"),3)
  draw_rect(Rect2(-70,-48,140,4),Color("523a2b"));draw_rect(Rect2(-70,-48,140*fort.hp/100.0,4),runtime.State.COLORS[t.owner])
 var index=0
 for kind in t.buildings:
  if kind=="fort":continue
  var image={"barracks":"timber","workshop":"workbench","resource":"sawmill_machine","technology":"turret_base"}.get(kind,"logs")
  if appearance=="spacex":image="tech_campus_"+str(index%4)
  elif appearance=="beaver":image="decor_beaver_"+str(index%4)
  var texture=runtime.game.assets.get_texture(image);var point=Vector2(-30+index*58,35)
  if texture:draw_texture_rect(texture,Rect2(point,Vector2(48,48)),false)
  draw_string(ThemeDB.fallback_font,point+Vector2(0,62),kind+" "+str(t.buildings[kind].level),HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("efd7a1"));index+=1
