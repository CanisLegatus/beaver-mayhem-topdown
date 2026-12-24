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
 ck(kit.held_id()==kit.CLASSIC_ID,"armed default is the classic launcher, not a relic")
 ck(Rect2(Vector2.ZERO,kit.CLASSIC_TEXTURE.get_size()).encloses(kit.CLASSIC_REGION),"classic held art uses original launcher crop")
 ck(kit.quick==[-1,0,1,2] and kit.active_slot==0,"standard launcher occupies first of four slots")
 kit.select_quick(1)
 for n in 10:
  seen[kit.held_id()]=true
  var rid:Rect2=Rect2(kit._item_region(kit.item)[0])
  var atlas:Texture2D=kit._item_texture(kit.item)
  ck(Rect2(Vector2.ZERO,atlas.get_size()).encloses(rid),"icon on correct atlas "+kit.held_id())
  ck(kit.quick.count(kit.item)==1 and kit.quick[kit.active_slot]==kit.item,"active slot unique")
  kit.cycle("item")
 ck(seen.size()==10,"all IDs reached")
 for n in 4:
  kit.select_quick(n);ck(kit.active_slot==n and (kit.quick[n]==-1 and kit.uses_classic() or kit.quick[n]==kit.item and not kit.uses_classic()),"select slot")
 kit.restore({"item":2,"combat":true})
 ck(kit.uses_classic() and kit.item==2 and kit.quick[kit.active_slot]==-1 and kit.quick.has(2),"legacy armed save gets classic without losing its selected relic")
 kit.select_quick(kit.quick.find(2))
 ck(kit.held_id()=="horn","legacy third relic remains available")
 kit.restore({"item":1,"combat":true})
 ck(kit.uses_classic() and kit.item==1,"legacy second relic remains configured")
 kit.select_quick(kit.quick.find(1))
 ck(kit.held_id()=="perigee","legacy second relic remains available")
 kit.select_quick(3);kit.cycle("item");kit.cycle("item");kit.cycle("item")
 var s:Dictionary=kit.snapshot();kit.restore(s)
 ck(kit.snapshot()==s and not kit.classic_selected,"loadout and deliberate relic roundtrip")
 kit.select_classic();s=kit.snapshot();kit.restore(s)
 ck(kit.uses_classic() and kit.snapshot()==s,"classic selection roundtrips without replacing any arc relic")
 kit.restore({"quick":[0,0,"oops",60],"item":9,"active_slot":3,"combat":true})
 ck(kit.quick==[-1,0,1,9] and kit.uses_classic(),"invalid legacy save recovers without dropping the selected relic")
 ck(kit.assign_quick(3,8) and kit.quick[3]==8,"inventory item can replace quick slot")
 ck(kit.assign_quick(3,-1) and kit.quick[3]==-1 and kit.quick.count(-1)==1,"classic moves as ordinary quick item without duplication")
 kit.select_quick(3);ck(kit.held_id()==kit.CLASSIC_ID,"classic is selectable at its new slot")
 kit.combat=false;ck(kit.held_id()=="","stowing restores peaceful state")
 arc.free()
 print("CONTROL/KIT ",checks-fail,"/",checks)
 quit(1 if fail else 0)
