extends SceneTree
# Production booth plus deterministic timing comparison with published 0.26.0.
const Table=preload("res://scripts/jobs/freecell_table.gd")
const Cards=preload("res://scripts/jobs/freecell.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Attention=preload("res://scripts/jobs/guard_attention.gd")
const Stock=preload("res://scripts/jobs/guard_supply.gd")
var checks:=0
var failures:=0
func _initialize()->void:_test.call_deferred()
func check(ok:bool,what:String)->void:
 checks+=1
 if not ok:
  failures+=1
  printerr("FAIL rhythm: ",what)
func _test()->void:
 Input.emulate_mouse_from_touch=false
 root.size=Vector2i(960,540)
 var effective:=Attention.new()
 var quiet:=Watch.create(1)
 quiet.raids=[]
 effective.setup(quiet)
 var first_yawn:=-1.
 var first_sleep:=-1.
 var wall:=0.
 while not quiet.finished:
  wall+=.25
  Watch.tick(quiet,effective.advance(.25))
  if effective.take_yawn() and first_yawn<0.:first_yawn=wall
  if effective.sleeping() and first_sleep<0.:first_sleep=wall
 check(absf(first_yawn-326.4)<.3,"quiet window lasts ~5:26 versus 2:28")
 check(absf(first_sleep-480.)<.3,"unassisted sleep still arrives (8:00 versus 3:38)")
 check(quiet.lost==0 and quiet.seconds==720. and wall<720.,"a quiet shift has no theft and sleep still advances active watch")
 var busy:=Watch.create(11)
 busy.raids=[[66,3,7,0,1,0,0],[180,9,7,0,1,0,0],[560,16,7,0,1,0,0]]
 effective.setup(busy)
 var stock:=Stock.fresh()
 var warning_at:=-1.
 var cups:=0
 for frame in 720*4:
  var t:=float(frame)*.25
  # The guard is free to play from the start; one coffee around 6:40.
  if frame==1600:
   check(Stock.use_drink(stock,"coffee"),"one stocked coffee makes one physical serving")
   cups+=1
   effective.coffee_sip(false);effective.coffee_sip(false);effective.coffee_sip(true)
   check(is_equal_approx(effective.state.energy,1.0),"finished coffee restores 100%")
  var dt:=effective.advance(.25)
  Watch.tick(busy,dt);Stock.hunger(stock,dt)
  if effective.take_yawn() and t>=400. and warning_at<0.:warning_at=t
 check(busy.finished and not effective.sleeping() and warning_at<0.,"one late coffee covers the remainder without forced sleep or another yawn")
 check(busy.lost==3 and cups==1 and stock.coffee==0 and stock.tea==4,"missed thieves still cost bags; no obligatory repeat serving")
 var saved:Dictionary=bytes_to_var(var_to_bytes(stock))
 check(Stock.restore(saved)==stock and Stock.use_drink(stock,"tea"),"supply persists with actual amounts and tea remains usable")
 var shift:=Cards.create(11)
 shift.night=Watch.create(11);shift.night.raids=[];shift.night.radio={"done":true}
 var table:=Table.new();table.supply_stock=Stock.fresh()
 table.setup(shift,func(_action):pass,false);root.add_child(table)
 await process_frame
 check(table.hint_button==null and table.undo_button.visible and table.stack_button.visible,"the real guard desk has no hint but other controls remain")
 var clock:=float(table.night.seconds)
 var energy:=float(table.attention.state.energy)
 await create_timer(2.0).timeout
 check(float(table.night.seconds)-clock>=1.9 and absf(energy-float(table.attention.state.energy)-2./480.)<.002,"real SceneTree clock depletes attention at the new speed")
 table.set_process(false)
 check(not table.night.outside and table._guard_dog_action_ready(),"dogs can be sent from the table with no thief")
 var before:float=table.supply_stock.satiety
 var dog:Node3D=table.cozy.dog
 var home:=dog.global_transform
 table._intercept("dogs")
 var cooldown:float=Stock.dog_cooldown(before)
 check(is_equal_approx(table.night.dogs,cooldown) and not table._guard_dog_action_ready(),"blind check spends the real cooldown immediately")
 check(is_equal_approx(table.supply_stock.satiety,before-Stock.CHASE_COST) and table.night.stage=="quiet","no artificial theft, normal dog effort charged once")
 table._intercept("dogs")
 check(is_equal_approx(table.supply_stock.satiety,before-Stock.CHASE_COST),"can't charge again during cooldown")
 var phases:Dictionary={}
 for i in 540:
  table._process(1./60.)
  phases[table.yard.cast.dog_mode]=true
 check(phases.has(1) and phases.has(5) and phases.has(3),"same rig runs out, sniffs, and heads home")
 check(table.yard.cast.dog_mode==0 and dog.global_transform.is_equal_approx(home) and dog.is_processing(),"dog returns to original transform and normal animation")
 check(table.night.dogs>0. and table.night.lost==0 and table.night.index==0,"cooldown survives return and no raid result is created")
 table.queue_free();await process_frame
 var home_table:=Table.new();home_table.setup(Cards.create(11),func(_action):pass,false);root.add_child(home_table);await process_frame
 check(home_table.hint_button!=null and home_table.hint_button.visible,"unrelated standalone solitaire retains its hint")
 home_table.queue_free();await process_frame
 print("Rhythm: ",checks-failures,"/",checks," | first yawn=",first_yawn," | sleep=",first_sleep," | quiet shift active wall=",wall," | busy bags lost=",busy.lost)
 quit(1 if failures>0 else 0)
