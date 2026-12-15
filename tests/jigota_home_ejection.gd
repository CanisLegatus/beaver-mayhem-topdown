extends SceneTree

const Game=preload("res://scripts/game.gd")
const ActivityAwait=preload("res://tests/activity_await.gd")
const House=preload("res://scripts/home/state.gd")
var checks:=0
var failures:=0
func _initialize()->void:_run.call_deferred()
func check(ok:bool,what:String)->void:
 checks+=1
 if not ok:
  failures+=1
  push_error(what)

func _run()->void:
 var game=Game.new()
 root.add_child(game)
 await process_frame
 game.start_level(42,1);game.resume();game.sound.muted=true
 game.player.position=game.level.home_site.door;game.level.stream_at(game.player.position,true)
 await physics_frame;await physics_frame
 game.interact()
 var room=game.home_room
 if room==null:
  check(false,"Real house entry");quit(1);return
 room.avatar=room.cell_center(House.JIGOTA_GATE)-Vector2(13,0)
 game.interact()
 await ActivityAwait.mounted(game,"jigota_trial")
 if game.jigota_trial==null:
  check(false,"Real Jigota entry");quit(1);return
 var trial=game.jigota_trial
 trial.cancel()
 await process_frame;await process_frame
 check(game.mode=="home" and room.jigota_eject_left==0.0 and room.jigota_impact_left==0.0,"Early cancellation returns without an impact")
 game.interact()
 await ActivityAwait.mounted(game,"jigota_trial")
 var failed=game.jigota_trial
 if failed==null:
  check(false,"Real Jigota re-entry");quit(1);return
 var charge:float=game.jigota_charge.expires_at
 failed.remaining=0;failed.phase=failed.REWIND
 failed._finish(false)
 await process_frame;await process_frame
 check(game.mode=="home" and (room.jigota_eject_left>0.0 or room.jigota_impact_left>0.0),"Exhausted third miss drives actual house ejection callback")
 check(game.jigota_charge.expires_at==charge,"Failed trial does not give back Jigota charge")
 var launch:Vector2=room.cell_center(House.JIGOTA_GATE)-Vector2(13,0)
 var stayed_clear:=true
 var peak:=0.0
 for _i in range(40):
  room._jigota_impulse(.02)
  stayed_clear=stayed_clear and room._can_step(room.avatar)
  peak=maxf(peak,room.avatar.distance_to(launch))
 check(peak>12.0 and stayed_clear,"Physically launched a visible distance without tunneling through collision")
 check(room.jigota_debris.size()==24,"Default house yields real wall or fixture impact, not a midair fake")
 check(room.jigota_eject_left==0.0 and room.jigota_stagger==0.0 and room.motion.velocity==Vector2.ZERO,"Impact settles and returns control without momentum drift")
 room.return_from_jigota(true)
 check(room.return_won and is_equal_approx(room.return_aura,1.5) and room.jigota_eject_left==0.0 and room.jigota_debris.is_empty(),"Success still shows its original aura without failure knockback")
 game.queue_free();await process_frame
 print("JIGOTA_HOME_EJECTION checks=",checks," failures=",failures)
 quit(1 if failures>0 else 0)
