extends SceneTree
const Table=preload("res://scripts/jobs/freecell_table.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Stock=preload("res://scripts/jobs/guard_supply.gd")
const R=preload("res://scripts/jobs/guard_raccoon_state.gd")
const Context=preload("res://tests/guard_context_fixture.gd")
const Team=preload("res://scripts/jobs/guard_raccoon_service_team.gd")
class SoundStub extends RefCounted:
 var muted=false
class GameStub extends RefCounted:
 var mode="jobs"
 var sound=SoundStub.new()
class BoardStub extends RefCounted:
 var game=GameStub.new()
class FixturePage extends Control:
 var page="shift"
 var board=BoardStub.new()
var checks:=0
var bad:=0
var capture:=""
func _initialize()->void:_test.call_deferred()
func ck(ok:bool,msg:String)->void:
 checks+=1
 if not ok:bad+=1;printerr("FAIL response: ",msg)
func snap(table:Control,name:String,eye:Vector3,target:Vector3)->void:
 if capture.is_empty() or DisplayServer.get_name()=="headless":return
 var old:Transform3D=table.camera.global_transform;var fov:float=table.camera.fov
 table.camera.global_transform=Transform3D(Basis.looking_at(target-eye),eye);table.camera.fov=65.
 table.viewport.render_target_update_mode=SubViewport.UPDATE_ONCE
 await process_frame;RenderingServer.force_draw(false);await process_frame;RenderingServer.force_draw(false)
 ck(root.get_texture().get_image().save_png(capture.path_join(name+".png"))==OK,"native Godot frame "+name)
 table.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
 table.camera.global_transform=old;table.camera.fov=fov
func _test()->void:
 root.size=Vector2i(960,540)
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("capture="):capture=arg.trim_prefix("capture=")
 var hand:=Watch.create_shift(0,23)
 hand.night.raids=[];hand.night.radio={};hand.night.chatter=[]
 hand.night.raccoons=R.seed_state(int(hand.night.seed),8,2.)
 var t:=Table.new();t.supply_stock=Stock.fresh();t.durak_wallet.assign([func():return 100,func(_delta):return true])
 var host:=FixturePage.new();root.add_child(host);host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 host.add_child(t);t.setup(hand,func(_action):pass,false);t.set_process(false);await process_frame
 ck(Context.checked_in(t),"actual paid shift fixture")
 t.sound.set_focused(true)
 ck(t.sound._available(),"real guard sound gate available")
 if not capture.is_empty():t.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
 var c=t.raccoons
 var team:Team
 # Use installed instance if the root integration has landed; otherwise the
 # same real runtime controller drives this isolated visual module.
 for child:Node in c.get_children():
  if child is Team:team=child
 var integrated:=is_instance_valid(team)
 if not integrated:team=Team.new();c.add_child(team);team.setup(t,c.van)
 ck(team.cast.size()==5 and team.warm_bodies().size()>=17,"five authored rigs and bounded preallocated FX")
 # Measure the animated lanes against the real physical yard geometry, not
 # the screen projection or a fictitious ground rectangle.
 await physics_frame;await physics_frame
 var sphere:=SphereShape3D.new();sphere.radius=.54
 var query:=PhysicsShapeQueryParameters3D.new();query.shape=sphere;query.collision_mask=1<<25
 var world:World3D=t.space.get_world_3d()
 var clear_count:=0;var sample_count:=0;var lane_gaps:=0;var min_lane_dist:=INF
 for j in Team.CREW_COUNT:
  for n in range(1,181):
   var sample:=team._stage_sample(j,n*.125,23.)
   sample_count+=1
   var blocked:=false
   for y:float in [.64,1.15]:
    query.transform=Transform3D(Basis.IDENTITY,Vector3(sample.pos.x,y,sample.pos.z))
    if not world.direct_space_state.intersect_shape(query,1).is_empty():blocked=true
   if not blocked:clear_count+=1
   for k in range(j+1,Team.CREW_COUNT):
    var other:=team._stage_sample(k,n*.125,23.)
    min_lane_dist=minf(min_lane_dist,sample.pos.distance_to(other.pos))
    if sample.pos.distance_to(other.pos)<.85:lane_gaps+=1
 ck(clear_count==sample_count,"all %d visual stage lane samples have physical clearance (%d clear)"%[sample_count,clear_count])
 ck(lane_gaps==0,"disjoint stage lanes min %.2f m"%min_lane_dist)
 for row:Dictionary in team.cast:ck(row.rig.get_bone_count()==18 and row.prop.get_node_or_null("CartoonFlashPoint")!=null,"actual courier anatomy and prop")
 # Simulate the real infestation first; schedule an arriving service using
 # a shortened clock solely for a repeatable service-runtime test.
 var stock_before:Dictionary={}
 for i in range(1,240):
  t.night.seconds=i*.125;c.advance(.125)
 c.state.service_due=30.
 stock_before=c.state.damage.duplicate()
 var had_five:=false;var had_entrance:=false;var had_flash:=false;var all_gone:=false;var max_step:=0.;var prevpos:Dictionary={}
 var active_count:Dictionary={};var moving_count:Dictionary={};var rolls:Dictionary={};var roll_start:Dictionary={};var roll_finish:Dictionary={};var min_roll_displacement:=INF;var max_ground_velocity:=0.;var min_roll_displacement_actor:Dictionary={};var observed_dust:=false
 for i in range(240,1440):
  t.night.seconds=i*.125;c.advance(.125)
  if not integrated:team.advance(t.night.seconds,c.state,.125)
  var elapsed:float=t.night.seconds-30.
  var visible:int=0
  for j in team.cast.size():
   var body:Node3D=team.cast[j].body
   if body.visible:
    visible+=1
    if prevpos.has(j):max_step=maxf(max_step,body.position.distance_to(prevpos[j]))
    prevpos[j]=body.position
    var row:Dictionary=team.cast[j]
    if elapsed>=13. and elapsed<=43.:
     active_count[j]=int(active_count.get(j,0))+1
     if float(row.speed)>.35:moving_count[j]=int(moving_count.get(j,0))+1
     max_ground_velocity=maxf(max_ground_velocity,float(row.speed))
    if float(row.roll)>0.:
     if not roll_start.has(j):roll_start[j]=row.ground_pos;rolls[j]=int(rolls.get(j,0))+1
     roll_finish[j]=row.ground_pos
    elif roll_start.has(j):
     var displacement:float=roll_start[j].distance_to(roll_finish[j])
     min_roll_displacement=minf(min_roll_displacement,displacement)
     min_roll_displacement_actor[j]=minf(float(min_roll_displacement_actor.get(j,INF)),displacement)
     roll_start.erase(j);roll_finish.erase(j)
   else:prevpos.erase(j)
   if body.visible and body.position.z< -18.0 and body.position.z> -21.6:had_entrance=true
  had_five=had_five or visible==5
  had_flash=had_flash or team.effects.any(func(r):return r.sprite.visible)
  observed_dust=observed_dust or team.effects.any(func(r):return r.kind=="dust" and r.sprite.visible)
  all_gone=all_gone or c.state.phase=="done"
  if is_equal_approx(elapsed,3.0):await snap(t,"service-van-exit",Vector3(1.7,1.98,-21.6),Vector3(5.1,.8,-20.3))
  if is_equal_approx(elapsed,11.125):await snap(t,"service-comedy-action",Vector3(2.4,1.96,-11.3),Vector3(4.4,.75,-15.7))
  if is_equal_approx(elapsed,12.5):await snap(t,"service-comedy-smoke",Vector3(-.25,2.0,-11.1),Vector3(3.2,.7,-15.8))
  if i%2==0:await process_frame
  if c.state.get("bill_stage","")=="returned" and t.night.seconds>float(c.state.service_end)+11.:break
 ck(had_five and had_entrance,"crew walks in and spreads out")
 ck(had_flash and team.current_shots>=20 and team.current_blasts==4 and team.current_radios>=6,"ongoing cosmetic FX/audio timeline")
 var stationary:=[];var short_rolls:=[]
 for j in Team.CREW_COUNT:
  if int(moving_count.get(j,0))<float(active_count.get(j,1))*.70:stationary.append(j)
  if int(rolls.get(j,0))<3 or float(min_roll_displacement_actor.get(j,0.))<1.10:short_rolls.append(j)
 ck(stationary.is_empty(),"all five remain in motion >70%% of action: %s"%[stationary])
 ck(short_rolls.is_empty() and max_ground_velocity>2.0 and observed_dust,"recurring travelling roll with >1.10 m displacement, velocity+dust: %s (%.2f m, %.2f m/s)"%[short_rolls,min_roll_displacement,max_ground_velocity])
 ck(all_gone,"actual infestation completes")
 ck(c.state.damage==stock_before,"response causes no stock damage")
 ck(max_step<1.6,"bounded motion frame delta (including tumble)")
 ck(team.cast.all(func(row):return not row.body.visible),"crew leaves and hides after boarding")
 ck(team.audio_by_type.get("report",0)>=20 and team.audio_by_type.get("radio",0)>=12 and team.audio_by_type.get("accent",0)>=20 and team.burst_serial>=4,"distinct recorded report/burst, radio and foley cues actually played")
 ck(team.players.size()==15 and team.players.all(func(a):return not a.playing),"bounded independent voices stopped after service")
 ck(team.planned_pulses==team.current_pulses and team.current_pulses>team.current_shots*2 and team.max_pulse_lag<=.126,"every annotated flash/boom played within simulation frame")
 ck(team.current_shouts>=1 and team.current_shouts<=2 and team.audio_by_type.get("shout",0)==team.current_shouts,"rare actual recorded interjections")
 # Replay generic presentation cue annotations with 60 Hz render steps.
 team.current_pulses=0;team.planned_pulses=0;team.max_pulse_lag=0.
 team._queue_recorded_cues(0,100.,Team.BURST_CUES[0],"flash",Vector3.ZERO)
 team._queue_recorded_cues(1,100.,Team.BURST_CUES[1],"flash",Vector3.ZERO)
 for i in range(133):team._sync_recorded_cues(100.+float(i)/60.)
 ck(team.current_pulses==team.planned_pulses and team.max_pulse_lag<=1./60.+.00001,"visual cue timing error no greater than one 60Hz frame")
 print("SERVICE TEAM ",checks-bad,"/",checks," integrated=",integrated," shots=",team.current_shots," blasts=",team.current_blasts," radio=",team.current_radios," max frame distance=",max_step," moving_count=",moving_count," active_count=",active_count," rolls=",rolls," min rolling travel=",min_roll_displacement," stage samples=",clear_count," min lane spacing=",min_lane_dist)
 for v in c.voices:v.stop()
 for v in c.fight_voices:v.stop()
 t.sound.set_focused(false);host.queue_free()
 for i in 4:
  OS.delay_msec(30);await process_frame
 quit(int(bad>0))
