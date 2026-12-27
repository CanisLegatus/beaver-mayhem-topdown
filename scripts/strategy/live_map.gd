extends Control
const Symbols=preload("res://scripts/strategy/atlas_symbols.gd")
const Signals=preload("res://scripts/strategy/map_signals.gd")
const MAP_SIZE=450.0
const MINOR_ROAD_DETAIL_SCALE:=.065
const ATLAS_ROAD_CELL:=800.0
const Layers=preload("res://scripts/strategy/atlas_layers.gd")
var atlas=Layers.new()
var layer_buttons:={}
var overlay_buttons:={}
const LAYER_PATH:="user://atlas.cfg"
const PRESETS:={"all":[true,true,true,true],"transit":[false,false,true,true],"services":[false,false,false,false],"strategy":[true,true,false,false]}
const LAYER_NAMES:={"zones":"Зоны","battles":"Бои","bus":"Автобус","metro":"Метро"}
var panel_fingers:={}
var hint:Label
var drag_last:=Vector2.ZERO
var held_id:=""
var blocked:=false
var double_tap:=false
var previous_pin:={}
var previous_tap:=Vector2.INF
var previous_time:=-10000
var frame_us:=0
var refresh_us:=0
var max_zoom:=24.
var prepared_us:=0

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
var local_road_canvas:Node2D
var local_road_area:=Rect2i()
var local_road_lines:=PackedVector2Array()
var river_line=PackedVector2Array()
var game
var selected=""
var choose:Callable
var animation_time=0.0
var refresh_clock=0.0
var battle_signals={}
var support_routes=[]
func setup(g,callback):
 var began=Time.get_ticks_usec()
 game=g;choose=callback;custom_minimum_size=Vector2.ONE*MAP_SIZE;mouse_filter=Control.MOUSE_FILTER_STOP
 clip_contents=true
 var model=game.level.model
 MAP_SCALE=MAP_SIZE/float(model.world_size()-model.north_row()*800)
 offset.y=-model.north_row()*800.*MAP_SCALE
 offset.x=(MAP_SIZE-model.world_size()*MAP_SCALE)*.5
 background=Node2D.new();background.show_behind_parent=true;add_child(background)
 max_zoom=maxf(16.,.56/MAP_SCALE)
 atlas.setup(g)
 prepare_background()
 background.position=offset
 background.draw.connect(draw_background)
 local_road_canvas=Node2D.new();background.add_child(local_road_canvas)
 local_road_canvas.draw.connect(draw_local_roads)
 prepared_us=Time.get_ticks_usec()-began
func _process(dt):
 animation_time+=dt;refresh_clock-=dt
 if refresh_clock<=0:
  var began=Time.get_ticks_usec()
  refresh_signals();refresh_clock=.1
  atlas.update(game)
  if is_instance_valid(hint):hint.text=atlas.info()
  refresh_us=Time.get_ticks_usec()-began
  queue_redraw()
func refresh_signals():
 battle_signals.clear()
 support_routes.clear()
 if not atlas.visible_layers.battles:return
 var s=game.strategy.state
 for t in s.territories.values():
  if t.id=="frontier":continue
  var info=Signals.battle_info(s,t,game.player.position)
  if not info.is_empty():battle_signals[t.id]=info
 support_routes=Signals.reinforcement_routes(s)
func recenter():
 if zoom<2.0:zoom=2.0
 cancel_gesture()
 offset=Vector2.ONE*MAP_SIZE*.5-game.player.position*MAP_SCALE*zoom
 apply_view()
func recenter_job():
 var target:Dictionary=game.work_board.navigation_target()
 if target.is_empty():return
 zoom=maxf(2.,zoom)
 cancel_gesture()
 offset=Vector2.ONE*MAP_SIZE*.5-Vector2(target.position)*MAP_SCALE*zoom
 apply_view()

func job_pin()->Dictionary:
 return game.work_board.navigation_target()

func apply_view():
 var model=game.level.model
 var width:float=model.world_size()*MAP_SCALE*zoom
 var min_offset:=Vector2(minf(0.,MAP_SIZE-width),MAP_SIZE-width)
 var max_offset:=Vector2(maxf(0.,MAP_SIZE-width),-model.north_row()*800.*MAP_SCALE*zoom)
 offset=offset.clamp(min_offset,max_offset)
 background.position=offset;background.scale=Vector2.ONE*zoom
 refresh_local_roads()
 queue_redraw()
func zoom_at(anchor:Vector2,delta:float):
 var next=clampf(zoom*delta,1.0,max_zoom)
 offset=anchor-(anchor-offset)*(next/zoom);zoom=next
 apply_view()
func cancel_gesture():
 panel_fingers.clear();fingers.clear();mouse_down=false;moved=true;held_id="";double_tap=false;blocked=false

func _ready()->void:
 set_process(is_visible_in_tree())

func _notification(what):
 if what==NOTIFICATION_VISIBILITY_CHANGED:
  # Canvas visibility doesn't stop Node processing. In particular, never
  # run the atlas's synchronous road search against a moving street player.
  var active:=is_visible_in_tree()
  set_process(active)
  if active:refresh_clock=0.
  else:cancel_gesture()
 elif what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT,NOTIFICATION_EXIT_TREE]:
  cancel_gesture()

func battle_at(pos:Vector2)->String:
 if not atlas.visible_layers.battles:return ""
 var size_px:=Vector2(74,30) if zoom>=1.8 or game.level.model.generation==1 else Vector2(22,22)
 for id in battle_signals:
  var center:Vector2=game.strategy.state.territories[id].bounds.get_center()*MAP_SCALE*zoom+offset
  if Rect2(center-size_px*.5,size_px).has_point(pos):return id
 return ""

func select_at(pos:Vector2):
 if not atlas.visible_layers.zones:return
 var p=(pos-offset)/(MAP_SCALE*zoom)
 var id=game.strategy.state.key(Vector2i(p/800))
 if not game.strategy.state.territories.has(id):return
 selected=id;choose.call(id)

func begin_tap(pos:Vector2,twice:bool):
 tap_origin=pos;drag_last=pos;moved=false;double_tap=twice
 held_id=battle_at(pos)
 if held_id.is_empty():held_id=atlas.pick(pos).get("id","")

func end_tap(pos:Vector2):
 if moved or blocked or pos.distance_squared_to(tap_origin)>64. or not Rect2(Vector2.ZERO,size).has_point(pos):return
 if double_tap:
  # Godot sends a full ordinary tap before the double. Undo only that pin.
  if previous_tap.distance_squared_to(pos)<24.*24. and Time.get_ticks_msec()-previous_time<650:
   if previous_pin.is_empty():atlas.clear_pin(game)
   else:atlas.set_pin(game,previous_pin)
  zoom_at(pos,2.)
  return
 var battle:=battle_at(pos)
 if not battle.is_empty():
  if battle==held_id:
   selected=battle;choose.call(selected);queue_redraw()
  return
 var marker:=atlas.pick(pos)
 if held_id!=marker.get("id",""):return
 previous_pin=atlas.pin;previous_tap=pos;previous_time=Time.get_ticks_msec()
 if not marker.is_empty():
  if not atlas.valid(game,marker):return
  atlas.set_pin(game,marker)
  selected=marker.district
  choose.call(selected)
 else:
  select_at(pos)
  if zoom>=1.82:
   atlas.set_pin(game,{"id":"manual","kind":"point","pos":(pos-offset)/(MAP_SCALE*zoom),"label":"Метка"})
 if is_instance_valid(hint):hint.text=atlas.info()
 queue_redraw()

func drag_one(pos:Vector2):
 if blocked:return
 if pos.distance_squared_to(tap_origin)>64.:moved=true
 if moved:
  offset+=pos-drag_last;drag_last=pos;apply_view()

func _gui_input(event):
 if event is InputEventScreenTouch:
  if event.canceled:
   cancel_gesture()
  elif event.pressed:
   if fingers.is_empty():
    mouse_down=false;begin_tap(event.position,event.double_tap)
   fingers[event.index]=event.position
   if fingers.size()>1:moved=true
   if fingers.size()>2:blocked=true
  elif fingers.has(event.index):
   fingers.erase(event.index)
   if fingers.is_empty():
    end_tap(event.position)
    blocked=false
   elif fingers.size()==1:drag_last=fingers.values()[0]
  accept_event()
 elif event is InputEventScreenDrag and fingers.has(event.index) and not blocked:
  var prior:Vector2=fingers[event.index]
  fingers[event.index]=event.position
  if fingers.size()==1:drag_one(event.position)
  elif fingers.size()==2:
   var keys=fingers.keys()
   var other:Vector2=fingers[keys[1] if keys[0]==event.index else keys[0]]
   var old_center=(prior+other)*.5;var center=(event.position+other)*.5
   # Preserve the world position under the old midpoint, including translation.
   var previous=maxf(16.,prior.distance_to(other))
   offset+=center-old_center
   zoom_at(center,maxf(16.,event.position.distance_to(other))/previous)
  accept_event()
 elif event.device!=InputEvent.DEVICE_ID_EMULATION and event is InputEventMouseButton and fingers.is_empty():
  if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
   if mouse_down:moved=true;drag_last=event.position
   zoom_at(event.position,1.32 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1.0/1.32)
  elif event.button_index==MOUSE_BUTTON_LEFT:
   if event.pressed:
    mouse_down=true;begin_tap(event.position,event.double_click)
   elif mouse_down:
    mouse_down=false
    if not event.canceled:end_tap(event.position)
  accept_event()
 elif event.device!=InputEvent.DEVICE_ID_EMULATION and event is InputEventMouseMotion and mouse_down:
  drag_one(event.position)
  accept_event()

func bind_controls(panel):
 # Native Android buttons normally receive Godot's emulated click. Only
 # handle a raw release ourselves if the platform disabled emulation.
 for button in panel.get_children():
  if button is Button:button.gui_input.connect(control_touch.bind(button))

func control_touch(event:InputEvent,button:Button):
 if not event is InputEventScreenTouch or Input.emulate_mouse_from_touch:return
 if event.pressed and not event.canceled:
  if not button.disabled and panel_fingers.is_empty():panel_fingers[event.index]=button
 elif panel_fingers.has(event.index):
  var original=panel_fingers[event.index];panel_fingers.erase(event.index)
  if not event.canceled and not button.disabled and original==button and Rect2(Vector2.ZERO,button.size).has_point(event.position):
   button.pressed.emit()
 button.accept_event()

# Fast presets are shortcuts, not mutually exclusive gates. Manual toggles
# retain the selected preset's building visibility; no new savegame fields.
func switch_layer(kind:String):
 atlas.layer=kind
 var i:=0
 for key in LAYER_NAMES:
  atlas.visible_layers[key]=PRESETS[kind][i]
  i+=1
 apply_layers(true)

func toggle_overlay(key:String):
 atlas.visible_layers[key]=not atlas.visible_layers[key]
 apply_layers(true)

func apply_layers(save:bool):
 cancel_gesture();previous_time=-10000;previous_pin={}
 atlas.live.clear();atlas.live_labels.clear()
 refresh_signals()
 var active:Array=[]
 for key in LAYER_NAMES:
  var on:bool=atlas.visible_layers[key]
  active.append(on)
  var toggle:Button=overlay_buttons[key]
  toggle.set_pressed_no_signal(on);toggle.queue_redraw()
 for key in layer_buttons:
  var b:Button=layer_buttons[key]
  var pressed:bool=key==atlas.layer and PRESETS[key]==active
  b.set_pressed_no_signal(pressed)
  b.add_theme_color_override("font_color",Color("fff4d4") if pressed else Color("b5cac9"))
 if save:
  var prefs:=ConfigFile.new()
  prefs.set_value("atlas","preset",atlas.layer)
  for key in LAYER_NAMES:prefs.set_value("atlas",key,atlas.visible_layers[key])
  if prefs.save(LAYER_PATH)!=OK:push_warning("Atlas settings could not be saved")
 if is_instance_valid(hint):hint.text=atlas.info()
 queue_redraw()

func draw_switch(b:Button,key:String):
 var on:bool=atlas.visible_layers[key]
 var a:=Vector2(13,24);var z:=Vector2(26,24)
 var tint:=Color("79dec4") if on else Color("708388")
 b.draw_line(a,z,tint,15.)
 b.draw_circle(a,7.5,tint,true,-1,true);b.draw_circle(z,7.5,tint,true,-1,true)
 b.draw_circle(z if on else a,5.,Color("10222b"),true,-1,true)

func controls(view):
 for i in 4:
  var key:String=PRESETS.keys()[i]
  var b:Button=view.button(view.panel,["Всё","Транспорт","Здания","Фронт"][i],Vector2(503+i*108,122),Vector2(103,48),switch_layer.bind(key))
  b.add_theme_font_size_override("font_size",15)
  b.toggle_mode=true
  layer_buttons[key]=b
  var flag:String=LAYER_NAMES.keys()[i]
  var t:Button=view.button(view.panel,LAYER_NAMES[flag],Vector2(503+i*108,174),Vector2(103,48),toggle_overlay.bind(flag))
  t.add_theme_font_size_override("font_size",14)
  t.toggle_mode=true
  for state in ["normal","pressed","hover","hover_pressed","focus"]:
   var style:=t.get_theme_stylebox(state if state!="hover_pressed" else "pressed").duplicate() as StyleBox
   style.content_margin_left=35.
   t.add_theme_stylebox_override(state,style)
  t.draw.connect(draw_switch.bind(t,flag))
  overlay_buttons[flag]=t
 var prefs:=ConfigFile.new()
 if prefs.load(LAYER_PATH)==OK:
  var preset=prefs.get_value("atlas","preset","all")
  if preset is String and PRESETS.has(preset):atlas.layer=preset
  for key in LAYER_NAMES:
   var enabled=prefs.get_value("atlas",key,true)
   if enabled is bool:atlas.visible_layers[key]=enabled
 apply_layers(false)
 hint=view.label(view.panel,atlas.info(),Vector2(505,228),15,Color("ffe2a3"))
 hint.clip_text=true;hint.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;hint.size=Vector2(358,43);hint.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 var remove=view.button(view.panel,"Снять",Vector2(868,226),Vector2(62,48),func():atlas.clear_pin(game);hint.text=atlas.info();queue_redraw())
 remove.add_theme_font_size_override("font_size",14)
 for i in 2:
  var factor:=2. if i==0 else .5
  view.button(view.panel,"+" if i==0 else "−",Vector2(357+i*63,12),Vector2(54,48),zoom_at.bind(Vector2(225,225),factor))

func prepare_background():
 var model=game.level.model
 var cached:Dictionary=game.level.get_meta("atlas_static",{})
 if not cached.is_empty():
  biome_texture=cached.texture;river_line=cached.river;road_lines=cached.roads
  return
 var edge=roundi(model.world_size()*MAP_SCALE)
 var image=Image.create_empty(edge,edge,false,Image.FORMAT_RGBA8)
 image.fill(Color("163237"))
 if model.generation>=3:
  # Bilinear interpolation between native biome samples; no 250px
  # pixel blocks under the largest zoom. Keep the atlas texture tiny.
  var terrain=Image.create_empty(50,50,false,Image.FORMAT_RGBA8)
  for y in 50:
   for x in 50:
    var sample:Vector2=Vector2(x*9+4,y*9+4)/MAP_SCALE
    if model.north_coast_enabled:sample=(Vector2(x,y)+Vector2.ONE*.5)*(float(model.world_size())/50.)
    terrain.set_pixel(x,y,model.land_tint(sample).darkened(.35))
  terrain.resize(edge,edge,Image.INTERPOLATE_BILINEAR)
  image=terrain
 else:
  for cell in model.chunks:
   var origin=Vector2i((Vector2(cell)*800.0*MAP_SCALE).round())
   var finish=Vector2i((Vector2(cell+Vector2i.ONE)*800.0*MAP_SCALE).round())
   image.fill_rect(Rect2i(origin,finish-origin),model.BIOMES[model.chunks[cell].biome].color)
 biome_texture=ImageTexture.create_from_image(image)
 for point in model.river_points:river_line.append(point*MAP_SCALE)
 var roads=game.strategy.state.logistics
 if model.generation>=3:
  for segment:Dictionary in model.country.segments.values():
   if segment.width>=150.:
    road_lines.append(segment.a*MAP_SCALE);road_lines.append(segment.b*MAP_SCALE)
 else:legacy_roads(roads)

 game.level.set_meta("atlas_static",{"texture":biome_texture,"river":river_line,"roads":road_lines})

func legacy_roads(roads):
 for id in roads.points:
  for other in roads.links.get(id,[]):
   if int(other)<=int(id):continue
   road_lines.append(roads.points[id]*MAP_SCALE);road_lines.append(roads.points[other]*MAP_SCALE)

func draw_background():
 var model=game.level.model
 if model.north_coast_enabled:model.NorthCoast.draw_atlas(background,model.world_size(),MAP_SCALE)
 background.draw_texture(biome_texture,Vector2.ZERO)
 if river_line.size()>1:background.draw_polyline(river_line,Color("4a8397"),1.1)
 if not road_lines.is_empty():background.draw_multiline(road_lines,Color(.9,.8,.6,.40),.46)
func refresh_local_roads():
 if not is_instance_valid(local_road_canvas):return
 var model=game.level.model
 var detail:float=MAP_SCALE*zoom
 local_road_canvas.visible=model.generation>=3 and detail>=MINOR_ROAD_DETAIL_SCALE
 if not local_road_canvas.visible:return
 var low:=Vector2i((-offset/detail/ATLAS_ROAD_CELL).floor())-Vector2i.ONE
 var high:=Vector2i(((Vector2.ONE*MAP_SIZE-offset)/detail/ATLAS_ROAD_CELL).floor())+Vector2i.ONE*2
 var area:=Rect2i(low,high-low).intersection(model.world_cells())
 if area!=local_road_area:
  local_road_area=area
  local_road_lines.clear()
  for y in range(area.position.y,area.end.y):
   for x in range(area.position.x,area.end.x):
    for segment:Dictionary in model.country.cells.get(Vector2i(x,y),[]):
     if segment.width<150.:
      local_road_lines.append(segment.a*MAP_SCALE)
      local_road_lines.append(segment.b*MAP_SCALE)
 local_road_canvas.queue_redraw()
func draw_local_roads():
 if not local_road_lines.is_empty():local_road_canvas.draw_multiline(local_road_lines,Color(.84,.72,.54,.67),1.25/zoom)

func _draw():
 var began=Time.get_ticks_usec()
 var s=game.strategy.state;var scale_value=MAP_SCALE*zoom
 if game.level.model.north_coast_enabled:
  for row:Dictionary in game.level.model.NorthCoast.ports():
   var loc:Vector2=row.land*scale_value
   var pt:Vector2=loc+offset
   if Rect2(Vector2.ZERO,Vector2.ONE*MAP_SIZE).has_point(pt):
    draw_circle(pt,4.0 if row.kind=="main" else 2.8,Color("f4d0a6"))
    if row.kind=="main" or zoom>=2.:
     draw_string(ThemeDB.fallback_font,pt+Vector2(7,-7),row.name,HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color("f4d0a6"))
 draw_set_transform(offset)
 var visible_area=Rect2(-offset,Vector2.ONE*MAP_SIZE)
 var zones:bool=atlas.visible_layers.zones
 var battles:bool=atlas.visible_layers.battles
 if zones:draw_frontier(s,scale_value)
 for t in s.territories.values():
  if t.id=="frontier":continue
  var rect=Rect2(t.bounds.position*scale_value,t.bounds.size*scale_value)
  if not rect.intersects(visible_area):continue
  if zones:
   draw_rect(rect,s.COLORS[t.owner]*Color(1,1,1,.54 if scale_value<.145 else .20));draw_rect(rect,Color("c3d5bc"),false,1)
  var combat=battles and battle_signals.has(t.id)
  if combat:
   draw_rect(rect,Color(1,.07,.04,.38+sin(animation_time*5)*.12));draw_rect(rect,Symbols.BATTLE,false,2)
   if zoom<1.8 and game.level.model.generation!=1:Symbols.draw_mark(self,"battle",rect.get_center())
   var timer=battle_signals[t.id].deadline
   if is_finite(timer):
    var clock="%d:%02d"%[int(ceilf(timer))/60,int(ceilf(timer))%60]
    if zoom>=1.5 or game.level.model.generation==1:clock=battle_signals[t.id].timer_label+" "+clock
    draw_string(ThemeDB.fallback_font,rect.position+Vector2(5,28),clock,HORIZONTAL_ALIGNMENT_LEFT,74,10,Color.WHITE)
   if zones:draw_string(ThemeDB.fallback_font,rect.position+Vector2(5,13),t.district,HORIZONTAL_ALIGNMENT_LEFT,74,9,Color("fff2d5"))
  elif (zoom>=1.82 or game.level.model.generation==1) and scale_value<.145 and zones:
   var lines=t.district.split(" ")
   for i in range(mini(2,lines.size())):draw_string(ThemeDB.fallback_font,rect.position+Vector2(5,15+i*15),lines[i],HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color("fff2d5"))
  var base=t.base.terminal*scale_value
  var admin:Dictionary=s.civic_sites.get(t.id,{}).get("civil_admin",{})
  var consolidated:bool=admin.has("previous_site") and (zoom>=1.82 or scale_value>=.145) and atlas.layer in ["all","services"] and game.level.explored.get(t.cell,false) and visible_area.has_point(Vector2(admin.get("door",Vector2.INF))*scale_value)
  # At the service zoom a unified address gets only the administration pin;
  # at strategic zoom the province's HQ marker still anchors its territory.
  if zones and not consolidated:Symbols.draw_mark(self,"hq",base)
  if zones and t.owner=="outcast":
   var crest=game.assets.get_texture("ui/outcast")
   if crest:draw_texture_rect(crest,Rect2(base+Vector2(5,-10),Vector2(21,21)),false)
  if (zoom>=1.82 or game.level.model.generation==1) and scale_value<.145 and zones:draw_string(ThemeDB.fallback_font,rect.position+Vector2(5,rect.size.y-5),"%d/%d · %d чел."%[t.zone.x+1,t.zone.y+1,s.troop_count(t.id)],HORIZONTAL_ALIGNMENT_LEFT,-1,10,Color.WHITE)
  if zones and t.id==selected:draw_rect(rect,Color.WHITE,false,3)
 atlas.details(self,scale_value,visible_area)
 if battles:draw_support_routes(scale_value,visible_area)
 # Keep battle roles above roads and every live entity marker above the roles.
 if battles and (zoom>=1.8 or game.level.model.generation==1):
  for id in battle_signals:
   if visible_area.has_point(s.territories[id].bounds.get_center()*scale_value):draw_battle_signal(s.territories[id],battle_signals[id],scale_value)
 var detailed:bool=zoom>=1.5 or game.level.model.generation==1
 if detailed and battles:
  # Far rosters are strategic numbers rather than precise positions.
  for actor in game.strategy.soldiers.values():
   if not is_instance_valid(actor) or actor.dead:continue
   var point:Vector2=actor.position*scale_value
   if visible_area.has_point(point):draw_circle(point,1.7,s.COLORS.get(actor.faction,s.COLORS.neutral))
  for o in s.operations.values():
   if o.status in ["Preparing","Traveling","Assaulting"]:draw_circle(s.operation_position(o)*scale_value,3,s.COLORS[o.faction])
 if detailed and zones:
  for d in s.deliveries.values():
   if d.status=="Traveling":
    var delivery=s.fleet.vehicles.get(d.get("vehicle_id",""),{})
    Symbols.draw_mark(self,"supply",(d.position if delivery.is_empty() else s.fleet.peek_pose(delivery))*scale_value)
 if detailed and (battles or zones):
  for v in s.fleet.vehicles.values():
   if not (zones if v.role=="supply" else battles):continue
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
   if zones:draw_rect(Rect2(t.base.parking.position*scale_value,t.base.parking.size*scale_value),Color("b6c995"),false,1)
   var text=s.battles.summary(t.id) if battles else ""
   if text!="":draw_string(ThemeDB.fallback_font,t.bounds.position*scale_value+Vector2(4,67),text.get_slice("\n",0),HORIZONTAL_ALIGNMENT_LEFT,80,8,Color.WHITE)
 if detailed and zones:
  var civilians=game.level.model.civilians
  for id in game.strategy.physical_civilians:
   var person=game.level.model.investigation.people.get(id,{})
   if person.is_empty() or not person.alive or not visible_area.has_point(person.position*scale_value):continue
   var center=person.position*scale_value
   if person.get("service","")=="":
    Symbols.draw_mark(self,"resident",center);continue
   var open=civilians.available(person,s)
   Symbols.draw_mark(self,"open" if open else "closed",center)
  for leader in s.leaders.records.values():
   if leader.alive and leader.get("physical",false):
    var marker=game.strategy.live_position(leader)*scale_value
    draw_circle(marker,4,s.COLORS[leader.faction]);draw_arc(marker,6,0,TAU,12,Color.WHITE,1)
 atlas.draw_pin(self,scale_value)
 Symbols.draw_mark(self,"target",s.custody_position()*scale_value)
 if atlas.layer in ["all","services"] and not game.level.home_site.is_empty() and game.level.explored.has(game.level.home_site.cell) and atlas.lod==0:Symbols.draw_mark(self,"home",game.level.home_site.door*scale_value)
 var p=game.player.position*scale_value
 Symbols.draw_mark(self,"player",p);draw_line(p,p+game.player.aim*11,Color.WHITE,2)
 # Personal work navigation is independent of faction/transit layer toggles.
 var job:=job_pin()
 if not job.is_empty():
  var point:Vector2=job.position*scale_value
  if visible_area.has_point(point):
   var amber:=Color("fdd078")
   draw_circle(point,9,Color("19302f"))
   draw_arc(point,9,0,TAU,24,amber,2.,true)
   draw_rect(Rect2(point-Vector2(5,2),Vector2(10,6)),amber,false,1.5)
   draw_rect(Rect2(point-Vector2(2,5),Vector2(4,3)),amber,false,1.5)
   var label:="РАБОТА" if job.active else "НАЙМ"
   var width:=ThemeDB.fallback_font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,11).x+8.
   var label_pos:=Vector2(point.x+12.,point.y-10.)
   if label_pos.x+width>visible_area.end.x:label_pos.x=point.x-width-12.
   if label_pos.y<visible_area.position.y:label_pos.y=point.y+11.
   draw_rect(Rect2(label_pos,Vector2(width,17.)),Color("19302f"))
   draw_string(ThemeDB.fallback_font,label_pos+Vector2(4.,12.),label,HORIZONTAL_ALIGNMENT_LEFT,-1,11,amber)
 draw_set_transform(Vector2.ZERO)
 atlas.legend(self)
 draw_rect(Rect2(398,4,48,19),Color("17282a"))
 draw_string(ThemeDB.fallback_font,Vector2(404,18),game.level.model.civilians.clock_text(s.time),HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("ffe09c"))
 frame_us=Time.get_ticks_usec()-began

func draw_frontier(s,pixels:float):
 var model=game.level.model
 var edge=model.world_size()*pixels
 var start=model.province_offset*800.0*pixels
 var middle=model.province_count*s.territories["zone-0-0"].bounds.size.x*pixels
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
