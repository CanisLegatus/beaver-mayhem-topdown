extends SceneTree
# Physical table pool, independent of the hidden hands/rules.
const Tray=preload("res://scripts/jobs/guard_durak_tray.gd")
const Stock=preload("res://assets/jobs/guard/keeper-card.glb")
const Rules=preload("res://scripts/minigames/guard_durak_rules.gd")
var checks:=0
var failures:=0
func _initialize()->void:_test.call_deferred()
func check(ok:bool,msg:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: ",msg)
func stats(samples:Array)->Dictionary:
 var sorted:=samples.duplicate();sorted.sort()
 return {"median_us":sorted[sorted.size()/2],"p95_us":sorted[mini(sorted.size()-1,floori(sorted.size()*.95))],"max_us":sorted[-1],"first_us":samples[0]}
func sample(tray,label:String)->void:
 var samples:Array=[]
 for cycle in range(90):
  var id:=cycle%36
  var start:=Time.get_ticks_usec()
  tray.sync_table([[id,-1]])
  samples.append(Time.get_ticks_usec()-start)
  tray.sync_table([])
  await process_frame
 print("DURAK_PROFILE ",label," ",JSON.stringify(stats(samples)))
func _test()->void:
 var scene:=Node3D.new();root.add_child(scene)
 var card:Node3D=Stock.instantiate()
 var mesh:Mesh=card.find_child("playing_card",true,false).mesh
 card.free()
 var tray:=Tray.new();scene.add_child(tray)
 var start:=Time.get_ticks_usec();tray.setup(mesh)
 print("DURAK_PROFILE pool_setup_us=",Time.get_ticks_usec()-start)
 var ids:Array[int]=[]
 for i in range(36):
  var c:=tray.card_pool[i]
  ids.append(c.get_instance_id())
  check(not c.visible and c.mesh==mesh and c.get_child(0).text==Rules.name_card(i),"hidden exact physical face "+str(i))
 check(tray.table_cards.is_empty() and tray.get_child_count()==37,"36 prepared faces plus original stand")
 for arg in OS.get_cmdline_user_args():
  if not arg.begins_with("baseline="):continue
  var script:Script=load(arg.trim_prefix("baseline="))
  var old=script.new();scene.add_child(old);old.setup(mesh)
  await sample(old,"R22_allocate")
  old.queue_free();await process_frame
 await sample(tray,"R23_pooled")
 tray.sync_table([[4,-1]],Rules.HUMAN,&"attack",4)
 check(tray.table_cards[4]==tray.card_pool[4] and tray.card_pool[4].visible,"actual player attack reuses exact mounted face")
 await create_timer(.30).timeout
 check(tray.card_pool[4].position.is_equal_approx(tray._slot(0,false)),"player slide reaches original slot")
 tray.sync_table([[4,9]],Rules.DOG,&"defend",9,true)
 check(tray.pending_paw_card==9 and tray.card_pool[9].position.x<-.10,"dog face waits for paw at original presentation location")
 tray.release_paw()
 await create_timer(.27).timeout
 check(tray.card_pool[9].position.is_equal_approx(tray._slot(0,true)),"paw release reaches defense slot")
 tray.sync_table([])
 check(not tray.card_pool[4].visible and not tray.card_pool[9].visible and tray.table_cards.is_empty(),"clearing actual table hides old cards, does not free them")
 tray.sync_table([[9,-1]],Rules.HUMAN,&"attack",9)
 tray.sync_table([])
 tray.sync_table([[9,-1]])
 await create_timer(.30).timeout
 check(tray.card_pool[9].get_instance_id()==ids[9] and tray.card_pool[9].position.is_equal_approx(tray._slot(0,false)),"reused card never receives a retired tween")
 for batch in range(3):
  var pairs:Array=[]
  for i in range(6):pairs.append([batch*12+i*2,batch*12+i*2+1])
  tray.sync_table(pairs)
  for id in range(36):
   check(tray.card_pool[id].visible==(id>=batch*12 and id<(batch+1)*12),"only committed table faces visible")
   check(tray.card_pool[id].get_instance_id()==ids[id],"no card allocation on visible table change")
  check(tray.table_cards.size()==12 and tray.get_child_count()==37,"physical max 12 cards, same 36-node pool")
  tray.sync_table([])
 scene.queue_free();await process_frame
 print("GUARD DURAK POOL R23: ",checks-failures,"/",checks)
 quit(1 if failures>0 else 0)
