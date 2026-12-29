extends SceneTree
# Same packed release map as the Android game. Open live HUD map and measure
# actual visible service refresh, then compare against public full-index API.
const Game=preload("res://scripts/game.gd")
const Signs=preload("res://scripts/strategy/atlas_service_markers.gd")
const Live=preload("res://scripts/strategy/live_map.gd")
const Tap=preload("res://tests/field_hud_tap.gd")
func _initialize():run.call_deferred()
func run():
 var g=Game.new();root.add_child(g)
 var end:=Time.get_ticks_msec()+120000
 while (not is_instance_valid(g.player) or g.mode=="loading") and Time.get_ticks_msec()<end:await process_frame
 if not is_instance_valid(g.player):printerr("STARTUP FAILED");quit(2);return
 if g.level.model.generation!=12 or g.level.model.chunk_count!=257:printerr("Run with -- --world-30x-metropolis --north-coast-preview");quit(2);return
 g.resume();g.sound.muted=true;g.set_immortal(true)
 await process_frame;await Tap.tap(g.view.hud.map_button)
 await process_frame;await process_frame
 var maps=g.view.panel.get_children().filter(func(n):return n.get_script()==Live)
 if maps.size()!=1 or g.mode!="map":printerr("LIVE MAP FAILED");quit(2);return
 var a=maps[0].atlas
 var expected:={}
 for row:Dictionary in Signs.collect(g):
  if row.visible:expected[row.id]=row
 var times:Array[int]=[]
 for i in 12:
  var start:=Time.get_ticks_usec()
  a.refresh_services(g)
  times.append(Time.get_ticks_usec()-start)
  if a.services!=expected:printerr("SERVICE PARITY FAILED");quit(1);return
 times.sort()
 print("R27_ATLAS actual_Godot_hud mode=",g.mode," known=",g.level.explored.size()," visible=",expected.size()," registry lots=",g.building_portals._lot_refs.size()," ms p50/p95=",times[5]/1000.,"/",times[11]/1000.," 12/12 parity")
 g.queue_free();await process_frame;quit()
