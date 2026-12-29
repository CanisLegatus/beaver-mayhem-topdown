extends SceneTree
# Opt-in paired reference proof, not in release smoke tests.
const S=preload("res://scripts/jobs/guard_raccoon_service_team.gd")
const R=preload("res://scripts/jobs/guard_raccoon_state.gd")
func _initialize()->void:_test.call_deferred()
func _test()->void:
 var before_team:=""
 var before_state:=""
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--team="):before_team=arg.trim_prefix("--team=")
  if arg.begins_with("--state="):before_state=arg.trim_prefix("--state=")
 if not FileAccess.file_exists(before_team) or not FileAccess.file_exists(before_state):
  printerr("Pass intact baseline scripts using --team=/.../team.gd --state=/.../state.gd");quit(2);return
 var old_s=load(before_team).new()
 var old_r=load(before_state)
 var new_s=S.new()
 var checks:=0;var bad:=0
 for i in 5:
  var p:Array=new_s._route(i)
  for direction in 2:
   if direction>0:p.reverse()
   for j in 4096:
    var age:=float(j-32)/120.
    var a:Dictionary=old_s._path_point(p,age,2.04+.095*float(i))
    var b:Dictionary=new_s._path_point(p,age,2.04+.095*float(i))
    checks+=1;if a!=b:bad+=1
 var shift:Dictionary={"seed":582940487,"seconds":0.,"finished":false}
 var state:=R.seed_state(int(shift.seed),25,2.)
 var state_old:Dictionary=old_r.seed_state(int(shift.seed),25,2.)
 var empty_stock:Dictionary={"food":0,"ammo":0,"tea":0,"coffee":0,"water_ml":0,"satiety":50.}
 var new_stock:=empty_stock.duplicate();var old_stock:=empty_stock.duplicate()
 for i in 7200:
  var shutter=bool(i/42%2)
  var open={"front":not shutter,"left":shutter,"right":false,"rear":bool(i/93%2)}
  shift.seconds=float(i)/60.
  var x:Array=R.tick(state,shift,new_stock,open)
  var y:Array=old_r.tick(state_old,shift,old_stock,open)
  checks+=1;if x!=y or state!=state_old or new_stock!=old_stock:bad+=1
  for k in 25:
   checks+=1
   if R.render_position(state.actors[k],state.last,shift.seconds,open)!=old_r.render_position(state_old.actors[k],state_old.last,shift.seconds,open):bad+=1
 print("R28_ROUTE_EXACT ",checks-bad,"/",checks)
 old_s.free();new_s.free();quit(int(bad>0))
