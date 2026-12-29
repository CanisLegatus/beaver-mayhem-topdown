extends SceneTree
# Opt-in deterministic CPU-only benchmark. The actual authored guard table,
# hit geometry, actor rigs, and PEST actors are created; no campaign world
# boot or asynchronous loading is needed to test this active callback.
const Table=preload("res://scripts/jobs/freecell_table.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Stock=preload("res://scripts/jobs/guard_supply.gd")
const R=preload("res://scripts/jobs/guard_raccoon_state.gd")
const Fix=preload("res://tests/guard_context_fixture.gd")
class GameSoundState extends RefCounted:
 var muted:=false
class GameContext extends RefCounted:
 var mode:="jobs"
 var sound:=GameSoundState.new()
class JobBoardContext extends RefCounted:
 var game:=GameContext.new()
class JobPageContext extends Control:
 var page:="shift"
 var board:=JobBoardContext.new()
var frames:=1800
var table:Table
var failed:=false
func dist(a:Array)->Dictionary:
 a.sort();var n:=a.size()
 return {"n":n,"p50":a[ceili(.5*n)-1],"p95":a[ceili(.95*n)-1],"p99":a[ceili(.99*n)-1],"p99.9":a[ceili(.999*n)-1] if n>=1000 else null,"max":a[-1]}
func _initialize()->void:_test.call_deferred()
func _test()->void:
 seed(8743);root.size=Vector2i(960,540)
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--frames="):frames=maxi(720,int(arg.get_slice("=",1)))
 var hand:=Watch.create_shift(0,23)
 hand.night.raids=[];hand.night.radio={};hand.night.chatter=[]
 hand.night.raccoons=R.seed_state(int(hand.night.seed),25,2.)
 var host:=JobPageContext.new();root.add_child(host);host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 table=Table.new();host.add_child(table);table.supply_stock=Stock.fresh()
 table.durak_wallet.assign([func():return 100,func(_delta):return true])
 table.setup(hand,func(_action):pass,false);table.set_process(false)
 await process_frame
 if not Fix.checked_in(table):printerr("FAIL R28 fixture check-in");quit(2);return
 var w=table.head_look.walk
 w._reset_motion(Vector3(2.42,.04,-8.2));w._set_outdoor(true)
 w.set_physics_process(false)
 table.night.seconds=200.
 await sample()
 host.queue_free();await process_frame;await process_frame
 quit(int(failed))
var lamp_notifies:=0
func lamp_changed()->void:lamp_notifies+=1
func sample()->void:
 var c=table.raccoons
 table.sound.set_focused(false)
 c.team.flash_lamp.visibility_changed.connect(lamp_changed)
 var initial:float=table.night.seconds
 var t0:=initial-14.
 c.state.phase="service";c.state.last=initial;c.state.service_due=t0;c.state.service_at=t0
 c.state.service_end=initial+52.;c.state.service_started=true;c.state.service_failure_selected=false
 for a:Dictionary in c.state.actors:
  a.phase="yard";a.pos=Vector3(float(a.side)*2.,.04,-6.5);a.next=0.;a.panic_at=initial
 var service_start:Dictionary=c.state.duplicate(true)
 service_start.service_door_attempted=true
 var service_events:=0
 var raw:=HashingContext.new();raw.start(HashingContext.HASH_SHA256)
 for phase in ["active","service","retreat"]:
  c.state.assign(service_start.duplicate(true))
  if phase=="active":
   c.state.phase="active";c.state.service_due=-1.;c.state.service_end=-1.;c.state.service_started=false
   for a in c.state.actors:a.panic_at=0.
  elif phase=="retreat":
   c.state.service_failed=true;c.state.service_retreat_due=t0+19.5
  c.next_near=0.;c.near_ids.clear()
  c.team.active_due=-1.
  var now0:=initial if phase!="retreat" else t0+19.5
  c.state.last=now0;table.night.seconds=now0
  lamp_notifies=0
  var timings:=[];var counts:=[0,0,0];var visited:=0;var animated_peak:=0
  for i in frames:
   table.night.seconds=now0+float(i+1)/60.
   var tick:=Time.get_ticks_usec()
   c.advance(1./60.)
   var elapsed:=Time.get_ticks_usec()-tick
   timings.append(elapsed)
   for j in 3:
    if elapsed>[16670,33330,50000][j]:counts[j]+=1
   if i%4==0:
    var signature:Array=[c.state,c.pressure_audio_count,c.fight_audio_count,c.team.current_shots,c.team.current_radios,c.team.current_blasts,c.team.current_pulses,c.team.current_shouts,c.near_ids]
    var lamp:OmniLight3D=c.team.flash_lamp
    signature.append([lamp.visible,lamp.position,lamp.light_energy])
    for fx in c.team.effects:
     var sprite:Sprite3D=fx.sprite
     signature.append([sprite.visible,sprite.transform,sprite.modulate,int(sprite.cast_shadow),sprite.texture==c.team.flash_texture])
    var animating:=0
    for row in c.actors:
     var node:Node3D=row.node
     if node.visible:animating+=1
     signature.append([node.transform,node.visible,row.helmet.visible,row.skin.transform,row.pose,row.clock,row.anim.current_animation_position if row.anim.is_playing() else 0.])
    animated_peak=maxi(animated_peak,animating)
    for row in c.team.cast:
     var rig:Skeleton3D=row.rig
     signature.append([row.body.transform,row.body.visible,row.helmet.visible,row.prop.visible,row.pose,row.roll,row.distance])
     if row.body.visible:
      for b in rig.get_bone_count():signature.append([rig.get_bone_pose_position(b),rig.get_bone_pose_rotation(b)])
    raw.update(var_to_bytes(signature))
    visited+=1
   if i%60==59:await process_frame
  if phase=="service":service_events=c.team.current_shots
  print("R28_ACTIVE_CAST ",JSON.stringify({"mode":phase,"callback_us":dist(timings),"gt_16_67_33_33_50_ms":counts,"visible_peak":animated_peak,"signature_samples":visited,"lamp_visibility_changes":lamp_notifies}))
 if service_events<=0:failed=true;printerr("FAIL R28 no real service event")
 print("R28_ACTIVE_SIGNATURE ",raw.finish().hex_encode())
