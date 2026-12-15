extends SceneTree
const Game=preload("res://scripts/game.gd")
const Actor=preload("res://scripts/actor.gd")
const NPC=preload("res://scripts/systems/npc.gd")
const P=preload("res://scripts/visual/actor_proportions.gd")
var checks:=0
var failures:=0
var game
func _initialize()->void:_run.call_deferred()
func _check(ok:bool,what:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL actor proportions: ",what)
func _extent(visual:Sprite2D)->float:
 var size:=P.opaque_bounds(visual.texture).size*visual.scale.abs()
 return maxf(size.x,size.y)
func _centered(visual:Sprite2D)->bool:
 return (visual.offset+P.opaque_bounds(visual.texture).get_center()-visual.texture.get_size()*.5).length()<.02
func _capture(name:String)->void:
 if DisplayServer.get_name()=="headless" or not OS.get_cmdline_user_args().has("--capture"):return
 await process_frame;await RenderingServer.frame_post_draw
 var shot:=root.get_texture().get_image()
 if shot!=null and not shot.is_empty():shot.save_png("/tmp/beaver-"+name+".png")
func _run()->void:
 root.size=Vector2i(1050,590)
 game=Game.new();root.add_child(game)
 await process_frame
 game.start_level(42,8);game.resume();game.sound.muted=true
 var base_at:Vector2=game.player.position
 game.world.process_mode=Node.PROCESS_MODE_DISABLED
 var hero=game.player
 hero.apply_player_look(game.CLASSIC_LOOK)
 _check(is_equal_approx(_extent(hero.visual),84.375) and hero.body_radius==15,"classic hero retains original silhouette size and collision")
 for id in range(1,28):
  hero.apply_player_look(id)
  _check(is_equal_approx(_extent(hero.visual),84.375) and _centered(hero.visual),"unchanged visible extent across outfit "+str(id))
 hero.apply_player_look(game.CLASSIC_LOOK)
 var presented:Array=[]
 for name:String in ["lumberjack","engineer","outcast","outcast_leader","elder","raskolnikov","musk"]:
  var actor=Actor.new()
  actor.setup(game,name,base_at+Vector2((presented.size()-2)*80,-95))
  game.world.add_child(actor)
  _check(actor.visual.texture!=null and is_equal_approx(_extent(actor.visual),P.target_extent(name)) and _centered(actor.visual),"live combat actor "+name)
  if actor.frames.size()==6:
   for i in range(5):
    actor.visual.texture=actor.frames[i];actor._update_visual_size()
    _check(is_equal_approx(_extent(actor.visual),P.target_extent(name)) and _centered(actor.visual),"pose %d of %s"%[i,name])
   actor.visual.texture=actor.frames[0];actor._update_visual_size()
  if name!="elder" and name!="raskolnikov" and name!="musk":presented.append(actor.visual)
  else:actor.hide()
 for identity:String in ["civilian_beaver","civilian_redneck","civilian_spacex","civilian_cook","civilian_worker","district_frontier/beaver_resident","district_hamlet/agafya","district_hamlet/stepan","district_outcast/resident","district_outcast/resident_seer"]:
  var resident=NPC.new();resident.setup(game,"trump",base_at+Vector2((posmod(presented.size()-4,5)-2)*90,94+float(floori((presented.size()-4)/5.0))*95.0))
  resident.set_art(identity);game.world.add_child(resident)
  _check(resident.visual.texture!=null and is_equal_approx(_extent(resident.visual),P.BASE) and _centered(resident.visual),"live civilian "+identity)
  presented.append(resident.visual)
 _check(P.target_extent("elder")>2.0*P.BASE and P.target_extent("raskolnikov")>2.0*P.BASE,"world boss silhouettes remain exceptional")
 await _capture("actor-proportions-after")
 for i in presented.size():
  var v:Sprite2D=presented[i]
  var size:=96.0/v.texture.get_width() if i<4 else 68.0/maxf(v.texture.get_width(),v.texture.get_height())
  if i==3:size*=1.28
  v.scale=Vector2.ONE*size;v.offset=Vector2.ZERO
 await _capture("actor-proportions-before")
 game.queue_free();await process_frame
 print("Actor proportions: %d checks, %d failures."%[checks,failures])
 quit(1 if failures>0 else 0)
