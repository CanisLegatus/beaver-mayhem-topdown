extends SceneTree
# Campaign homes, same lift/doors, repeated gameplay and the real V7 save slot
# (test runners isolate XDG_DATA_HOME; no separate fake maze scene).
const Layout=preload("res://scripts/basement/maze_layout.gd")
const Store=preload("res://scripts/investigation/save_store.gd")
var failures:=0
var checks:=0
var g
var signatures:Dictionary={}
var entrances:Array[int]=[]

func _initialize()->void:run.call_deferred()

func check(ok:bool,what:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL BASEMENT ",what)

func hatch():
 var home=g.home_room
 if not is_instance_valid(home):return null
 home.avatar=home.cell_center(home.cellar_hatch_cell())
 check(home.field_action_text()=="Лифт в архив","home hatch is actionable")
 var previous:int=g.home_state.basement_run
 home.interact()
 var c=home.cellar
 if not is_instance_valid(c):return null
 check(g.home_state.basement_run==previous and c.field_action_text()=="Спуск ↓","holding lift does not allocate or deduct")
 c.interact()
 check(g.home_state.basement_run==previous+1,"descent allocates the run before worker or close")
 return c

func arrived(c)->bool:
 var deadline:=Time.get_ticks_msec()+25000
 while c.lift_mode and Time.get_ticks_msec()<deadline:
  await physics_frame
  if c.lift_open>0. and (not c.maze_ready or c.rails.trains.size()!=c.planned_owners.size()):return false
  if c.lift_state=="load_failed":return false
  if c.build_phase<=1 or not c.observed_requests.is_empty():OS.delay_msec(1)
 return not c.lift_mode

func trip(c,receive:bool)->bool:
 var ready:bool=await arrived(c)
 check(ready,"door opens only after preparation")
 if not ready:return false
 var d:=Layout.generate(c.run_seed)
 check(not signatures.has(c.topology_id) and c.topology_id==Layout.topology_id(d),"distinct canonical topology")
 signatures[c.topology_id]=true
 entrances.append(d.entry_x)
 check(d.dist.size()==d.cells.size() and int(d.dist[Vector2i(d.end/4.)])>=24,"connected maze and deep reward")
 check(c.build_thread==null and c.bots.size()>=4 and c.bots.size()==c.SPAWNS.size(),"every enemy already in the scene")
 check(c.floor_request.is_empty() and c.observed_requests.is_empty() and c.rails.bore_batches.is_empty(),"floor, collisions and train assets resolved")
 var ids:Dictionary={}
 for owner:String in c.planned_owners:
  var actor:Node3D=c.rails.trains[owner].node
  check(actor.get_child_count()>=6 and not actor.visible,"actual assembled consist hidden before service")
  ids[owner]=actor
 if DisplayServer.get_name()!="headless" and RenderingServer.render_loop_enabled:
  check(c.warm_drawn>=3+c.planned_owners.size(),"offscreen material and real train visual pass")
 var start:=Time.get_ticks_usec()
 c.rails.step(1./60.)
 print("BASEMENT TRIP run=",g.home_state.basement_run," seed=",c.run_seed," topology=",c.topology_id," entry=",d.entry_x," cells=",d.cells.size()," prepared=",ids.size()," lift_largest_slice_us=",c.worst_build_us," rail_first_tick_us=",Time.get_ticks_usec()-start," render_warm=",c.warm_drawn)
 if receive:
  var before:int=g.money
  c.at=c.end_at;c.interact();c.interact()
  check(g.money==before+250 and g.home_state.basement_claimed,"reward pays once per actual descent")
 c.at=c.GATE;c.interact()
 for i in 550:
  await physics_frame
  if not is_instance_valid(c):break
 check(not is_instance_valid(c),"physical return lift closes the excursion")
 return true

func run()->void:
 g=load("res://scenes/main.tscn").instantiate();root.add_child(g)
 var deadline:=Time.get_ticks_msec()+120000
 while (not is_instance_valid(g.player) or g.mode=="loading") and Time.get_ticks_msec()<deadline:
  await process_frame;OS.delay_msec(2)
 if not is_instance_valid(g.player) or g.mode!="menu":quit(1);return
 g.sound.muted=true
 var front=g.view.panel.get_node_or_null("FrontMenu")
 if not is_instance_valid(front):quit(1);return
 front.actions.NewGame.pressed.emit();await process_frame
 var picker=g.view.panel.get_node_or_null("ResidencePicker")
 if not is_instance_valid(picker):quit(1);return
 picker.cards["beaver-bank-127"].pressed.emit();picker.confirm.pressed.emit()
 await process_frame
 var c=hatch()
 if c==null or not await trip(c,true):quit(1);return
 c=hatch()
 if c==null or not await trip(c,false):quit(1);return
 check(entrances.size()==2 and entrances[0]!=entrances[1],"successive runs differ even near the entrance")
 var canceled=hatch()
 if canceled==null:quit(1);return
 canceled.closed.emit()
 await process_frame;await process_frame
 check(not is_instance_valid(canceled) and g.home_state.basement_run==3,"cancel after pressing descent cannot reuse the run")
 var save=Store.new()
 var prior:Dictionary=g.home_state.snapshot()
 check(save.save_game(g)==OK,"actual campaign save")
 # Read the genuine save payload and hydrate it through the same HomeState
 # method used by campaign load. Avoid keeping two 41k-NPC worlds alive in QA.
 var slot:String=save.fixed_path_for(g.level.model)
 var file:=FileAccess.open(slot,FileAccess.READ)
 if file==null:check(false,"open campaign save");quit(1);return
 var payload:Dictionary=file.get_var(false);file.close()
 var fresh=load("res://scripts/home/state.gd").new()
 fresh.restore(payload.home.interior)
 check(fresh.basement_run==int(prior.basement_run),"run allocation survives save payload restore")
 g.home_state=fresh;g.home_room.state=fresh
 c=hatch()
 if c==null or not await trip(c,false):quit(1);return
 check(signatures.size()==3 and g.home_state.basement_run==4,"fresh topology through reload and reentry")
 print("BASEMENT_REFRESH ",checks-failures,"/",checks)
 g.queue_free();await process_frame;await process_frame
 quit(1 if failures else 0)
