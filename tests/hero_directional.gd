extends SceneTree
# Integrated input replay. The real game reads the ordinary movement controller.
const Game=preload("res://scripts/game.gd")
const Turn=preload("res://scripts/equipment/hero_turn.gd")
const NAMES:=["S","SE","E","NE","N","NW","W","SW"]
class TestGame extends Game:
 func save_game():return
 func load_game(_n:bool=false):return
var g
var cap:=""
var checks:=0
var bad:=0
var movie_index:=0
var hero_frames:Dictionary={}
func ck(v:bool,msg:String):
 checks+=1
 if not v:bad+=1;printerr("FAIL "+msg)
 else:print("PASS ",msg)
func _initialize():run.call_deferred()
func image_capture(name:String):
 if cap.is_empty() or DisplayServer.get_name()=="headless":return
 await RenderingServer.frame_post_draw
 var im:=root.get_texture().get_image()
 if im.save_png(cap.path_join(name+".png"))!=OK:bad+=1;printerr("screenshot write")
func run():
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--capture-dir="):cap=arg.trim_prefix("--capture-dir=")
 root.size=Vector2i(960,540);root.content_scale_size=root.size
 g=TestGame.new();root.add_child(g)
 var dl:=Time.get_ticks_msec()+150000
 while (not is_instance_valid(g.player) or g.mode=="loading") and Time.get_ticks_msec()<dl:await process_frame
 if not is_instance_valid(g.player):ck(false,"world30 player boot");quit(2);return
 g.sound.muted=true;g.immortal=true;g.resume()
 ck(g.level.model.world_pack.layout_id=="world30-s60-g12-district-identity-v7","production V7 boot")
 var only_classic:=true
 for i in 200:
  if g.draw_player_look()!=4:only_classic=false
 ck(only_classic,"200 new roulette draws only classic")
 g.show_screen("menu");g.pending_look_id=21;g.open_family_roulette()
 ck(g.roulette.winner_id==4,"stock wheel actually lands on standard ID")
 g.roulette.cancelled.emit();g.resume()
 var p=g.player;var av=p.kit_avatar
 ck(g.player_look_id==4,"classic character in world")
 ck(p.body_radius==15.,"collision preserved")
 g.camera.position_smoothing_enabled=false;g.camera.zoom=Vector2.ONE*1.52
 var origin:Vector2=Vector2(40950,102050)
 p.position=origin;g.level.stream_at(origin,true);g.camera.reset_smoothing()
 await physics_frame;await physics_frame
 # Choose a walkable native street patch without dropping physics.
 var query:=PhysicsShapeQueryParameters2D.new();var shape:=CircleShape2D.new();shape.radius=148.
 query.shape=shape;query.collision_mask=1;query.exclude=[p.get_rid()]
 var found:=false
 for ring in range(0,8):
  for j in range(16):
   var pos:Vector2=origin+Vector2.RIGHT.rotated(j*TAU/16.)*ring*90.
   query.transform=Transform2D(0.,pos)
   if p.get_world_2d().direct_space_state.intersect_shape(query,1).is_empty():
    origin=pos;found=true;break
  if found:break
 print("ORIGIN ",origin," broad=",found)
 g.controls.left_id=0
 for i in 8:
  p.position=origin;p.locomotion.velocity=Vector2.ZERO;p.velocity=Vector2.ZERO
  g.controls.movement=Turn.BEARINGS[i]
  var before:Vector2=p.position;var frames:Dictionary={}
  for k in 18:
   await physics_frame
   await physics_frame
   frames[av.hero_turn.frame]=true
   if k==11:await image_capture("direction-%d"%i)
   # Matched-direction stills are measured separately from the continuous run.
  ck(p.position.distance_to(before)>24 and av.hero_turn.bearing==i,"real locomotion "+NAMES[i])
  ck(abs(av.rotation)<.001 and abs(p.visual.rotation)<.001,"upright "+NAMES[i])
  ck(frames.size()>=4,"contact cycle "+NAMES[i])
 if not cap.is_empty() and DisplayServer.get_name()!="headless":
  # One uninterrupted movement reel; opposite travel legs keep the loop local.
  # Reset only before recording, never inside this replay.
  p.position=origin;p.locomotion.velocity=Vector2.ZERO;p.velocity=Vector2.ZERO
  g.camera.reset_smoothing()
  for i in [2,6,0,4,1,5,3,7]:
   g.controls.movement=Turn.BEARINGS[i]
   for k in 22:
    await physics_frame;await physics_frame
    await image_capture("film-%03d"%movie_index);movie_index+=1
 g.controls.movement=Vector2.ZERO
 for k in 14:await physics_frame
 ck(av.hero_turn.frame==0,"no foot skating while stopped")
 g.equipment.combat=true;g.equipment.select_classic();g.equipment.coat=1;g.equipment.hat=2
 p.position=origin;g.controls.movement=Vector2.RIGHT;g.controls.right_id=1;g.controls.aiming=Vector2.UP
 for k in 12:await physics_frame
 ck(av.hero_turn.legs!=av.hero_turn.upper,"aim at independent bearing while strafing")
 await image_capture("combat")
 g.controls.movement=Vector2.ZERO;g.controls.aiming=Vector2.LEFT
 for k in 12:await physics_frame
 ck(av.hero_turn.upper==6 and g.equipment.held_id()=="classic_log","stationary aimed modular classic")
 await image_capture("combat-still")
 g.equipment.combat=false;g.equipment.coat=2;g.equipment.hat=3
 await physics_frame;await physics_frame
 ck(g.equipment.held_id()=="","holster immediately clears held item")
 await image_capture("coat-pilot")
 ck(av.visible and not p.visual.visible,"only one hero visible")
 # Character skin selection remains migration-friendly without deleting the roster.
 g.set_player_look(9);ck(p.outfit_texture!=null,"old saved appearance remains readable")
 g.set_player_look(4);ck(p.outfit_texture==null,"restore standard appearance")
 print("HERO_RESULT ",checks-bad,"/",checks)
 quit(0 if bad==0 else 1)
