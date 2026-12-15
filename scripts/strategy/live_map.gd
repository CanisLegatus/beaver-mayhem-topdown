extends Control
const Symbols=preload("res://scripts/strategy/atlas_symbols.gd")
const Signals=preload("res://scripts/strategy/map_signals.gd")
const MAP_SIZE=450.0
var MAP_SCALE=MAP_SIZE/12800.0
var zoom=1.0
var offset=Vector2.ZERO
var fingers={}
var tap_origin=Vector2.ZERO
var moved=false
var mouse_down=false
var background:Node2D
var biome_texture:ImageTexture
var road_lines=PackedVector2Array()
var river_line=PackedVector2Array()
var game
var selected=""
var choose:Callable
var animation_time=0.0
var refresh_clock=0.0
var battle_signals={}
var support_routes=[]
func setup(g,callback):
 game=g;choose=callback;custom_minimum_size=Vector2.ONE*MAP_SIZE;mouse_filter=Control.MOUSE_FILTER_STOP
 clip_contents=true
 MAP_SCALE=MAP_SIZE/game.level.model.world_size()
 background=Node2D.new();background.show_behind_parent=true;add_child(background)
 prepare_background()
 background.draw.connect(draw_background)
func _process(dt):
 animation_time+=dt;refresh_clock-=dt
 if refresh_clock<=0:
  refresh_signals();refresh_clock=.1
  queue_redraw()
func refresh_signals():
 battle_signals.clear()
 var s=game.strategy.state
 for t in s.territories.values():
  if t.id=="frontier":continue
  var info=Signals.battle_info(s,t,game.player.position)
  if not info.is_empty():battle_signals[t.id]=info
 support_routes=Signals.reinforcement_routes(s)
func recenter():
 if zoom<2.0:zoom=2.0
 offset=Vector2.ONE*MAP_SIZE*.5-game.player.position*MAP_SCALE*zoom
 apply_view()
func apply_view():
 var min_offset=Vector2.ONE*MAP_SIZE*(1.0-zoom)
 offset=offset.clamp(min_offset,Vector2.ZERO)
 background.position=offset;background.scale=Vector2.ONE*zoom
 queue_redraw()
func zoom_at(anchor:Vector2,delta:float):
 var next=clampf(zoom*delta,1.0,6.0)
 offset=anchor-(anchor-offset)*(next/zoom);zoom=next
 apply_view()
func select_at(pos:Vector2):
 var p=(pos-offset)/(MAP_SCALE*zoom)
 var id=game.strategy.state.key(Vector2i(p/800))
 selected=id;choose.call(id)
func _gui_input(event):
 if event is InputEventScreenTouch:
  if event.pressed:
   if fingers.is_empty():tap_origin=event.position;moved=false
   fingers[event.index]=event.position
   if fingers.size()>1:moved=true
  elif fingers.has(event.index):
   fingers.erase(event.index)
   if fingers.is_empty() and not moved and not event.canceled:select_at(event.position)
  accept_event()
 elif event is InputEventScreenDrag and fingers.has(event.index):
  var prior=fingers[event.index]
  fingers[event.index]=event.position
  if fingers.size()==1:
   if event.position.distance_to(tap_origin)>8:moved=true
   if moved:offset+=event.position-prior;apply_view()
  elif fingers.size()==2:
   var keys=fingers.keys()
   var other=fingers[keys[1] if keys[0]==event.index else keys[0]]
   var old_center=(prior+other)*.5;var center=(event.position+other)*.5
   offset+=center-old_center
   zoom_at(center,event.position.distance_to(other)/maxf(1.0,prior.distance_to(other)))
  accept_event()
 elif event.device!=InputEvent.DEVICE_ID_EMULATION and event is InputEventMouseButton:
  if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
   zoom_at(event.position,1.2 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1.0/1.2)
  elif event.button_index==MOUSE_BUTTON_LEFT:
   mouse_down=event.pressed
   if mouse_down:tap_origin=event.position;moved=false
   elif not moved:select_at(event.position)
  accept_event()
 elif event.device!=InputEvent.DEVICE_ID_EMULATION and event is InputEventMouseMotion and mouse_down:
  if event.position.distance_to(tap_origin)>8:moved=true
  if moved:offset+=event.relative;apply_view()
  accept_event()
func prepare_background():
 var model=game.level.model
 var edge=int(MAP_SIZE)
 var image=Image.create_empty(edge,edge,false,Image.FORMAT_RGBA8)
 image.fill(Color("163237"))
 if model.generation>=3:
  for y in range(0,edge,3):
   for x in range(0,edge,3):
    var world=Vector2(x+1,y+1)/MAP_SCALE
    image.fill_rect(Rect2i(x,y,3,3),model.land_tint(world).darkened(.35))
 else:
  for cell in model.chunks:
   var origin=Vector2i((Vector2(cell)*800.0*MAP_SCALE).round())
   var finish=Vector2i((Vector2(cell+Vector2i.ONE)*800.0*MAP_SCALE).round())
   image.fill_rect(Rect2i(origin,finish-origin),model.BIOMES[model.chunks[cell].biome].color)
 biome_texture=ImageTexture.create_from_image(image)
 for point in model.river_points:river_line.append(point*MAP_SCALE)
 var roads=game.strategy.state.logistics
 for id in roads.points:
  for other in roads.links.get(id,[]):
   if int(other)<=int(id):continue
   road_lines.append(roads.points[id]*MAP_SCALE);road_lines.append(roads.points[other]*MAP_SCALE)

func draw_background():
 background.draw_texture(biome_texture,Vector2.ZERO)
 if river_line.size()>1:background.draw_polyline(river_line,Color("4a8397"),2.0)
 if not road_lines.is_empty():background.draw_multiline(road_lines,Color(.9,.8,.6,.45),.8)
func _draw():
 var s=game.strategy.state;var scale_value=MAP_SCALE*zoom
 draw_set_transform(offset)
 var visible_area=Rect2(-offset,Vector2.ONE*MAP_SIZE)
 draw_frontier(s,scale_value)
 for t in s.territories.values():
  if t.id=="frontier":continue
  var rect=Rect2(t.bounds.position*scale_value,t.bounds.size*scale_value)
  if not rect.intersects(visible_area):continue
  draw_rect(rect,s.COLORS[t.owner]*Color(1,1,1,.48));draw_rect(rect,Color("c3d5bc"),false,1)
  var combat=battle_signals.has(t.id)
  if combat:
   draw_rect(rect,Color(1,.07,.04,.38+sin(animation_time*5)*.12));draw_rect(rect,Symbols.BATTLE,false,2)
   if zoom<1.8 and game.level.model.generation!=1:Symbols.draw_mark(self,"battle",rect.get_center())
   var timer=battle_signals[t.id].deadline
   if is_finite(timer):
    var clock="%d:%02d"%[int(ceilf(timer))/60,int(ceilf(timer))%60]
    if zoom>=1.5 or game.level.model.generation==1:clock=battle_signals[t.id].timer_label+" "+clock
    draw_string(ThemeDB.fallback_font,rect.position+Vector2(5,28),clock,HORIZONTAL_ALIGNMENT_LEFT,74,10,Color.WHITE)
   draw_string(ThemeDB.fallback_font,rect.position+Vector2(5,13),t.district,HORIZONTAL_ALIGNMENT_LEFT,74,9,Color("fff2d5"))
  elif zoom>=1.5 or game.level.model.generation==1:
   var lines=t.district.split(" ")
   for i in range(mini(2,lines.size())):draw_string(ThemeDB.fallback_font,rect.position+Vector2(5,15+i*13),lines[i],HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("fff2d5"))
  var base=t.base.terminal*scale_value
  Symbols.draw_mark(self,"hq",base)
  if t.owner=="outcast":
   var crest=game.assets.get_texture("ui/outcast")
   if crest:draw_texture_rect(crest,Rect2(base+Vector2(5,-10),Vector2(21,21)),false)
  if zoom>=1.5 or game.level.model.generation==1:draw_string(ThemeDB.fallback_font,rect.position+Vector2(5,rect.size.y-5),"%d/%d · %d troops"%[t.zone.x+1,t.zone.y+1,s.troop_count(t.id)],HORIZONTAL_ALIGNMENT_LEFT,-1,10,Color.WHITE)
  if t.id==selected:draw_rect(rect,Color.WHITE,false,3)
 draw_support_routes(scale_value,visible_area)
 # Keep battle roles above roads and every live entity marker above the roles.
 if zoom>=1.8 or game.level.model.generation==1:
  for id in battle_signals:
   if visible_area.has_point(s.territories[id].bounds.get_center()*scale_value):draw_battle_signal(s.territories[id],battle_signals[id],scale_value)
 if zoom>=1.5 or game.level.model.generation==1:
  # Far rosters are strategic numbers rather than precise positions.
  for actor in game.strategy.soldiers.values():
   if not is_instance_valid(actor) or actor.dead:continue
   var point:Vector2=actor.position*scale_value
   if visible_area.has_point(point):draw_circle(point,1.7,s.COLORS.get(actor.faction,s.COLORS.neutral))
  for o in s.operations.values():
   if o.status in ["Preparing","Traveling","Assaulting"]:draw_circle(s.operation_position(o)*scale_value,3,s.COLORS[o.faction])
  for d in s.deliveries.values():
   if d.status=="Traveling":
    var delivery=s.fleet.vehicles.get(d.get("vehicle_id",""),{})
    Symbols.draw_mark(self,"supply",(d.position if delivery.is_empty() else s.fleet.peek_pose(delivery))*scale_value)
  for v in s.fleet.vehicles.values():
   if v.status=="Destroyed":continue
   var projected=s.fleet.peek_travel(v)
   var p=Vector2(projected.position)*scale_value;var color=s.COLORS[v.faction]
   if not visible_area.grow(30).has_point(p):continue
   if v.role=="supply":draw_rect(Rect2(p-Vector2(3,2),Vector2(6,4)),color)
   else:draw_circle(p,2.5,color)
   if v.status in ["Traveling","Returning","Loading"] and visible_area.grow(30).has_point(p):
    var previous=p
    for index in range(projected.index,v.route.size()):
     var next=Vector2(v.route[index])*scale_value;draw_line(previous,next,Color(color,.55),1);previous=next
  for t in s.territories.values():
   if t.id=="frontier":continue
   if not Rect2(t.bounds.position*scale_value,t.bounds.size*scale_value).intersects(visible_area):continue
   draw_rect(Rect2(t.base.parking.position*scale_value,t.base.parking.size*scale_value),Color("b6c995"),false,1)
   var text=s.battles.summary(t.id)
   if text!="":draw_string(ThemeDB.fallback_font,t.bounds.position*scale_value+Vector2(4,67),text.get_slice("\n",0),HORIZONTAL_ALIGNMENT_LEFT,80,8,Color.WHITE)
  var civilians=game.level.model.civilians
  for b in civilians.service_posts.values():
   var center=civilians.door(b)*scale_value
   if not visible_area.has_point(center):continue
   Symbols.draw_mark(self,"service",center)
  for id in game.strategy.physical_civilians:
   var person=game.level.model.investigation.people.get(id,{})
   if person.is_empty() or not person.alive or not visible_area.has_point(person.position*scale_value):continue
   var center=person.position*scale_value
   if person.get("service","")=="":
    Symbols.draw_mark(self,"resident",center);continue
   var open=civilians.available(person,s)
   Symbols.draw_mark(self,"open" if open else "closed",center)
  for paper in game.level.model.investigation.clues.values():
   if not paper.found:draw_rect(Rect2(paper.position*scale_value-Vector2(1,1),Vector2(2,2)),Color("f4eacd"))
  for leader in s.leaders.records.values():
   if leader.alive and leader.get("physical",false):
    var marker=game.strategy.live_position(leader)*scale_value
    draw_circle(marker,4,s.COLORS[leader.faction]);draw_arc(marker,6,0,TAU,12,Color.WHITE,1)
 var civic=game.level.model.get("civic_sites")
 if civic is Dictionary and zoom>=1.55:
  for district:Dictionary in civic.values():
   for site:Dictionary in district.values():
    var point:Vector2=Vector2(site.door)*scale_value
    if visible_area.has_point(point):Symbols.draw_mark(self,str(site.kind),point)
 for stop:Dictionary in game.transit_network.stops:
  var point:Vector2=Vector2(stop.position)*scale_value
  if not visible_area.has_point(point):continue
  var tint:=Color("#70dbef") if stop.mode=="metro" else Color("#ffcf72")
  draw_circle(point,4.2,Color("#172327"))
  draw_rect(Rect2(point-Vector2(2.5,2.5),Vector2(5,5)),tint,stop.mode=="metro",1.3)
 Symbols.draw_mark(self,"target",s.custody_position()*scale_value)
 if not game.level.home_site.is_empty():Symbols.draw_mark(self,"home",game.level.home_site.door*scale_value)
 var p=game.player.position*scale_value
 Symbols.draw_mark(self,"player",p);draw_line(p,p+game.player.aim*11,Color.WHITE,2)
 draw_set_transform(Vector2.ZERO)
 draw_rect(Rect2(398,4,48,19),Color("17282a"))
 draw_string(ThemeDB.fallback_font,Vector2(404,18),game.level.model.civilians.clock_text(s.time),HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("ffe09c"))

func draw_frontier(s,pixels:float):
 var model=game.level.model
 var edge=model.world_size()*pixels
 var start=model.province_offset*800.0*pixels
 var middle=model.province_count*2400.0*pixels
 var fringe=edge-start-middle
 var strips=[Rect2(0,edge-fringe,edge,fringe),Rect2(edge-fringe,start,fringe,middle)]
 if start>0:
  strips.append(Rect2(0,0,edge,fringe))
  strips.append(Rect2(0,start,fringe,middle))
 for strip in strips:
  draw_rect(strip,Color(s.COLORS.neutral,.22))
  if selected=="frontier":draw_rect(strip,Color("c9d2ca"),false,1)

func draw_support_routes(scale_value,visible_area):
 var pulse=.5+.5*sin(animation_time*4)
 var origins={}
 for route in support_routes:
  var full=PackedVector2Array();var tail=PackedVector2Array()
  for point in route.points:full.append(point*scale_value)
  for point in route.remaining:tail.append(point*scale_value)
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
    if visible_area.has_point(point):draw_polyline(PackedVector2Array([point-direction*4+wing,point,point-direction*4-wing]),Color("c5ffd1"),1.2,true)
    offset+=24
   traveled+=distance
  if not origins.has(route.source):
   origins[route.source]=true;var p=route.source_position*scale_value
   var province=game.strategy.state.territories[route.source]
   draw_rect(Rect2(province.bounds.position*scale_value,province.bounds.size*scale_value).grow(-2),Color(.2,1,.4,.35+pulse*.5),false,1.5)
   draw_circle(p,3,Color("a6ffb8"));draw_arc(p,5+pulse*3,0,TAU,24,Color(.2,1,.4,.8-pulse*.4),1.3,true)

func draw_battle_signal(territory,info,scale_value:float):
 var center=territory.bounds.get_center()*scale_value
 draw_style_box(game.view.hud.chrome(Color(.025,.04,.05,.92),Color("713f3d"),5),Rect2(center-Vector2(37,15),Vector2(74,30)))
 var side=Vector2(info.attackers[0].side)
 # Compress the north/south separation to keep names/deadlines/troop totals visible.
 var bearing=Vector2(side.x*23,side.y*7)
 var sword=center+bearing;var shield=center-bearing
 if absf(bearing.x)<12:sword.x-=9;shield.x+=9
 var direction=(shield-sword).normalized()
 var cycle=fposmod(animation_time*1.25+float(territory.zone.x+territory.zone.y)*.13,1)
 var strike=sin(clampf((cycle-.18)/.45,0,1)*PI)
 sword+=direction*strike*5
 var attacker=info.attackers[0].faction
 var colors=game.strategy.state.COLORS
 draw_circle(sword,10,Color(colors.get(attacker,Color("edbf5b")),.28))
 draw_set_transform(offset+sword,direction.angle()+lerpf(-.7,.35,strike))
 Symbols.draw_mark(self,"attacker",Vector2.ZERO)
 draw_set_transform(offset)
 var shape=PackedVector2Array([shield+Vector2(-6,-6),shield+Vector2(6,-6),shield+Vector2(5,2),shield+Vector2(0,7),shield+Vector2(-5,2),shield+Vector2(-6,-6)])
 draw_colored_polygon(shape,colors.get(info.defender,Color("8aa0b3")).darkened(.4));draw_polyline(shape,Color("ffe3a0"),1.5,true)
 draw_line(shield+Vector2(0,-4),shield+Vector2(0,4),Color("fff0c5"),1.2,true)
 if strike>.88:
  var contact=shield-direction*8
  for angle in [-.7,0,.7]:draw_line(contact,contact-direction.rotated(angle)*4,Color("ffdc72"),1.3,true)
