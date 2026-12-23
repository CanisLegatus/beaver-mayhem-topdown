extends SceneTree
func _initialize()->void:_test.call_deferred()
func _test()->void:
 var base:=Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
 var metro=load("res://scripts/transit/metro_station.gd").new()
 var nodes:Array=[metro.gallery.platform,metro.gallery.station_art.near,metro.gallery.station_art.far,metro.gallery.station_art.entrance,metro.gallery.station_atelier.holder]
 var orphan_ids:Array=[]
 for n in nodes:
  print("FIXTURE node ",n.get_class()," id=",n.get_instance_id()," parent=",n.get_parent())
  if n.get_parent()==null:orphan_ids.append(n.get_instance_id())
 print("Orphans with unmounted station=",Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)-base)
 metro.free()
 await process_frame
 var left:=Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)-base
 print("After unmounted station free: ",left," orphan IDs ",orphan_ids)
 for id in orphan_ids:
  var n=instance_from_id(id)
  if is_instance_valid(n):n.free()
 await process_frame
 print("After freeing only orphan fixture nodes: ",Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)-base)
 quit(0 if left==5 and Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)==base else 1)
