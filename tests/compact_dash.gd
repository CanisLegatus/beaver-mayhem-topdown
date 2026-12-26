extends SceneTree
const Game=preload("res://scripts/game.gd")
const Loader=preload("res://scripts/world/experiment_loader.gd")
class AuditGame extends Game:
 func save_game():return
 func load_game(_slot:bool=false):return
var g
var h
var errors:=0
var count:=0
var capture_dir:=""
func ck(ok:bool,what:String):
 count+=1
 if not ok:errors+=1;printerr("FAIL "+what)
 else:print("PASS "+what)
func _initialize():run.call_deferred()
func tap(p:Vector2):
 for down in [true,false]:
  var e:=InputEventScreenTouch.new();e.index=6;e.position=p;e.pressed=down;root.push_input(e,true)
func refresh():
 g.view.refresh_values();h.refresh(0);g.camera.force_update_scroll()
 for i in 3:await process_frame
func snap(name:String):
 if DisplayServer.get_name()=="headless" or capture_dir.is_empty():return
 await RenderingServer.frame_post_draw
 ck(root.get_texture().get_image().save_png(capture_dir.path_join(name+".png"))==OK,"native frame "+name)
func run():
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--capture-dir="):capture_dir=arg.trim_prefix("--capture-dir=")
 root.size=Vector2i(1280,576);root.content_scale_size=root.size
 g=AuditGame.new();root.add_child(g)
 var deadline=Time.get_ticks_msec()+150000
 while (g.level==null or g.mode=="loading") and Time.get_ticks_msec()<deadline:await process_frame
 if not is_instance_valid(g.player):quit(2);return
 g.resume()
 ck(g.level.model.world_pack.layout_id=="world30-s60-g12-district-identity-v7","normal new world boots")
 if not is_instance_valid(g.player):quit(2);return
 g.world.process_mode=Node.PROCESS_MODE_DISABLED;g.set_process(false);g.view.set_process(false)
 g.player.position=Vector2(40950,102050);g.camera.position_smoothing_enabled=false;g.camera.zoom=Vector2.ONE*.85;g.camera.reset_smoothing();g.level.stream_at(g.player.position,true)
 h=g.view.hud;await refresh()
 ck(not g.equipment.combat,"peaceful mode")
 ck(not g.player.visual.visible and g.player.kit_avatar.visible,"modular player instead of baked gun")
 await snap("01-peace")
 var a=h.arc
 tap(a.get_global_transform()*a.centers.mode);await refresh()
 ck(g.equipment.combat,"tap selects combat")
 for i in 3:
  var d:float=a.centers["s%d"%i].distance_to(a.centers["s%d"%(i+1)])
  ck(abs(d-a.centers.s0.distance_to(a.centers.s1))<.1,"equal arc spacing "+str(i))
 await snap("02-combat")
 var s=g.strategy.state;var t=h.territory
 var source=""
 for other in s.territories.values():
  if other.id!=t.id and other.owner==t.owner and other.id!="frontier" and not s.logistics.route(other.control,t.control,t.owner).is_empty():source=other.id;break
 var op=s.reinforce(source,t.id,t.owner,4) if source!="" else ""
 ck(op!="","real reinforcement dispatched")
 if op!="":
  for i in 50:
   s.advance(0.3)
   h.refresh(0.)
   if not h.incoming.is_empty() and is_finite(h.incoming_eta):break
 await refresh()
 ck(not h.incoming.is_empty(),"HUD selects local reinforcement")
 await snap("03-reinforcement")
 tap(h.detail_button.get_global_rect().get_center());await refresh();ck(h.expanded,"actual dashboard tap opens summary");await snap("04-details")
 tap(h.detail_button.get_global_rect().get_center());await refresh();ck(not h.expanded,"tap dismisses summary")
 root.size=Vector2i(960,540);root.content_scale_size=root.size;await refresh()
 ck(h.battle_card.end.x<h.map_button.position.x,"compact 16:9 top bar clearance")
 for key in ["s0","s1","s2","s3","primary","mode","kit"]:
  ck(a.hit(a.centers[key])==key,"correct hit "+key)
 await snap("05-16x9")
 ck(h.map_button.size==Vector2(44,44),"compact actual map button")
 ck(h.map_points.is_empty(),"no minimap cache generated")
 tap(h.map_button.get_global_rect().get_center());await refresh()
 ck(g.mode=="map","actual map opens by touch")
 ck(not h.visible,"HUD hides on the full map")
 await snap("06-map")
 g.resume();await refresh();ck(h.visible,"HUD restores after map")
 print("RESULT ",count-errors,"/",count);quit(1 if errors else 0)
