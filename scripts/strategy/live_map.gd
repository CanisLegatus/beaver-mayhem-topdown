extends Control
const Signals=preload("res://scripts/strategy/map_signals.gd")
const MAP_SIZE=450.0
const MAP_SCALE=MAP_SIZE/12800.0
var game
var selected=""
var choose:Callable
var animation_time=0.0
var refresh_clock=0.0
var battle_signals={}
var support_routes=[]
func setup(g,callback):
 game=g;choose=callback;custom_minimum_size=Vector2.ONE*MAP_SIZE;mouse_filter=Control.MOUSE_FILTER_STOP
func _process(dt):
 animation_time+=dt;refresh_clock-=dt
 if refresh_clock<=0:refresh_signals();refresh_clock=.2
 queue_redraw()
func refresh_signals():
 battle_signals.clear()
 var s=game.strategy.state
 for t in s.territories.values():
  if t.id=="frontier":continue
  var info=Signals.battle_info(s,t,game.player.position)
  if not info.is_empty():battle_signals[t.id]=info
 support_routes=Signals.reinforcement_routes(s)
func _gui_input(event):
 if (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed) or (event is InputEventScreenTouch and event.pressed):
  var p=event.position/MAP_SCALE;var id=game.strategy.state.key(Vector2i(p/800))
  selected=id;choose.call(id);accept_event()
func _draw():
 var s=game.strategy.state;var scale_value=MAP_SCALE
 draw_rect(Rect2(Vector2.ZERO,Vector2.ONE*MAP_SIZE),Color("163237"))
 for cell in game.level.model.chunks:
  var color=game.level.model.BIOMES[game.level.model.chunks[cell].biome].color
  draw_rect(Rect2(Vector2(cell)*28.125,Vector2(28.125,28.125)),color)
 for t in s.territories.values():
  if t.id=="frontier":continue
  var rect=Rect2(t.bounds.position*scale_value,t.bounds.size*scale_value)
  draw_rect(rect,s.COLORS[t.owner]*Color(1,1,1,.48));draw_rect(rect,Color("c3d5bc"),false,1)
  var combat=battle_signals.has(t.id)
  if combat:
   draw_rect(rect,Color(1,.07,.04,.38+sin(animation_time*5)*.12));draw_rect(rect,Color("ff6b52"),false,3)
   var timer=battle_signals[t.id].deadline
   if is_finite(timer):
    var clock="%s %d:%02d"%[battle_signals[t.id].timer_label,int(ceilf(timer))/60,int(ceilf(timer))%60]
    draw_string(ThemeDB.fallback_font,rect.position+Vector2(5,28),clock,HORIZONTAL_ALIGNMENT_LEFT,74,10,Color.WHITE)
   draw_string(ThemeDB.fallback_font,rect.position+Vector2(5,13),t.district,HORIZONTAL_ALIGNMENT_LEFT,74,9,Color("fff2d5"))
  else:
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
 draw_support_routes()
 # Keep battle roles above roads and every live entity marker above the roles.
 for id in battle_signals:draw_battle_signal(s.territories[id],battle_signals[id])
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
 var civilians=game.level.model.civilians
 for b in civilians.service_posts.values():
  var center=civilians.door(b)*scale_value
  draw_rect(Rect2(center-Vector2(2.5,2.5),Vector2(5,5)),Color("f0bd76"),false,1)
 for person in game.level.model.investigation.people.values():
  if not person.alive:continue
  var center=person.position*scale_value
  if person.get("service","")=="":
   draw_circle(center,1.5,Color("dfb9f0"));continue
  var open=civilians.available(person,s)
  draw_colored_polygon(PackedVector2Array([center+Vector2(0,-4),center+Vector2(4,0),center+Vector2(0,4),center+Vector2(-4,0)]),Color("85f1b4") if open else Color("e9a459"))
 for paper in game.level.model.investigation.clues.values():
  if not paper.found:draw_rect(Rect2(paper.position*scale_value-Vector2(1,1),Vector2(2,2)),Color("f4eacd"))
 for leader in s.leaders.records.values():
  if leader.alive:
   draw_circle(leader.position*scale_value,4,s.COLORS[leader.faction]);draw_arc(leader.position*scale_value,6,0,TAU,12,Color.WHITE,1)
 draw_circle(s.target.position*scale_value,4,Color("ffd249"))
 var p=game.player.position*scale_value
 draw_circle(p,5,Color("81e5ff"));draw_line(p,p+game.player.aim*11,Color.WHITE,2)
 draw_rect(Rect2(398,4,48,19),Color("17282a"))
 draw_string(ThemeDB.fallback_font,Vector2(404,18),civilians.clock_text(s.time),HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("ffe09c"))

func draw_support_routes():
 var pulse=.5+.5*sin(animation_time*4)
 var origins={}
 for route in support_routes:
  var full=PackedVector2Array();var tail=PackedVector2Array()
  for point in route.points:full.append(point*MAP_SCALE)
  for point in route.remaining:tail.append(point*MAP_SCALE)
  draw_polyline(full,Color(.1,.9,.35,.2+pulse*.2),2,true)
  draw_polyline(tail,Color(.15,1,.4,.5+pulse*.4),2.5,true)
  # Moving chevrons follow the actual remaining road toward disembarkation.
  var traveled=0.0
  for i in range(tail.size()-1):
   var delta=tail[i+1]-tail[i];var distance=delta.length()
   if distance<.01:continue
   var direction=delta/distance;var offset=fposmod(animation_time*22-traveled,24)
   while offset<distance:
    var point=tail[i]+direction*offset;var wing=direction.orthogonal()*2.5
    draw_polyline(PackedVector2Array([point-direction*4+wing,point,point-direction*4-wing]),Color("c5ffd1"),1.2,true);offset+=24
   traveled+=distance
  if not origins.has(route.source):
   origins[route.source]=true;var p=route.source_position*MAP_SCALE
   var province=game.strategy.state.territories[route.source]
   draw_rect(Rect2(province.bounds.position*MAP_SCALE,province.bounds.size*MAP_SCALE).grow(-2),Color(.2,1,.4,.35+pulse*.5),false,1.5)
   draw_circle(p,3,Color("a6ffb8"));draw_arc(p,5+pulse*3,0,TAU,24,Color(.2,1,.4,.8-pulse*.4),1.3,true)

func draw_battle_signal(territory,info):
 var center=territory.bounds.position*MAP_SCALE+Vector2(42,46)
 draw_style_box(game.view.hud.chrome(Color(.025,.04,.05,.92),Color("713f3d"),5),Rect2(center-Vector2(37,15),Vector2(74,30)))
 var side=Vector2(info.attackers[0].side)
 # Compress the north/south separation to keep names/deadlines/troop totals visible.
 var offset=Vector2(side.x*23,side.y*7)
 var sword=center+offset;var shield=center-offset
 if absf(offset.x)<12:sword.x-=9;shield.x+=9
 var direction=(shield-sword).normalized()
 var cycle=fposmod(animation_time*1.25+float(territory.zone.x+territory.zone.y)*.13,1)
 var strike=sin(clampf((cycle-.18)/.45,0,1)*PI)
 sword+=direction*strike*5
 var attacker=info.attackers[0].faction
 var colors=game.strategy.state.COLORS
 draw_circle(sword,10,Color(colors.get(attacker,Color("edbf5b")),.28))
 draw_set_transform(sword,direction.angle()+lerpf(-.7,.35,strike))
 draw_colored_polygon(PackedVector2Array([Vector2(-4,-2),Vector2(7,-2),Vector2(11,0),Vector2(7,2),Vector2(-4,2)]),Color("ecf4ff"))
 draw_line(Vector2(-4,-5),Vector2(-4,5),Color("ffc94e"),2,true);draw_line(Vector2(-7,0),Vector2(-4,0),Color("a67839"),3,true)
 draw_set_transform(Vector2.ZERO)
 var shape=PackedVector2Array([shield+Vector2(-6,-6),shield+Vector2(6,-6),shield+Vector2(5,2),shield+Vector2(0,7),shield+Vector2(-5,2),shield+Vector2(-6,-6)])
 draw_colored_polygon(shape,colors.get(info.defender,Color("8aa0b3")).darkened(.4));draw_polyline(shape,Color("ffe3a0"),1.5,true)
 draw_line(shield+Vector2(0,-4),shield+Vector2(0,4),Color("fff0c5"),1.2,true)
 if strike>.88:
  var contact=shield-direction*8
  for angle in [-.7,0,.7]:draw_line(contact,contact-direction.rotated(angle)*4,Color("ffdc72"),1.3,true)
