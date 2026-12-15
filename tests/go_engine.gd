extends SceneTree
const Bridge=preload("res://scripts/go/katago.gd")
const RULES:='{"ko":"POSITIONAL","scoring":"AREA","tax":"NONE","suicide":false,"hasButton":false,"whiteHandicapBonus":"0","friendlyPassOk":false}'
var engine:Node
var results:Array[String]=[]
var steps:Array[Array]=[
 ["name","KataGo"],["boardsize 9",""],["kata-set-rules "+RULES,""],["komi 7.5",""],["clear_board",""],
 ["play B B3",""],["play W C3",""],["play B C2",""],["play W A1",""],["play B D3",""],
 ["play W A8",""],["play B C4",""],["play W C3","!"],["play W pass",""],["play B pass",""],
 ["final_score","score"]
]
var started:=0

func _initialize()->void:
 call_deferred("_run")

func _run()->void:
 engine=Bridge.new();root.add_child(engine)
 engine.answered.connect(_answer)
 engine.failed.connect(_fail)
 started=Time.get_ticks_msec()
 if not engine.start(0,1.0):_fail("KataGo isn't installed")

func _fail(msg:String)->void:
 if is_instance_valid(engine):engine.stop()
 printerr("FAIL go_engine: "+msg);quit(1)

func _answer(tag:String,ok:bool,body:String)->void:
 if tag=="version":
  if not ok or not body.begins_with("1.18.0+b6c96-s175M+b18c384nbt-humanv0"):_fail("expected KataGo 1.18.0, got: "+body);return
  results.append(tag)
 else:
  var cmd:String=steps[int(tag)][0]
  var expected:String=steps[int(tag)][1]
  if expected=="!":
   if ok:_fail(cmd+" must reject suicide");return
  elif not ok:_fail(cmd+": "+body);return
  elif expected=="score":
   if not body.begins_with("B+") and not body.begins_with("W+") and body!="0":_fail("unexpected score "+body);return
   print("go_engine native Chinese final score after two passes: ",body)
  elif expected!=body:_fail(cmd+" expected "+expected+" got "+body);return
  results.append(cmd)
 var next:=results.size()-1
 if next>=steps.size():
  engine.stop()
  print("go_engine ",results.size()," native checks in ",Time.get_ticks_msec()-started," ms");quit()
 else:engine.request(str(next),steps[next][0])
