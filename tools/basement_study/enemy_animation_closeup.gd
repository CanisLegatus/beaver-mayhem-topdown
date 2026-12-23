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
 await process_frame;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_jpg(out+"/%04d.jpg"%index,.85);index+=1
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
 out=OS.get_cmdline_user_args()[0]
 c=load("res://scripts/basement/sump.gd").new();c.setup(true);root.add_child(c);c.set_physics_process(false);c.paused_input=false
 c.at=Vector2(0,-4);c.yaw=-PI*.5;c._camera()
 var b:Dictionary=c.bots[0]
 var max_lift:=0.;var min_clear:=true;var height_frame:=0
 for i in 36:
  for k in 5:
   c._physics_process(1./60.);await physics_frame
  aim(b);await frame()
  if b.lift>max_lift:max_lift=b.lift;height_frame=index-1
  min_clear=min_clear and c._clear(b.p,.40)
  if b.phase=="wall_run" and b.lift>.9 and i>13:break
 chk(b.wall_seen and max_lift>.7 and b.tilt>1.0 and min_clear,"genuine attached wall traversal above floor")
 print("wall proof frame ",height_frame," lift=",max_lift," roll=",b.tilt)
 var p:Vector2=b.p
 await fire_and_track(b)
 chk(b.hp==1 and p.distance_to(b.p)>.2,"native pulse produced actual displacement")
 await fire_and_track(b)
 chk(b.hp==0 and b.node.visible and c.defeated==1,"corpse persists after articulated knockback")
 chk(b.ragdoll.size()==7 and b.joints.size()==6 and b.ragdoll[0] is RigidBody3D,"7 actual bodies and 6 constrained hinge joints")
 print("corpse position ",b.ragdoll[0].position," leg angular velocities ",b.ragdoll[1].angular_velocity)
 for i in 12:
  for k in 5:
   c._physics_process(1./60.);await physics_frame
  aim(b);await frame()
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
