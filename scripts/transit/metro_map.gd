extends Control
## Read-only transit signage. The same geometry runs on the hand held map
## and the small boards mounted to the physical platform and carriage.
signal dismissed
const MenuStyle=preload("res://scripts/systems/service_menu_style.gd")
const FONT=preload("res://assets/ui/front_menu/menu-bold.ttf")
const INK:=Color("f4ebd0")
const DIM:=Color("b1c8cc")
const DARK:=Color("101d24")
const DEEP:=Color("162b34")
const RULE:=Color("36535b")
const WHITE:=Color("fff3d4")
const ORANGE:=Color("ffb77c")
const TINTS:=[Color("73dbc6"),Color("eec07c"),Color("9fbfff"),Color("edadc0")]
const POSTER:=Vector2i(832,418)
var route_lines:Array[Dictionary]=[]
var express_variants:Array[Dictionary]=[]
var stop_by_id:Dictionary={}
var connections:Dictionary={}
# Built from the immutable route topology, not train/service state. A map
# zoom or arriving train cannot invalidate these two small read indices.
var route_by_id:Dictionary={}
var corridor_counts:Dictionary={}
var live:Dictionary={}
var geometry:Dictionary={}
var layout_area:=Rect2()
var city_ring:=false
var poster_mode:=false
var dismiss_button:Button
var mounted_boards:Array[Dictionary]=[]
var panel_rect:=Rect2()
var schematic_only:=false
var map_clip:Control
var graph
var directory:ScrollContainer
var station_search:LineEdit
var station_empty:Label
var buttons:Array[Button]=[]
var scale_factor:=1.
var shift:=Vector2.ZERO
var touch_points:Dictionary={}
var mouse_drag:=false
var selected_stop:=""


func setup(network,poster:=false)->void:
 poster_mode=poster
 route_lines.clear();express_variants.clear();stop_by_id.clear();connections.clear();geometry.clear()
 route_by_id.clear();corridor_counts.clear()
 city_ring=false
 if network==null:return
 for candidate:Dictionary in network.lines:
  if candidate.get("mode")!="metro":continue
  var ids:Array=[]
  for key:Variant in candidate.get("stop_ids",[]):
   var id:=str(key)
   var stop:Dictionary=network.stop(id)
   if id.is_empty() or ids.has(id) or stop.is_empty():continue
   ids.append(id)
   stop_by_id[id]=stop
  if ids.size()<2:continue
  var row:Dictionary=candidate.duplicate()
  row.stop_ids=ids
  row.color=row.get("tint", TINTS[route_lines.size()%TINTS.size()])
  row.label=_short(str(row.get("name","")))
  row.number=route_lines.size()+1
  if row.get("service_class","")=="express":
   row.color=ORANGE
   express_variants.append(row)
  else:
   route_lines.append(row)
   city_ring=city_ring or bool(row.get("circular",false))
  for id:String in ids:
   if not connections.has(id):connections[id]=[]
   connections[id].append(str(row.id))
 # Preserve the old first-match lookup order, including express variants.
 for rows in [route_lines,express_variants]:
  for row:Dictionary in rows:
   if not route_by_id.has(row.id):route_by_id[row.id]=row
 for id:String in connections:
  var families:Dictionary={}
  for route:String in connections[id]:families[line_info(route).get("base_line",route)]=true
  corridor_counts[id]=families.size()
 queue_redraw()

func _ready()->void:
 mouse_filter=Control.MOUSE_FILTER_IGNORE if poster_mode else Control.MOUSE_FILTER_STOP
 if not poster_mode:
  dismiss_button=Button.new()
  dismiss_button.text="Закрыть  ×"
  decorate(dismiss_button)
  dismiss_button.pressed.connect(func():dismissed.emit())
  add_child(dismiss_button)
  resized.connect(_layout_button)
  if route_lines.size()>=6:_build_explorer()
  _layout_button.call_deferred()

static func _short(label:String)->String:
 return label.trim_prefix("Метро ").strip_edges()

static func decorate(b:Button)->void:
 b.focus_mode=Control.FOCUS_NONE
 b.add_theme_font_override("font",FONT)
 b.add_theme_font_size_override("font_size",17)
 b.add_theme_color_override("font_color",INK)
 b.add_theme_color_override("font_hover_color",Color.WHITE)
 for visual:String in ["normal","press","hover"]:
  var pad:=StyleBoxFlat.new()
  pad.bg_color=Color("213a43") if visual=="normal" else Color("35575d")
  pad.border_color=Color("527a7f")
  pad.set_border_width_all(1)
  pad.set_corner_radius_all(7)
  pad.content_margin_left=12.;pad.content_margin_right=12.
  b.add_theme_stylebox_override("pressed" if visual=="press" else visual,pad)

func set_live(value:Dictionary)->void:
 if live==value:return
 live=value
 if is_instance_valid(graph):graph.set_live(value)
 queue_redraw()
 # In-world maps don't animate at frame rate. Repaint on location or line
 # changes (or when the local train's doors change phase).
 var strip:Dictionary={"station":live.get("station",""),"line":live.get("line",""),"boarded":live.get("boarded",false),
  "next_station":live.get("next_station",""),"here_label":live.get("here_label",""),
  "terminal":live.get("terminal",""),"operator_name":live.get("operator_name",""),"terminal_reason":live.get("terminal_reason","")}
 for row:Dictionary in mounted_boards:
  var face:Control=row.face
  if is_instance_valid(face) and face.live!=strip:
   face.set_live(strip)
   row.viewport.render_target_update_mode=SubViewport.UPDATE_ONCE

func open_view()->void:
 _fit()
 show()
 queue_redraw()

func _fit()->void:
 var parent:=get_parent_control()
 if parent==null or poster_mode:return
 var usable:=get_viewport_rect()
 if OS.has_feature("android"):
  var safe:=Rect2(DisplayServer.get_display_safe_area())
  var applied:=usable.intersection(get_viewport().get_screen_transform().affine_inverse()*safe)
  if applied.has_area():usable=applied
 var local:=parent.get_global_transform_with_canvas().affine_inverse()*usable
 position=local.position
 size=local.size
 _layout_button()

func _layout_button()->void:
 panel_rect=Rect2(Vector2(22,16),Vector2(maxf(2.,size.x-44.),maxf(2.,size.y-32.)))
 if dismiss_button==null:return
 dismiss_button.size=Vector2(148,52)
 dismiss_button.position=Vector2(panel_rect.end.x-172.,panel_rect.position.y+15)
 if is_instance_valid(graph):
  var top:=panel_rect.position.y+86.
  var x:=panel_rect.position.x+24.
  var widths:=Vector4(48.,48.,105.,167.)
  for i in buttons.size():
   buttons[i].position=Vector2(x,top)
   buttons[i].size=Vector2(widths[i],48.)
   x+=widths[i]+7.
  map_clip.position=Vector2(panel_rect.position.x+21.,top+53.)
  map_clip.size=Vector2(maxf(2.,panel_rect.size.x-42.),maxf(64.,panel_rect.end.y-211.-map_clip.position.y))
  station_search.position=map_clip.position
  station_search.size=Vector2(map_clip.size.x,46.)
  directory.position=map_clip.position+Vector2(0,53)
  directory.size=Vector2(map_clip.size.x,maxf(48.,map_clip.size.y-13.))
  station_empty.position=directory.position+Vector2(8,3)
  station_empty.size=Vector2(directory.size.x-16.,48.)
  _sync_explorer()
 queue_redraw()

func _build_explorer()->void:
 map_clip=Control.new()
 map_clip.mouse_filter=Control.MOUSE_FILTER_IGNORE
 map_clip.clip_contents=true
 add_child(map_clip)
 graph=get_script().new()
 graph.schematic_only=true
 graph.poster_mode=true
 graph.city_ring=city_ring
 graph.route_lines=route_lines
 graph.express_variants=express_variants
 graph.stop_by_id=stop_by_id
 graph.connections=connections
 graph.route_by_id=route_by_id;graph.corridor_counts=corridor_counts
 graph.live=live
 map_clip.add_child(graph)
 directory=ScrollContainer.new()
 directory.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
 directory.scroll_deadzone=12;directory.follow_focus=true
 add_child(directory)
 directory.hide()
 var entries:=VBoxContainer.new()
 entries.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 entries.add_theme_constant_override("separation",4)
 directory.add_child(entries)
 var ids:=stop_by_id.keys()
 ids.sort_custom(func(a,b):return name_of(a).naturalnocasecmp_to(name_of(b))<0)
 for id:String in ids:
  var lines:=PackedStringArray()
  for row:Dictionary in route_lines:
   if id in row.stop_ids:lines.append(str(row.number))
  var button:=Button.new()
  button.text=name_of(id)+"   ·   "+"/".join(lines)+("   ·   пересадка" if corridor_count(id)>1 else "")
  button.alignment=HORIZONTAL_ALIGNMENT_LEFT
  button.custom_minimum_size.y=48.
  button.set_meta("station_name",name_of(id))
  MenuStyle.action(button)
  entries.add_child(button)
  button.pressed.connect(_focus_station.bind(id))
 station_search=LineEdit.new()
 station_search.name="StationSearch"
 station_search.placeholder_text="Найти станцию…"
 station_search.clear_button_enabled=true
 station_search.add_theme_font_override("font",MenuStyle.TEXT)
 station_search.add_theme_font_size_override("font_size",19)
 station_search.add_theme_stylebox_override("normal",MenuStyle.box(MenuStyle.PANEL,MenuStyle.EDGE))
 station_search.add_theme_stylebox_override("focus",MenuStyle.box(MenuStyle.PANEL,MenuStyle.TEAL))
 station_search.text_changed.connect(_filter_stations)
 add_child(station_search);station_search.hide()
 station_empty=MenuStyle.label(self,"Станция не найдена",Rect2(),17,MenuStyle.MUTED)
 station_empty.hide()
 for label:String in ["−","+","Сброс","Все станции"]:
  var button:=Button.new()
  button.text=label
  MenuStyle.action(button)
  add_child(button)
  buttons.append(button)
 buttons[0].pressed.connect(func():_zoom_at(map_clip.size*.5,1./1.45))
 buttons[1].pressed.connect(func():_zoom_at(map_clip.size*.5,1.45))
 buttons[2].pressed.connect(func():
  scale_factor=1.
  shift=Vector2.ZERO
  graph.selected_stop=""
  _show_directory(false))
 buttons[3].pressed.connect(func():_show_directory(not directory.visible))

func _show_directory(enabled:bool)->void:
 touch_points.clear()
 mouse_drag=false
 map_clip.visible=not enabled
 directory.visible=enabled
 station_search.visible=enabled
 if not enabled:station_search.release_focus()
 _filter_stations(station_search.text)
 buttons[0].disabled=enabled
 buttons[1].disabled=enabled
 buttons[3].text="К схеме" if enabled else "Все станции"
 _sync_explorer()

func _filter_stations(query:String)->void:
 var needle:=query.strip_edges().to_lower().replace("ё","е")
 var visible_count:=0
 for row:Button in directory.get_child(0).get_children():
  var name0:=str(row.get_meta("station_name","")).to_lower().replace("ё","е")
  row.visible=needle.is_empty() or name0.contains(needle)
  if row.visible:visible_count+=1
 station_empty.visible=directory.visible and visible_count==0
 directory.scroll_vertical=0

func _focus_station(id:String)->void:
 _show_directory(false)
 graph.selected_stop=id
 scale_factor=maxf(scale_factor,2.4)
 _sync_explorer()
 for row:Dictionary in graph.diagram_layout().points:
  if row.has(id):
   shift=map_clip.size*.5-row[id]
   break
 _sync_explorer()

func _sync_explorer()->void:
 if not is_instance_valid(graph):return
 graph.size=map_clip.size*scale_factor
 shift=shift.clamp(map_clip.size-graph.size,Vector2.ZERO)
 graph.position=shift
 graph.queue_redraw()
 queue_redraw()

func _zoom_at(at:Vector2,multiplier:float)->void:
 var target:=clampf(scale_factor*multiplier,1.,4.)
 shift=at-(at-shift)*(target/scale_factor)
 scale_factor=target
 _sync_explorer()

func _gui_input(event:InputEvent)->void:
 if poster_mode:return
 if is_instance_valid(graph) and not directory.visible:
  if event is InputEventMouseButton:
   var inside:=map_clip.get_rect().has_point(event.position)
   if inside and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
    _zoom_at(event.position-map_clip.position,1.18 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1./1.18)
   elif event.button_index==MOUSE_BUTTON_LEFT:mouse_drag=inside and event.pressed
  elif event is InputEventMouseMotion and mouse_drag and touch_points.is_empty():
   shift+=event.relative
   _sync_explorer()
  elif event is InputEventScreenTouch:
   if event.pressed and map_clip.get_rect().has_point(event.position):touch_points[event.index]=event.position
   else:touch_points.erase(event.index)
  elif event is InputEventScreenDrag and touch_points.has(event.index):
   var before:Vector2=touch_points[event.index]
   touch_points[event.index]=event.position
   if touch_points.size()==2:
    var keys:=touch_points.keys()
    var other:Vector2=touch_points[keys[0] if keys[0]!=event.index else keys[1]]
    var old_dist:=before.distance_to(other)
    if old_dist>6.:
     shift+=(event.position-before)*.5
     _zoom_at((event.position+other)*.5-map_clip.position,event.position.distance_to(other)/old_dist)
   elif touch_points.size()==1:
    shift+=event.position-before
    _sync_explorer()
 accept_event()

func install_sign(network,anchor:Node3D,where:Vector3,facing:float,width:float)->void:
 var vp:=SubViewport.new()
 vp.size=POSTER
 vp.render_target_update_mode=SubViewport.UPDATE_ONCE
 vp.gui_disable_input=true
 var face:Control=get_script().new()
 face.setup(network,true)
 face.size=Vector2(POSTER)
 vp.add_child(face)
 add_child(vp)
 var tile:=Sprite3D.new()
 tile.name="MetroNetworkEnamel"
 tile.texture=vp.get_texture()
 tile.pixel_size=width/float(POSTER.x)
 tile.position=where
 tile.rotation.y=facing
 tile.shaded=false
 anchor.add_child(tile)
 mounted_boards.append({"face":face,"viewport":vp})

func transfer_stop(station:String,line_id:String,direction:int)->String:
 var row:=line_info(line_id)
 var ids:Array=row.get("stop_ids",[])
 var index:=ids.find(station)
 if index<0:return ""
 var dir:=-1 if direction<0 else 1
 for offset:int in ids.size():
  var j:=index+offset*dir
  if row.get("circular",false):j=posmod(j,ids.size())
  elif j<0 or j>=ids.size():break
  if corridor_count(ids[j])>1:return ids[j]
 return ""

func line_info(line_id:String)->Dictionary:
 return route_by_id.get(line_id,{})

func corridor_count(id:String)->int:
 return int(corridor_counts.get(id,0))

func name_of(id:String)->String:
 return str(stop_by_id.get(id,{}).get("name",""))

func _card(bounds:Rect2,fill:Color,edge:Color,corner:int)->void:
 var style:=StyleBoxFlat.new()
 style.bg_color=fill
 style.border_color=edge
 style.set_border_width_all(1)
 style.set_corner_radius_all(corner)
 draw_style_box(style,bounds)

func _txt(pos:Vector2,value:String,font_size:int,limit:float,tone:=INK,align:=HORIZONTAL_ALIGNMENT_LEFT)->void:
 if value.is_empty() or limit<8.:return
 var string:=value
 if FONT.get_string_size(string,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>limit:
  while string.length()>1 and FONT.get_string_size(string+"…",HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>limit:
   string=string.left(-1)
  string+="…"
 draw_string(FONT,pos,string,align,limit,font_size,tone)

func _dot(p:Vector2,ink:Color,transfer:=false)->void:
 if transfer:
  draw_circle(p,11.,DARK,true,-1,true)
  draw_arc(p,10.,0.,TAU,32,INK,2.4,true)
  if not schematic_only:draw_circle(p,3.,INK,true,-1,true)
  else:
   draw_polyline(PackedVector2Array([p+Vector2(-5.,-2.),p+Vector2(5.,-2.),p+Vector2(2.,-5.)]),INK,1.5,true)
   draw_polyline(PackedVector2Array([p+Vector2(5.,2.),p+Vector2(-5.,2.),p+Vector2(-2.,5.)]),INK,1.5,true)
 else:
  draw_circle(p,6.,DARK,true,-1,true)
  draw_circle(p,4.1,ink,true,-1,true)

func _label_at(p:Vector2,id:String,tone:Color,cap:float,dir:=0)->void:
 var limit:=maxf(45.,cap)
 var label:=name_of(id)
 match dir:
  -1:
   _txt(p+Vector2(-limit*.50,-13.),label,15,limit,tone,HORIZONTAL_ALIGNMENT_CENTER)
  1:
   _txt(p+Vector2(-limit*.50,23.),label,15,limit,tone,HORIZONTAL_ALIGNMENT_CENTER)
  2:
   _txt(p+Vector2(15.,5.),label,15,limit,tone)
  3:
   _txt(p+Vector2(-15.-limit,5.),label,15,limit,tone,HORIZONTAL_ALIGNMENT_RIGHT)

func _place_cross(area:Rect2)->bool:
 if route_lines.size()!=2:return false
 var a:Array=route_lines[0].stop_ids
 var b:Array=route_lines[1].stop_ids
 var hubs:Array=[]
 for id:String in a:
  if id in b:hubs.append(id)
 if hubs.size()!=1:return false
 var out:Array[Dictionary]=[]
 var common:String=hubs.front()
 var hub:=area.get_center()
 var ai:=a.find(common);var bi:=b.find(common)
 # Give the shared stop one node. Relative order in each line is unchanged.
 if ai==0:hub.x=area.position.x+area.size.x*.25
 elif ai==a.size()-1:hub.x=area.position.x+area.size.x*.75
 if bi==0:hub.y=area.position.y+area.size.y*.32
 elif bi==b.size()-1:hub.y=area.position.y+area.size.y*.68
 var points_a:Dictionary={}
 var points_b:Dictionary={}
 for i in a.size():
  var x:=hub.x
  if i<ai:x=lerpf(area.position.x,hub.x,float(i)/float(ai))
  elif i>ai:x=lerpf(hub.x,area.end.x,float(i-ai)/float(a.size()-1-ai))
  points_a[a[i]]=Vector2(x,hub.y)
 for i in b.size():
  var y:=hub.y
  if i<bi:y=lerpf(area.position.y,hub.y,float(i)/float(bi))
  elif i>bi:y=lerpf(hub.y,area.end.y,float(i-bi)/float(b.size()-1-bi))
  points_b[b[i]]=Vector2(hub.x,y)
 out.append(points_a);out.append(points_b)
 geometry={"points":out,"cross":true,"hub":common}
 return true

func _place_rows(area:Rect2)->void:
 var rows:Array[Dictionary]=[]
 for j in route_lines.size():
  var ids:Array=route_lines[j].stop_ids
  var points:Dictionary={}
  for i in ids.size():
   points[ids[i]]=Vector2(lerpf(area.position.x,area.end.x,float(i)/float(maxi(1,ids.size()-1))),
    lerpf(area.position.y,area.end.y,float(j+1)/float(route_lines.size()+1)))
  rows.append(points)
 geometry={"points":rows,"cross":false,"hub":""}

func _legend_columns()->int:
 var w:=size.x-64. if poster_mode else panel_rect.size.x-48.
 return clampi(floori(w/142.),2,6)

func _legend_margin()->float:
 if route_lines.size()<6:return 0.
 return 24.+float(ceili(float(route_lines.size())/float(_legend_columns()))-1)*18.

func diagram_bounds()->Rect2:
 if schematic_only:return Rect2(Vector2(74.,26.),Vector2(maxf(2.,size.x-148.),maxf(2.,size.y-57.)))
 if poster_mode:return Rect2(Vector2(104.,98.),Vector2(maxf(2.,size.x-208.),maxf(2.,size.y-166.-_legend_margin())))
 return Rect2(panel_rect.position+Vector2(102.,132.),Vector2(maxf(2.,panel_rect.size.x-204.),maxf(92.,panel_rect.size.y-306.-_legend_margin())))

func _place_city(area:Rect2)->bool:
 var unique:Dictionary={}
 var left:=INF
 var top:=INF
 var right:=-INF
 var bottom:=-INF
 for id:String in stop_by_id:
  var p:Variant=stop_by_id[id].get("position")
  if not p is Vector2:return false
  unique[id]=p
  left=minf(left,p.x);right=maxf(right,p.x);top=minf(top,p.y);bottom=maxf(bottom,p.y)
 if unique.is_empty() or not is_finite(left) or not is_finite(top):return false
 for id:String in unique:
  var p:Vector2=unique[id]
  unique[id]=area.position+area.size*Vector2((p.x-left)/maxf(right-left,1.),(p.y-top)/maxf(bottom-top,1.))
 var rows:Array[Dictionary]=[]
 for row:Dictionary in route_lines:
  var line_points:Dictionary={}
  for id:String in row.stop_ids:line_points[id]=unique[id]
  rows.append(line_points)
 var label_boxes:Dictionary={}
 var reserved:Array[Rect2]=[]
 for p:Vector2 in unique.values():reserved.append(Rect2(p-Vector2.ONE*12.,Vector2.ONE*24.))
 var ids:Array=unique.keys()
 ids.sort_custom(func(a,b):return corridor_count(a)>corridor_count(b) or (corridor_count(a)==corridor_count(b) and str(a)<str(b)))
 var safe:=Rect2(Vector2(14.,58.),Vector2(maxf(0.,size.x-28.),maxf(0.,size.y-103.))) if poster_mode else Rect2(panel_rect.position+Vector2(18.,97.),Vector2(maxf(0.,panel_rect.size.x-36.),maxf(0.,panel_rect.size.y-255.)))
 if schematic_only:safe=Rect2(Vector2(5.,2.),size-Vector2(10.,4.))
 elif route_lines.size()>=6:safe.size.y=maxf(0.,safe.size.y-_legend_margin())
 for id:String in ids:
  var p:Vector2=unique[id]
  var width:=FONT.get_string_size(name_of(id),HORIZONTAL_ALIGNMENT_LEFT,-1,13).x+2.
  if not schematic_only:width=minf(151.,width)
  for offset:Vector2 in [Vector2(16.,-8.),Vector2(-width-16.,-8.),Vector2(-width*.5,16.),Vector2(-width*.5,-34.),Vector2(14.,15.),Vector2(-width-14.,15.)]:
   var bounds:=Rect2(p+offset,Vector2(width,17.))
   if not safe.encloses(bounds):continue
   var padded:=bounds.grow(2.)
   var overlap:=false
   for other:Rect2 in reserved:
    if other.intersects(padded):overlap=true;break
   if overlap:continue
   label_boxes[id]=bounds;reserved.append(bounds)
   break
 geometry={"points":rows,"city":true,"cross":false,"hub":"","label_boxes":label_boxes}
 return true

func route_edges(line:Dictionary)->Array[Vector2i]:
 var out:Array[Vector2i]=[]
 var count:int=line.get("stop_ids",[]).size()
 if count<2:return out
 for i in count-1:out.append(Vector2i(i,i+1))
 if count>2 and line.get("circular",false):out.append(Vector2i(count-1,0))
 return out

func diagram_layout()->Dictionary:
 var area:=diagram_bounds()
 if not geometry.is_empty() and layout_area==area:return geometry
 layout_area=area
 if not (city_ring and _place_city(area)) and not _place_cross(area):_place_rows(area)
 if not express_variants.is_empty():
  var express_points:Dictionary={}
  for express:Dictionary in express_variants:
   for i in route_lines.size():
    if route_lines[i].id!=express.base_line:continue
    var native:Dictionary=geometry.points[i]
    var points:Dictionary={}
    for id:String in express.stop_ids:
     if native.has(id):points[id]=native[id]
    if points.size()==express.stop_ids.size():express_points[express.id]=points
  geometry["express_points"]=express_points
 return geometry

func _draw_express(active:String,station:String,next:String,progress:float)->void:
 var routes:Dictionary=geometry.get("express_points",{})
 for row:Dictionary in express_variants:
  var pts:Dictionary=routes.get(row.id,{})
  if pts.is_empty():continue
  var a:Vector2=pts[row.stop_ids.front()]
  var b:Vector2=pts[row.stop_ids.back()]
  var lane:=Vector2(12.,0.) if absf(a.y-b.y)>absf(a.x-b.x) else Vector2(0.,13.)
  var tone:=WHITE if row.id==active else ORANGE
  draw_line(a,a+lane,tone,2.,true);draw_line(b,b+lane,tone,2.,true)
  draw_dashed_line(a+lane,b+lane,tone,3. if row.id==active else 2.,8.,true,true)
  if row.id==active and station!=next and pts.has(station) and pts.has(next) and bool(live.get("moving",false)):
   var begin:Vector2=pts[station]
   var end:Vector2=pts[next]
   var nose:=begin.direction_to(end)
   var at:=begin.lerp(end,clampf(progress,.08,.92))+lane
   draw_circle(at,10.5,DARK,true,-1,true)
   draw_colored_polygon(PackedVector2Array([at+nose*12.,at-nose*8.+nose.orthogonal()*6.,at-nose*8.-nose.orthogonal()*6.]),WHITE)

func _draw_graph()->void:
 if route_lines.is_empty():return
 var area:=diagram_bounds()
 diagram_layout()
 var active:=str(live.get("line",""))
 var station:=str(live.get("station",""))
 var hopped:=str(live.get("next_station",""))
 var progress:=float(live.get("progress",0.))
 var city:=bool(geometry.get("city",false))
 var seen:Dictionary={}
 for row in route_lines.size():
  var route:Dictionary=route_lines[row]
  var pts:Dictionary=geometry.points[row]
  var ids:Array=route.stop_ids
  var tone:Color=route.color
  for edge:Vector2i in route_edges(route):
   var p:Vector2=pts[ids[edge.x]]
   var q:Vector2=pts[ids[edge.y]]
   draw_line(p,q,Color("263942"),13.,true)
   draw_line(p,q,tone,6. if route.id==active else 4.5,true)
  if not city:
   var edge:Vector2=pts[ids.front()]
   var marker:=edge+Vector2(-39.,-1.) if not geometry.cross or row==0 else edge+Vector2(0.,-24.)
   _card(Rect2(marker-Vector2(18.,10.),Vector2(36.,20.)),DEEP,tone,4)
   _txt(marker+Vector2(-16.,5.),str(route.label),14,32.,tone,HORIZONTAL_ALIGNMENT_CENTER)
 for row in route_lines.size():
  var route:Dictionary=route_lines[row]
  var pts:Dictionary=geometry.points[row]
  for id:String in route.stop_ids:
   var p:Vector2=pts[id]
   var junction:=corridor_count(id)>1
   if junction and geometry.cross and row==1:continue
   if city and seen.has(id):continue
   seen[id]=true
   var is_here:=id==station and (not bool(live.get("moving",false)) or poster_mode)
   if is_here:draw_circle(p,16.,Color("487471"),true,-1,true)
   _dot(p,route.color,junction)
   if schematic_only and id==selected_stop:draw_arc(p,16.,0.,TAU,32,ORANGE,2.,true)
   if is_here:draw_arc(p,14.,0.,TAU,32,WHITE,2.0,true)
   # A shared hub has only one visible dot. Approaching on the vertical
   # line must still illuminate the horizontal row's shared marker.
   var on_route:bool=route.id==active or (junction and (geometry.cross or city) and active in connections[id])
   var is_next:bool=id==hopped and on_route and station!=hopped and bool(live.get("boarded",false))
   if is_next and not is_here:draw_arc(p,9.,0.,TAU,32,ORANGE,1.7,true)
   var placement:=(-1 if not junction else 1) if row==0 or not geometry.cross else 2
   if city:
    var box:Rect2=geometry.label_boxes.get(id,Rect2())
    if box.has_area():_txt(box.position+Vector2(0.,13.),name_of(id),13,box.size.x,WHITE if is_here or junction else DIM)
   else:
    _label_at(p,id,WHITE if is_here or junction else DIM,
     minf(185.,area.size.x/float(maxi(2,route.stop_ids.size()-1))) if placement<2 else 175.,placement)
  if route.id==active and pts.has(station) and pts.has(hopped) and station!=hopped and bool(live.get("moving",false)):
   var a:Vector2=pts[station]
   var b:Vector2=pts[hopped]
   var nose:=a.direction_to(b)
   var at:=a.lerp(b,clampf(progress,.08,.92))
   var glyph:=PackedVector2Array([at+nose*12.,at-nose*8.+nose.orthogonal()*6.,at-nose*8.-nose.orthogonal()*6.])
   draw_circle(at,10.5,DARK,true,-1,true)
   draw_colored_polygon(glyph,WHITE)

 if city and not schematic_only:
  var legend_y:=size.y-46. if poster_mode else panel_rect.end.y-165.
  var x:=32. if poster_mode else panel_rect.position.x+24.
  if route_lines.size()>=6:
   var cols:=_legend_columns()
   var rows:=ceili(float(route_lines.size())/float(cols))
   var space:=size.x-64. if poster_mode else panel_rect.size.x-48.
   var unit:=space/float(cols)
   for i in route_lines.size():
    var route:Dictionary=route_lines[i]
    var cell:=Vector2(x+unit*float(i%cols),legend_y-18.*float(rows-1-i/cols))
    draw_line(cell+Vector2(0.,-5.),cell+Vector2(15.,-5.),route.color,4.,true)
    _txt(cell+Vector2(20.,0.),str(route.label),13,unit-27.,route.color)
  else:
   for route:Dictionary in route_lines:
    var label:=str(route.label)
    var w:=clampf(FONT.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x+28.,65.,156.)
    draw_line(Vector2(x,legend_y-5.),Vector2(x+15.,legend_y-5.),route.color,4.,true)
    _txt(Vector2(x+20.,legend_y),label,13,w-20.,route.color)
    x+=w+9.
 _draw_express(active,station,hopped,progress)

func _draw()->void:
 if route_lines.is_empty():return
 if schematic_only:
  _draw_graph()
  return
 if poster_mode:
  draw_rect(Rect2(Vector2.ZERO,size),DARK)
  draw_rect(Rect2(10.,10.,size.x-20.,size.y-20.),RULE,false,2.)
  _txt(Vector2(32.,43.),"МЕТРО • СХЕМА ЛИНИЙ",26,size.x-64.,INK)
  _draw_graph()
  var caption:=str(live.get("here_label",""))
  var company:=str(live.get("operator_name",""))
  if not company.is_empty():caption+="  ·  "+company
  var terminal:=str(live.get("terminal",""))
  if not terminal.is_empty():caption+="  ·  до "+terminal
  if str(live.get("terminal_reason",""))=="frontier":caption+="  ·  смена состава"
  if not express_variants.is_empty():caption+="  ·  Пунктир: экспресс без промежуточных остановок"
  _txt(Vector2(32.,size.y-26.),caption,17,size.x-64.,DIM)
  return
 draw_rect(Rect2(Vector2.ZERO,size),Color(0.018,0.048,0.062,.76))
 _card(panel_rect,Color(0.052,.107,.136,.97),RULE,16)
 var x:=panel_rect.position.x+24.
 var y:=panel_rect.position.y+31.
 var w:=panel_rect.size.x-48.
 _txt(Vector2(x,y),"ГОРОД  /  ТРАНСПОРТ",15,w-165.,MenuStyle.TEAL)
 _txt(Vector2(x,y+36.),"Метро",30,w-165.,MenuStyle.PAPER)
 var badge:="%d линии  •  %d станций"%[route_lines.size(),stop_by_id.size()]
 if route_lines.size()==1:badge="1 линия  •  %d станций"%stop_by_id.size()
 _txt(Vector2(x+w-(385. if route_lines.size()>=6 else 225.),y+40.),badge,14,225.,DIM,HORIZONTAL_ALIGNMENT_RIGHT)
 draw_line(Vector2(x,y+53.),Vector2(x+w,y+53.),RULE,1.)
 if not is_instance_valid(graph):_draw_graph()
 elif not directory.visible:
  draw_rect(map_clip.get_rect(),Color("0c1920"),true)
  var cols:=_legend_columns()
  var unit:=w/cols
  for i in route_lines.size():
   var route:Dictionary=route_lines[i]
   var cell:=Vector2(x+unit*float(i%cols),panel_rect.end.y-198.+16.*float(i/cols))
   draw_line(cell-Vector2(0.,4.),cell+Vector2(14.,-4.),route.color,4.,true)
   _txt(cell+Vector2(20.,0.),"%d  %s"%[route.number,route.label],12,unit-24.,route.color)
 var foot:=panel_rect.end.y-146.
 draw_line(Vector2(x,foot-12.),Vector2(x+w,foot-12.),RULE,1.)
 var half:=(w-14.)*.53
 _card(Rect2(Vector2(x,foot),Vector2(half,88.)),DEEP,RULE,8)
 _card(Rect2(Vector2(x+half+14.,foot),Vector2(w-half-14.,88.)),DEEP,RULE,8)
 _txt(Vector2(x+14.,foot+23.),str(live.get("here_label","")),16,half-28.,INK)
 _txt(Vector2(x+14.,foot+46.),str(live.get("current_label","")),16,half-28.,TINTS[0])
 _txt(Vector2(x+14.,foot+69.),str(live.get("now","")),15,half-28.,ORANGE if live.get("warning",false) else DIM)
 var sub_x:=x+half+28.
 _txt(Vector2(sub_x,foot+23.),"ПЕРЕСАДКА И ОЖИДАНИЕ",14,w-half-42.,TINTS[1])
 _txt(Vector2(sub_x,foot+46.),str(live.get("transfer_label","")),15,w-half-42.,live.get("transfer_color",INK))
 _txt(Vector2(sub_x,foot+69.),str(live.get("follow","")),14,w-half-42.,DIM)
 var legend:=("Стрелки в круге — переход" if is_instance_valid(graph) else "Двойной значок — пересадка")+"   ·   Белый маркер — ты   ·   Билет действует при пересадке"
 if not express_variants.is_empty():legend="Пунктир — экспресс без остановок · Билет тот же"
 elif not is_instance_valid(graph) and city_ring and str(live.get("terminal_reason",""))=="frontier":legend="Граница территории: выйди и дождись поезда следующей фракции. Билет тот же."
 _txt(Vector2(x,panel_rect.end.y-22.),legend,14,w,DIM)
