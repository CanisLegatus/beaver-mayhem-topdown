extends SceneTree
# Deterministic recording through the real native home -> hatch -> first person UI.
# Framebuffer is captured unchanged. The camera target is interpolated, not cut.
const Game=preload("res://scripts/game.gd")
const Tap=preload("res://tests/field_hud_tap.gd")
var c;var out:String;var index:=0
func _initialize():run.call_deferred()
func frame():
 await process_frame;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_jpg(out+"/%04d.jpg"%index,.88);index+=1
func segment(time:float,heading:float,look:float,move:Vector2):
 var n:=ceili(time*12.);var from_angle:float=c.yaw;var from_pitch:float=c.pitch
 for i in n:
  var f:=minf(float(i+1)/minf(13.,n),1.);f=f*f*(3.-2.*f)
  c.yaw=lerp_angle(from_angle,heading,f);c.pitch=lerpf(from_pitch,look,f)
  c.stick=move
  for k in 5:c._physics_process(1./60.)
  await frame()
 c.stick=Vector2.ZERO
func aim(bot:Dictionary):
 var diff:Vector3=bot.node.position+Vector3.UP*.43-c.cam.position;var angle:=atan2(-diff.x,-diff.z);var up:=asin(diff.normalized().y)
 await segment(.5,angle,up,Vector2.ZERO)
func run():
 out=OS.get_cmdline_user_args()[0];var g:=Game.new();root.add_child(g);await process_frame
 g.start_level(42,8);g.resume();g.sound.muted=true;g.set_immortal(true);g.player.position=g.level.home_site.door;g.level.stream_at(g.player.position,true)
 for i in 7:await physics_frame
 await Tap.tap(g.view.hud.interact);var room=g.home_room
 room.restore_standing(room.cell_center(room.CELLAR_HATCH),Vector2.DOWN)
 for i in 5:await process_frame
 for i in 8:await frame()
 await Tap.tap(g.view.hud.interact);c=room.cellar
 c.set_physics_process(false);c.paused_input=false
 await segment(.8,-.045,-.06,Vector2.ZERO)
 await segment(2.85,0.,-.06,Vector2.UP)
 await segment(.96,-1.47,-.095,Vector2.ZERO)
 await aim(c.bots[0]);await Tap.tap(c.find_child("Pulse",true,false));await segment(.45,c.yaw,c.pitch,Vector2.ZERO)
 await aim(c.bots[0]);await Tap.tap(c.find_child("Pulse",true,false));await segment(.45,c.yaw,c.pitch,Vector2.ZERO)
 await segment(2.60,-PI*.5,-.05,Vector2.UP)
 await segment(.85,-.03,-.078,Vector2.ZERO)
 await segment(1.05,0.,-.12,Vector2.UP)
 await aim(c.bots[1]);await Tap.tap(c.find_child("Pulse",true,false));await segment(.49,c.yaw,c.pitch,Vector2.ZERO)
 await aim(c.bots[1]);await Tap.tap(c.find_child("Pulse",true,false));await segment(.86,c.yaw,c.pitch,Vector2.ZERO)
 print("CLIP ",index," native frames  /  foes ",c.defeated," health ",c.health)
 quit(0 if c.defeated==2 else 1)
