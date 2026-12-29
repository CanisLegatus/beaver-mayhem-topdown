extends SceneTree
const Registry=preload("res://scripts/intellectual/shared/registry.gd")
const Store=preload("res://scripts/intellectual/shared/store.gd")
const Work=preload("res://scripts/intellectual/shared/work.gd")
var fails:=0
var checks:=0
func ck(v:bool,msg:String)->void:
 checks+=1
 if not v: fails+=1;printerr("FAIL "+msg)
func _initialize():run.call_deferred()
func run()->void:
 var room:=Node3D.new();root.add_child(room)
 var cam:=Camera3D.new();room.add_child(cam);cam.position=Vector3(0,1.3,1.1);cam.look_at(Vector3.ZERO);cam.current=true
 for row in Registry.rows():
  var p:=Registry.provider_for(row.id);ck(p!=null,row.id+" provider")
  if p==null:continue
  var desc:=Registry.descriptor(row.id,p);ck(not desc.is_empty(),row.id+" descriptor")
  var variants:Array=desc.get("variants",[])
  ck(not variants.is_empty(),row.id+" variants")
  if variants.is_empty():continue
  for v in variants:
   var variant:=String(v.get("id",""))
   var res:=Work.create(p,row.id,variant,42424,{})
   ck(bool(res.get("ok",false)),row.id+" "+variant+" create "+str(res.get("error","")))
   if not res.get("ok",false):continue
   var re=Work.resume(p,bytes_to_var(var_to_bytes(res.state)),0)
   ck(re.get("ok",false) and re.state==res.state,row.id+" "+variant+" restore")
   var actions:Variant=p.legal_actions(res.state,0)
   ck(actions is Array,row.id+" legal actions")
   if actions is Array and not actions.is_empty():
    var concrete:Dictionary=actions[0].duplicate(true)
    if row.id=="sprouts":concrete=p.ai_action(p.view(res.state,0),17)
    elif row.id=="einstein":concrete.merge({"category":0,"house":0,"value":0},true)
    var a=Work.apply(p,res.state,concrete,0)
    ck(a.get("ok",false),row.id+" "+variant+" first action "+str(a.get("error","")))
  var r=Work.create(p,row.id,String(variants[0].id),42424,{})
  if not r.get("ok",false):continue
  var surface_script=Registry.surface_for(row.id);ck(surface_script!=null,row.id+" surface")
  if not surface_script:continue
  var n=surface_script.new();room.add_child(n)
  n.setup(row.id,String(variants[0].id),Vector2(row.extent[0],row.extent[1]),cam)
  n.show_view(r.view,false)
  await process_frame
  ck(n.get_child_count()>0,row.id+" live 3D geometry")
  room.remove_child(n);n.queue_free()
  await process_frame
  print("INTEGRATED ",row.id," variants ",variants.size())
 print("ALL INTELLECTUAL MODULES ",checks-fails,"/",checks)
 quit(0 if fails==0 else 1)
