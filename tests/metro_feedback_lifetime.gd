extends "res://tests/district_pilot_walk.gd"
func _run()->void:
 Input.emulate_mouse_from_touch=true;root.size=Vector2i(960,540)
 g=Game.new();game=g;root.add_child(g);await process_frame
 while g.level==null or g.mode=="loading":await process_frame
 g.resume();g.sound.muted=true
 var stop:Dictionary={}
 for row in g.transit_network.stops:
  if row.mode=="metro":stop=row;break
 var door:Vector2=stop.get("street_entrance",stop.position)
 g.player.position=door;g.level.stream_at(door,true);g.camera.reset_smoothing();g.camera.force_update_scroll();g.external_action_age=0.
 await _frames()
 var baseline:=Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
 for visit in 3:
  await _tap(g.view.hud.transit_button,"ordinary station entry "+str(visit+1));await _frames()
  _check(g.mode=="station","native station mounted")
  if g.mode!="station":quit(1);return
  station=g.separated
  var nodes:Array=[station.gallery.platform,station.gallery.station_art.near,station.gallery.station_art.far,station.gallery.station_art.entrance,station.gallery.station_atelier.holder]
  nodes.append(station.feedback.weapon);nodes.append(station.feedback.edge)
  nodes.append_array(station.feedback.pool)
  _check(station.feedback.pool.size()==16,"bounded 16-slot effect pool")
  var ids:Array=[]
  for node in nodes:
   _check(node.is_inside_tree() and node.get_parent()!=null,"actual station parents the preconstructed Node3D")
   ids.append(node.get_instance_id())
  g._close_separate();await _frames();await _frames()
  for id in ids:_check(instance_from_id(id)==null,"station close releases exact owned node")
  var current:=Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
  print("VISIT ",visit+1," orphan count=",current," baseline=",baseline)
  _check(current<=baseline,"no orphan count growth after real station visit")
 print("REPEATED VISITS ",checks," checks, ",failures," failures");quit(failures)
