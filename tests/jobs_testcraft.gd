extends SceneTree
const C=preload("res://scripts/jobs/craft.gd")
var checks=0
var errors=0
func check(ok:bool,label:String):
 checks+=1
 if not ok:errors+=1;printerr(label)

func _initialize():
 for n in 100:
  var q=C.create("baker",n)
  check(C.Bakery.valid(q),"valid living bakery")
  var last:=int(C.Bakery.baseline(q).back())
  check(last<q.orders.back().due,"last delivery can make the deadline")
  var r=C.create("cleaner",n)
  C.turn("cleaner",r,r.reference[0])
  if not r.done:
   C.turn("cleaner",r,preload("res://scripts/jobs/clean_shift.gd").UNDO)
   check(r.moves==0 and r.dirty.size()==r.total,"undo dirt")
  for j in r.reference:C.turn("cleaner",r,j)
  check(r.done,"reachable cleaning route")
 print("Craft ",checks," checks, ",errors," failures")
 quit(1 if errors else 0)
