extends SceneTree
const S=preload("res://scripts/basement/sump.gd")
const Kit=preload("res://scripts/equipment/kit.gd")
class SharedFixture extends Node:
 var equipment=Kit.new()
 var cellar
 func shared_3d_field_room():return cellar
 func move_input()->Vector2:return Vector2.ZERO
var bad:=0
func _initialize():run.call_deferred()
func check(v:bool,msg:String):
 print("CLASSIC ",msg,": ",v)
 if not v:bad+=1
func snap(name:String):
 if DisplayServer.get_name()=="headless":return
 await process_frame;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_jpg(OS.get_cmdline_user_args()[0]+"/"+name+".jpg",.94)
func run():
 var c=S.new();c.setup(false,42);root.add_child(c);await process_frame
 c.set_physics_process(false);c.paused_input=false;c.interact()
 for i in 1000:
  c._physics_process(1./60.)
  if not c.lift_mode:break
  if i%6==0:await process_frame
 check(not c.lift_mode,"lift ready")
 var fake=SharedFixture.new();root.add_child(fake);fake.cellar=c;c.observe_game=fake;c._camera()
 check(not c.held.visible and not c.fire() and c.cooldown==0.,"peaceful hides mesh and cannot attack")
 fake.equipment.combat=true;fake.equipment.classic_selected=false;c._camera()
 check(not c.held.visible and not c.fire() and c.cooldown==0.,"unsupported relic cannot borrow classic model or attack")
 fake.equipment.select_classic();c._camera()
 check(c.held.visible and c.held.mesh==c.CLASSIC_MODEL and c.field_held_id()==Kit.CLASSIC_ID,"exact same Sculta held mesh as station")
 await snap("01-poleno-held")
 var b:Dictionary=c.bots[0];c.at=b.p+Vector2(0,1.55)
 c._camera();var d:Vector3=b.node.to_global(Vector3(0,.35,0))-c.cam.position
 c.yaw=atan2(-d.x,-d.z);c.pitch=asin(d.normalized().y);c._camera()
 var hp:int=b.hp
 check(c.fire() and b.hp==hp-1,"unchanged one-hit damage")
 check(c.log_fx.visible and c.log_fx.mesh==c.LOG_MODEL,"actual shared wood mesh, no electric arc")
 var before:Vector3=c.log_fx.position
 c._advance_log(c.log_duration*.48)
 check(c.log_fx.visible and c.log_fx.position.distance_to(before)>.1,"visible log travels through scene")
 await snap("02-poleno-flight")
 c._advance_log(c.log_duration)
 check(not c.log_fx.visible and c.spark_fx.visible,"same slot hides and actual impact appears")
 c.cooldown=0.;c._camera();check(c.fire() and b.hp==0 and b.has("ragdoll") and c.defeated==1,"second shot maintains existing ragdoll and damage")
 await snap("03-impact")
 c.observe_game=null;fake.queue_free();c.queue_free();await process_frame;await process_frame;await process_frame
 quit(1 if bad>0 else 0)
