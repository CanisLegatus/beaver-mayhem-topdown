extends SceneTree
const Game=preload("res://scripts/game.gd")
const Loader=preload("res://scripts/world/experiment_loader.gd")
class AuditGame extends Game:
 func _boot_fixed_world()->void:
  var r=Loader.new().prepare_fixed(true)
  start_level(60,12,false,{},r);resume()
var failures:=0
func check(ok:bool,msg:String):
 print("RUNTIME ",ok," ",msg)
 if not ok:failures+=1
func _initialize():run.call_deferred()
func run():
 root.size=Vector2i(1280,576)
 var g:=AuditGame.new();root.add_child(g);g.sound.muted=true;g.set_immortal(true)
 var s=g.strategy.state
 var camp:Dictionary=s.territories.frontier.camps.values()[0]
 var spot:=Vector2(camp.position)+Vector2(0,1000)
 g.player.position=spot;g.camera.position_smoothing_enabled=false;g.camera.reset_smoothing();g.camera.force_update_scroll()
 g.level.stream_at(spot,true);g.strategy.update_simulation_locality()
 for i in 12:await process_frame
 var first:Dictionary={}
 for u in g.strategy.soldiers.values():
  if is_instance_valid(u) and u.operation_id=="frontier-pack":
   first[u.strategic_id]=u.position
 check(not first.is_empty(),"natural camp bodies streamed outside view")
 check(g.strategy.soldiers.values().filter(func(a):return is_instance_valid(a) and a.operation_id=="frontier-pack").all(func(a):return a.faction=="outcast"),"actual body identities outcast")
 # Move observer into the same local area but outside the 300-unit camp defense.
 g.player.position=Vector2(camp.position)+Vector2(420,0);g.camera.reset_smoothing();g.camera.force_update_scroll();g.level.stream_at(g.player.position,true)
 var previous={}
 var visible_births:=0;var visible_losses:=0
 for a in g.strategy.soldiers.values():
  if is_instance_valid(a) and a.operation_id=="frontier-pack":previous[a.strategic_id]=a.position
 for i in 240:
  await physics_frame
  var current={}
  for a in g.strategy.soldiers.values():
   if not is_instance_valid(a) or a.operation_id!="frontier-pack" or a.dead:continue
   current[a.strategic_id]=a.position
   if not previous.has(a.strategic_id) and g.level.spawn_in_view(a.position,g.player.position):visible_births+=1
  for id in previous:
   if not current.has(id) and g.level.spawn_in_view(previous[id],g.player.position):visible_losses+=1
  previous=current
 print("VISIBLE lifecycle new=",visible_births," disappear=",visible_losses)
 check(visible_births==0 and visible_losses==0,"no visible birth or disappearance during patrol observation")
 if DisplayServer.get_name()!="headless" and not OS.get_environment("BEAVER_CAMP_CAPTURE").is_empty():
  await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_png(OS.get_environment("BEAVER_CAMP_CAPTURE").path_join("camp-patrol.png"))
 var count:=0;var moved:=0;var hostile:=0
 for a in g.strategy.soldiers.values():
  if not is_instance_valid(a) or a.operation_id!="frontier-pack":continue
  count+=1
  if first.has(a.strategic_id) and a.position.distance_to(first[a.strategic_id])>30:moved+=1
  if a.combat_target==g.player:hostile+=1
 print("ACTORS camp=",camp.id," pos=",camp.position," first=",first.size()," present=",count," moved=",moved," hostile outside=",hostile)
 check(moved>0,"same actual patrol bodies move")
 check(count<=12,"bounded live bodies")
 check(hostile==0,"outside camp no player aggression")
 g.player.position=Vector2(camp.position)+Vector2(0,110);g.camera.reset_smoothing();g.camera.force_update_scroll();g.level.stream_at(g.player.position,true)
 for i in 30:await physics_frame
 hostile=0
 for a in g.strategy.soldiers.values():
  if is_instance_valid(a) and a.operation_id=="frontier-pack" and a.combat_target==g.player:hostile+=1
 print("camp inside targets=",hostile)
 check(hostile>0,"camp responds to player entering close range")
 if DisplayServer.get_name()!="headless" and not OS.get_environment("BEAVER_CAMP_CAPTURE").is_empty():
  await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_png(OS.get_environment("BEAVER_CAMP_CAPTURE").path_join("camp-native.png"))
 print("RESULT errors=",failures)
 g.level.model.investigation.model=null
 quit(int(failures>0))
