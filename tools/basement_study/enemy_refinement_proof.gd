extends SceneTree
# Original real home entry. Deterministic gameplay inputs; capture every rendered frame.
const Game=preload("res://scripts/game.gd")
const Tap=preload("res://tests/field_hud_tap.gd")
var c;var out:String;var index:=0;var bad:=0;var checks:=0
func _initialize():run.call_deferred()
func chk(n:bool,s:String):
 print("REFINEMENT ",s," => ",n);checks+=1
 if not n:bad+=1
func frame():
 await process_frame
 if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
 if DisplayServer.get_name()!="headless":root.get_texture().get_image().save_jpg(out+"/%04d.jpg"%index,.85)
 index+=1
func segment(t:float,heading:float,look:float,move:Vector2):
 var n:=ceili(t*12.);var from_angle:float=c.yaw;var from_pitch:float=c.pitch
 for i in n:
  var f:=minf(float(i+1)/minf(8.,n),1.);f=f*f*(3.-2.*f)
  c.yaw=lerp_angle(from_angle,heading,f);c.pitch=lerpf(from_pitch,look,f)
  c.stick=move
  for k in 5:
   c._physics_process(1./60.);await physics_frame
  await frame()
 c.stick=Vector2.ZERO
func aim(bot:Dictionary):
 var diff:Vector3=bot.node.to_global(Vector3(0,.35,0))-c.cam.position
 c.yaw=atan2(-diff.x,-diff.z);c.pitch=asin(diff.normalized().y);c._camera()
func fire_and_track(b:Dictionary):
 aim(b);await Tap.tap(c.find_child("Pulse",true,false))
 for i in 12:
  for k in 5:
   c._physics_process(1./60.);await physics_frame
  aim(b);await frame()
func run():
 out=OS.get_cmdline_user_args()[0];var g:=Game.new();root.add_child(g);await process_frame
 g.start_level(42,8);g.resume();g.sound.muted=true;g.set_immortal(true);g.player.position=g.level.home_site.door;g.level.stream_at(g.player.position,true)
 for i in 7:await physics_frame
 await Tap.tap(g.view.hud.interact);var room=g.home_room
 room.restore_standing(room.cell_center(room.CELLAR_HATCH),Vector2.DOWN)
 for i in 5:await process_frame
 await Tap.tap(g.view.hud.interact);c=room.cellar
 c.set_physics_process(false);c.paused_input=false
 chk(is_instance_valid(c) and not c._los(c.at,c.bots[0].p) and not c._los(c.at,c.bots[1].p),"two hidden enemies after actual home entry")
 await segment(.5,0.,-.06,Vector2.ZERO)
 await segment(2.85,0.,-.06,Vector2.UP)
 await segment(.7,-1.47,-.08,Vector2.ZERO)
 var b:Dictionary=c.bots[0]
 var max_lift:=0.;var max_tilt:=0.;var min_clear:=true;var height_frame:=0
 for i in 36:
  for k in 5:
   c._physics_process(1./60.);await physics_frame
  aim(b);await frame()
  if b.lift>max_lift:max_lift=b.lift;height_frame=index-1
  min_clear=min_clear and c._clear(b.p,.40);max_tilt=maxf(max_tilt,b.tilt)
  if b.phase=="wall_run" and b.lift>.9 and b.tilt>1.0:break
 chk(b.wall_seen and max_lift>.7 and max_tilt>1.0 and min_clear,"genuine attached wall traversal above floor")
 print("wall proof frame ",height_frame," lift=",max_lift," roll=",b.tilt)
 var p:Vector2=b.p
 await fire_and_track(b)
 chk(b.hp==1 and p.distance_to(b.p)>.2,"native pulse produced actual displacement")
 await fire_and_track(b)
 chk(b.hp==0 and b.node.visible and c.defeated==1 and b.ragdoll.size()==7 and b.joints.size()==6,"corpse persists after articulated knockback")
 print("corpse position ",b.ragdoll[0].position," hinge count ",b.joints.size())
 # Second enemy still accessible. Back to corridor, head north.
 await segment(2.55,-PI*.5,-.05,Vector2.UP)
 await segment(.7,0.,-.10,Vector2.ZERO)
 await segment(1.05,0.,-.12,Vector2.UP)
 var d:Dictionary=c.bots[1]
 for i in 8:
  for k in 5:
   c._physics_process(1./60.);await physics_frame
  aim(d);await frame()
 await fire_and_track(d);await fire_and_track(d)
 chk(c.defeated==2 and c.health>0,"two enemies beaten with native button while keeping health")
 print("REFINEMENT SUMMARY ",checks," checks, ",bad," failures; frames ",index," hp ",c.health)
 quit(0 if bad==0 else 1)
