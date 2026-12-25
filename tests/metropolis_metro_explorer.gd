extends SceneTree
const Game=preload("res://scenes/main.tscn")
const MetroMap=preload("res://scripts/transit/metro_map.gd")
var failures:=0
var checks:=0
func _initialize():run.call_deferred()
func check(ok:bool,label:String):
 checks+=1
 if not ok:failures+=1
 print("PASS " if ok else "FAIL ",label)
func run():
 root.size=Vector2i(960,540)
 var g=Game.instantiate();root.add_child(g)
 var end:=Time.get_ticks_msec()+60000
 while (g.level==null or g.mode=="loading") and Time.get_ticks_msec()<end:await process_frame
 if g.level==null or g.mode=="loading":quit(1);return
 var panel:=Control.new();root.add_child(panel);panel.size=Vector2(960,540)
 var map:=MetroMap.new();map.setup(g.transit_network);panel.add_child(map);map.open_view()
 await process_frame
 check(map.stop_by_id.size()==33 and map.route_lines.size()>=6,"Metropolis loads the complete real metro network")
 check(map.map_clip.clip_contents and map.buttons.all(func(b):return b.size.y>=48. and map.panel_rect.encloses(b.get_rect())),"map controls fit and clip the viewport")
 var rows:=map.directory.get_child(0)
 check(rows.get_child_count()==33 and rows.get_children().all(func(b):return b.text.length()>3 and b.custom_minimum_size.y>=48.),"all 33 station names have full, touchable rows")
 var interchange:=""
 for id:String in map.stop_by_id:
  if map.corridor_count(id)>1:interchange=id;break
 check(not interchange.is_empty() and rows.get_children().any(func(b):return b.text.begins_with(map.name_of(interchange)+" ") and b.text.ends_with("пересадка")),"physical interchanges have a named directory entry")
 map.buttons[1].pressed.emit()
 check(map.scale_factor>1. and map.graph.size.x>map.map_clip.size.x,"zoom enlarges the actual clipped diagram")
 var v:=map.map_clip.get_rect().get_center()
 for i in 2:
  var touch:=InputEventScreenTouch.new()
  touch.index=i;touch.position=v+Vector2(-30. if i==0 else 30.,0.);touch.pressed=true
  map._gui_input(touch)
 var drag:=InputEventScreenDrag.new();drag.index=1;drag.position=v+Vector2(60.,0.)
 var zoom:=map.scale_factor
 map._gui_input(drag)
 check(map.scale_factor>zoom,"two-finger pinch zooms")
 map.buttons[3].pressed.emit()
 check(map.directory.visible and not map.map_clip.visible,"directory replaces the chart, not gameplay")
 map.station_search.text="нет-такой-станции"
 map.station_search.text_changed.emit(map.station_search.text)
 check(map.station_empty.visible and not rows.get_children().any(func(b):return b.visible),"search reports no matching station")
 map.station_search.text=" "+map.name_of(interchange).to_upper()+" "
 map.station_search.text_changed.emit(map.station_search.text)
 check(not map.station_empty.visible and rows.get_children().any(func(b):return b.visible and b.text.begins_with(map.name_of(interchange)+" ")),"search is case-insensitive and trims whitespace")
 for b:Button in rows.get_children():
  if b.visible and b.text.begins_with(map.name_of(interchange)+" "):b.pressed.emit();break
 check(not map.directory.visible and map.map_clip.visible and map.graph.selected_stop==interchange,"selecting a name focuses and highlights the station on the diagram")
 map.buttons[2].pressed.emit()
 check(map.scale_factor==1. and map.shift.is_zero_approx(),"overview resets zoom and pan")
 var closed:=[]
 map.dismissed.connect(func():closed.append(true))
 map.dismiss_button.pressed.emit()
 check(closed.size()==1,"existing close action preserved")
 print("METROPOLIS_METRO_EXPLORER ",checks," checks, ",failures," failures")
 quit(0 if not failures else 1)
