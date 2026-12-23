extends SceneTree
var fail:=0
var checks:=0
func ck(condition:bool,msg:String)->void:
 checks+=1
 if not condition:fail+=1;printerr("FAIL: ",msg)
func _initialize():
 var kit=load("res://scripts/equipment/kit.gd").new()
 var arc=load("res://scripts/equipment/field_arc.gd").new()
 ck(arc!=null,"Arc4 parses")
 ck(kit!=null and kit.HELD.size()==10,"10 items")
 ck(kit.held_id()=="","empty hands by default")
 var seen:Dictionary={}
 kit.combat=true
 for n in 10:
  seen[kit.held_id()]=true
  var rid:Rect2=Rect2(kit._item_region(kit.item)[0])
  var atlas:Texture2D=kit._item_texture(kit.item)
  ck(Rect2(Vector2.ZERO,atlas.get_size()).encloses(rid),"icon on correct atlas "+kit.held_id())
  ck(kit.quick.count(kit.item)==1 and kit.quick[kit.active_slot]==kit.item,"active slot unique")
  kit.cycle("item")
 ck(seen.size()==10,"all IDs reached")
 for n in 4:
  kit.select_quick(n);ck(kit.active_slot==n and kit.quick[n]==kit.item,"select slot")
 kit.restore({"item":2,"combat":true})
 ck(kit.held_id()=="horn" and kit.active_slot==2,"legacy save third item preserved")
 kit.restore({"item":1,"combat":true})
 ck(kit.held_id()=="perigee","legacy save second item preserved")
 kit.select_quick(3);kit.cycle("item");kit.cycle("item");kit.cycle("item")
 var s:Dictionary=kit.snapshot();kit.restore(s)
 ck(kit.snapshot()==s,"loadout roundtrip")
 kit.restore({"quick":[0,0,"oops",60],"item":9,"active_slot":3,"combat":true})
 ck(kit.quick==[0,1,2,9],"invalid save recovers")
 kit.combat=false;ck(kit.held_id()=="","stowing restores peaceful state")
 arc.free()
 print("CONTROL/KIT ",checks-fail,"/",checks)
 quit(1 if fail else 0)
