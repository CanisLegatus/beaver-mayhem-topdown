extends SceneTree
const Services=preload("res://scripts/jobs/services.gd")

class BoardProbe extends RefCounted:
 var received:=-1
 func action(index:int)->void:received=index

class UiProbe extends RefCounted:
 var board:=BoardProbe.new()
 var controls:Array[Dictionary]=[]
 var bounds_ok:=true
 func button(x,y,w,text,fn:Callable,active=true,h=50)->void:
  var r:=Rect2(x,y,w,h)
  bounds_ok=bounds_ok and Rect2(24,84,912,374).encloses(r) and r.size.x>=48 and r.size.y>=48
  for other:Dictionary in controls:
   bounds_ok=bounds_ok and not r.grow(-1.0).intersects(other.rect.grow(-1.0))
  controls.append({"rect":r,"caption":text,"fn":fn,"active":active})
 func word(x,y,w,h,_text,_fs=18,_tint=Color.WHITE):
  bounds_ok=bounds_ok and Rect2(24,84,912,374).encloses(Rect2(x,y,w,h))
 func tile(x,y,w,h,_color):
  bounds_ok=bounds_ok and Rect2(24,84,912,374).encloses(Rect2(x,y,w,h))
 func art(_x,_y,_w,_h,_path):pass

var checks:=0
var failures:=0
func _initialize()->void:_run.call_deferred()

func _check(ok:bool,description:String)->void:
 checks+=1
 if not ok:
  failures+=1
  if failures<=18:printerr("FAIL service shift: ",description)

func _pipe_solve(s:Dictionary)->bool:
 for pos in 16:
  if s.proof[pos]<0:continue
  for i in posmod(int(s.proof[pos])-int(s.rot[pos]),4):
   Services.turn("plumber",s,pos)
 Services.turn("plumber",s,16)
 return bool(s.done) and s.preview.ok and s.preview.leaks.is_empty()

func _solve_power(s:Dictionary)->bool:
 for i in 6:
  Services.turn("electrician",s,i)
  Services.turn("electrician",s,int(s.solution[i])+6)
 Services.turn("electrician",s,10)
 return bool(s.done) and not (true in s.tripped)

func _run()->void:
 var farm:=Services.create("farmer",171)
 var seed_before:int=farm.n
 Services.turn("farmer",farm,11)
 Services.turn("farmer",farm,21)
 Services.turn("farmer",farm,50)
 _check(farm.n==seed_before and farm.day==2 and farm.beds[0].crop==1,"farmer actions route to the seasonal field model")
 _check(farm.beds[0].growth>=0 and not farm.done,"passing the first day does not settle")

 var pipe:=Services.create("plumber",84)
 Services.turn("plumber",pipe,16)
 _check(pipe.errors==1 and not pipe.done and not pipe.preview.leaks.is_empty(),"wrong hydraulic joint marks precise leak and doesn't complete")
 _check(_pipe_solve(pipe),"correcting the same routed network completes")


 var power:=Services.create("electrician",122)
 var first:=int(power.solution[0])
 var disallowed:=-1
 for j in 3:
  if not (int(power.allowed[0])&(1<<j)):disallowed=j
 Services.turn("electrician",power,6+disallowed)
 _check(power.assigned[0]==-1 and power.errors==0,"non-matching sockets don't mutate the circuit")
 for i in 6:
  Services.turn("electrician",power,i)
  for j in 3:
   if int(power.allowed[i])&(1<<first):Services.turn("electrician",power,6+first)
 Services.turn("electrician",power,10)
 _check(power.errors==1 and not power.done,"partial/overloaded circuit fails")
 # Reset assignments by real actions, not directly rewriting state.
 for i in 6:Services.turn("electrician",power,i);Services.turn("electrician",power,9)
 _check(_solve_power(power),"relays and attachments recover from failed energized attempt")

 for n in 10000:
  var b:=Services.create("plumber",n)
  var d:=Services.create("electrician",n)
  var b_start:bool=not Services._pipe_trace(b).ok
  _check(b_start and _pipe_solve(b),"pipe seed %d starts broken and has a leak-free solution"%n)
  _check(_solve_power(d),"electrical seed %d respects socket + power budget"%n)
  if n%227==0:
   for id:String in Services.JOB_IDS:
    if id=="radio":continue
    var s:=Services.create(id,n)
    var serialized:Dictionary=bytes_to_var(var_to_bytes(s))
    _check(serialized==s and serialized==Services.create(id,n),"seed reproducibility and plain save data "+id)
    var ui:=UiProbe.new()
    Services.draw(id,s,ui)
    _check(ui.bounds_ok and not ui.controls.is_empty(),"controls stay inside job region "+id)
    for control:Dictionary in ui.controls:
     ui.board.received=-1
     if control.active:control.fn.call()
     _check(not control.active or ui.board.received>=0,"button routes a local action "+id)
 print("Services jobs: %d checks, %d failures."%[checks,failures])
 quit(1 if failures>0 else 0)
