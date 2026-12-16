extends SceneTree
const Spec=preload("res://scripts/transit/metro_express_spec.gd")
const Clock=preload("res://scripts/transit/metro_track_service.gd")
var failed:=0
var checks:=0

func _initialize()->void:_run.call_deferred()

func _check(value:bool,what:String)->void:
 checks+=1
 if not value:
  failed+=1
  printerr("FAIL express contract: ",what)

func _run()->void:
 var card:=Spec.leg("a","b","metro:В4:express",24604.)
 var farther:=Spec.leg("a","b","metro:В4:express",49208.)
 _check(absf(card.scene_metres-24604./18.)<.001,"travelled scene metres are taken from the same world-length card")
 _check(card.peak_mps<=Spec.TOP_SPEED_MPS+.01 and card.peak_accel_mps2<=Spec.SERVICE_ACCEL_MPS2+.001,"real moving profile, not a time cap")
 _check(farther.scene_metres>card.scene_metres and farther.seconds>card.seconds,"larger tunnels cannot teleport")
 var rows:Array[Dictionary]=[{"row":{"name":"Express","service_class":"express"},"line":"E","terminal":"Y"},
  {"row":{"name":"Local"},"line":"L","terminal":"Y"}]
 var first:=Clock.new()
 first.setup_mix(rows,4.7)
 _check(first.stage==1 and first.current.line=="E" and first.slide>.85 and first.express_offer().seconds==0.,"get the currently open express, not a new train at the entrance")
 var second:=Clock.new()
 second.setup_mix(rows,28.7)
 _check(second.stage==1 and second.current.line=="L" and second.express_offer().seconds>20.,"one rail alternates with its previous local dispatch")
 var changes:Array[String]=[]
 var observed:String=second.current.line
 for k in 5400:
  second.step(1./60.)
  if second.current.line!=observed:
   changes.append(second.current.line)
   observed=second.current.line
   _check(second.offset()>=103.,"the next independent train starts outside view, not in mid-platform")
 _check(changes.size()>=3 and changes.slice(0,3)==["E","L","E"],"the same rail alternates several slots")
 first.setup_mix(rows,30.)
 second.setup_mix(rows,31.)
 for k in 1800:
  first.step(1./60.,true)
  second.step(1./60.)
 _check(first.current.line=="L" and first.stage==1 and first.departures==0,"a blocked real rail still holds its own departure")
 _check(second.departures>=1,"the opposite rail is not held by the first's doors")
 var old:=Clock.new()
 old.setup(rows.slice(1),5,27.)
 _check(old.gap==27.,"old single-service headway unchanged")
 print("Gen10 express contract ",checks-failed,"/",checks)
 quit(0 if failed==0 else 1)
