extends Control
var game
var selected=""
var choose:Callable
func setup(g,callback):
 game=g;choose=callback;custom_minimum_size=Vector2(450,450);mouse_filter=Control.MOUSE_FILTER_STOP
func _process(_dt):queue_redraw()
func _gui_input(event):
 if (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed) or (event is InputEventScreenTouch and event.pressed):
  var p=event.position/450.0*12800;var id=game.strategy.state.key(Vector2i(p/800))
  selected=id;choose.call(id);accept_event()
func _draw():
 var s=game.strategy.state;var scale_value=450.0/12800.0
 draw_rect(Rect2(0,0,450,450),Color("163237"))
 for cell in game.level.model.chunks:
  var color=game.level.model.BIOMES[game.level.model.chunks[cell].biome].color
  draw_rect(Rect2(Vector2(cell)*28.125,Vector2(28.125,28.125)),color)
 for t in s.territories.values():
  if t.id=="frontier":continue
  var rect=Rect2(t.bounds.position*scale_value,t.bounds.size*scale_value)
  draw_rect(rect,s.COLORS[t.owner]*Color(1,1,1,.48));draw_rect(rect,Color("c3d5bc"),false,1)
  var combat=t.status=="Contested";var timer=maxf(0,s.capture_duration-t.capture) if combat else INF
  for o in s.operations.values():
   if o.target==t.id and o.status=="Assaulting":combat=true;timer=minf(timer,maxf(0,o.remaining))
  if t.has("attack_started") and not t.get("reserves_sent",false):timer=minf(timer,maxf(0,30-(s.time-t.attack_started)))
  if t.capture>0:combat=true;timer=minf(timer,maxf(0,s.capture_duration-t.capture))
  if combat:
   draw_rect(rect,Color(1,.07,.04,.38+sin(s.time*5)*.12));draw_rect(rect,Color("ff6b52"),false,3)
   var clock="%02d:%02d"%[int(timer)/60,int(timer)%60]
   draw_string(ThemeDB.fallback_font,rect.position+Vector2(5,52),clock,HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color.WHITE)
  var lines=t.district.split(" ")
  for i in range(mini(2,lines.size())):draw_string(ThemeDB.fallback_font,rect.position+Vector2(5,15+i*13),lines[i],HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("fff2d5"))
  var base=t.base.terminal*scale_value
  draw_rect(Rect2(base-Vector2(3,3),Vector2(6,6)),Color("ffe09c"))
  draw_string(ThemeDB.fallback_font,rect.position+Vector2(5,82),"%d/%d · %d troops"%[t.zone.x+1,t.zone.y+1,s.troop_count(t.id)],HORIZONTAL_ALIGNMENT_LEFT,-1,10,Color.WHITE)
  if t.id==selected:draw_rect(rect,Color.WHITE,false,3)
 var roads=s.logistics
 for id in roads.points:
  for other in roads.links.get(id,[]):
   if int(other)>int(id):draw_line(roads.points[id]*scale_value,roads.points[other]*scale_value,Color(.9,.8,.6,.3),1)
 for t in s.territories.values():
  for r in t.militia:
   var p=r.get("position",t.control)
   if p.is_finite():draw_circle(p*scale_value,1.7,s.COLORS[t.owner])
 for o in s.operations.values():
  if o.status in ["Preparing","Traveling","Assaulting"]:draw_circle(o.position*scale_value,3,s.COLORS[o.faction])
 for d in s.deliveries.values():
  if d.status=="Traveling":draw_rect(Rect2(d.position*scale_value-Vector2(2,2),Vector2(4,4)),Color("80efd7"))
 for v in s.fleet.vehicles.values():
  if v.status=="Destroyed":continue
  var p=v.position*scale_value;var color=s.COLORS[v.faction]
  if v.role=="supply":draw_rect(Rect2(p-Vector2(3,2),Vector2(6,4)),color)
  else:draw_circle(p,2.5,color)
  if v.status in ["Traveling","Returning","Loading"]:
   var previous=p
   for index in range(v.index,v.route.size()):
    var next=Vector2(v.route[index])*scale_value;draw_line(previous,next,Color(color,.55),1);previous=next
 for t in s.territories.values():
  if t.id=="frontier":continue
  draw_rect(Rect2(t.base.parking.position*scale_value,t.base.parking.size*scale_value),Color("b6c995"),false,1)
  var text=s.battles.summary(t.id)
  if text!="":draw_string(ThemeDB.fallback_font,t.bounds.position*scale_value+Vector2(4,67),text.get_slice("\n",0),HORIZONTAL_ALIGNMENT_LEFT,80,8,Color.WHITE)
 for person in game.level.model.investigation.people.values():
  if person.alive:draw_circle(person.position*scale_value,1.5,Color("dfb9f0"))
 for paper in game.level.model.investigation.clues.values():
  if not paper.found:draw_rect(Rect2(paper.position*scale_value-Vector2(1,1),Vector2(2,2)),Color("f4eacd"))
 for leader in s.leaders.records.values():
  if leader.alive:
   draw_circle(leader.position*scale_value,4,s.COLORS[leader.faction]);draw_arc(leader.position*scale_value,6,0,TAU,12,Color.WHITE,1)
 draw_circle(s.target.position*scale_value,4,Color("ffd249"))
 var p=game.player.position*scale_value
 draw_circle(p,5,Color("81e5ff"));draw_line(p,p+game.player.aim*11,Color.WHITE,2)
