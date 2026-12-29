extends SceneTree
# Real Table and presentation across both idle intervals and a failed service.
const Table=preload("res://scripts/jobs/freecell_table.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
const R=preload("res://scripts/jobs/guard_raccoon_state.gd")
const Stock=preload("res://scripts/jobs/guard_supply.gd")
const Context=preload("res://tests/guard_context_fixture.gd")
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
var checks:=0
var bad:=0
func ck(ok:bool,msg:String)->void:
 checks+=1
 if not ok:bad+=1;printerr("FAIL R23 service idle: ",msg)
func _initialize()->void:_test.call_deferred()
func crew_hidden(c:Node3D)->bool:
 for row:Dictionary in c.team.cast:
  if row.body.visible:return false
 for effect:Dictionary in c.team.effects:
  if effect.sprite.visible:return false
 return true
func _test()->void:
 var seed_value:=0
 for i in 1000:
  if R.service_will_fail(i,1,25):seed_value=i;break
 var hand:=Watch.create_shift(0,seed_value);var n:Dictionary=hand.night
 n.raids=[];n.radio={};n.chatter=[];n.raccoons=R.seed_state(seed_value,25,2.)
 var host:=JobPageContext.new();root.add_child(host)
 var t:=Table.new();host.add_child(t);t.supply_stock=Stock.fresh();t.durak_wallet.assign([func():return 100,func(_delta):return true]);t.setup(hand,func(_action):pass,false);t.set_process(false);await process_frame
 ck(Context.checked_in(t),"paid entry")
 var c=t.raccoons
 t.sound.set_focused(true)
 # Start a legitimate active swarm, with its normal service not yet ordered.
 c.state.phase="active";c.state.last=40.;n.seconds=40.
 for a:Dictionary in c.state.actors:
  a.phase="yard";a.pos=Vector3(float(a.side)*2.,.04,-6.5);a.next=1000.
 c.advance(.016)
 ck(c.team_visual_idle and crew_hidden(c),"resident service is dormant before call")
 for i in 20:c.advance(.016)
 ck(c.team_visual_idle and crew_hidden(c),"idle gate does not expose crew/effects")
 # Fixture accelerates actual due clock. The authoritative logic still
 # chooses failure, updates actors, and clears the attempt normally.
 c.state.service_due=40.125
 var seen:=false
 var failed:=false
 for i in range(1,401):
  n.seconds=40.+i*.125;c.advance(.125)
  if not c.team_visual_idle and not crew_hidden(c):seen=true
  failed=failed or c.state.get("service_failed",false)
 ck(seen,"first visit leaves visual idle and reveals actual crew")
 ck(failed,"authoritative rare event failed")
 ck(c.state.phase=="active" and c.state.service_due<0.,"failure resets after vehicle clears")
 ck(c.team_visual_idle and crew_hidden(c),"failed crew hides once then remains dormant")
 # A second call uses real logical transition instead of stale cached idle.
 c.state.service_due=float(n.seconds)+.125
 for i in 60:
  n.seconds+=.125;c.advance(.125)
 ck(not c.team_visual_idle and not crew_hidden(c),"second visit reactivates resident presentation")
 n.finished=true;c.advance(.125)
 ck(c.terminal_visual_hidden and crew_hidden(c),"shift end performs terminal cleanup")
 for i in 20:c.advance(.016)
 ck(c.terminal_visual_hidden and crew_hidden(c),"terminal visual gate remains settled")
 print("R23 SERVICE IDLE ",checks-bad,"/",checks)
 t.sound.set_focused(false)
 for v in c.pressure_voices:v.stop()
 for v in c.voices:v.stop()
 for v in c.team.players:v.stop()
 host.queue_free()
 for i in 4:OS.delay_msec(30);await process_frame
 quit(int(bad>0))
