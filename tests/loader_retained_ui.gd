extends SceneTree
const Game=preload("res://scripts/game.gd")
const Depot=preload("res://scripts/jobs/warehouse.gd")
var g
var b
var checks:=0
var failures:=0
func check(ok,msg):
 checks+=1
 if not ok:failures+=1;printerr("FAIL LOADER_RETAINED ",msg)
func _initialize():run.call_deferred()
func stats(a:Array)->Array:
 a.sort();return [a.size(),snappedf(a[ceili(.95*a.size())-1],.001),snappedf(a[ceili(.99*a.size())-1],.001),snappedf(a[-1],.001)]
func run():
 Input.emulate_mouse_from_touch=true;root.size=Vector2i(960,540)
 g=Game.new();root.add_child(g);await process_frame
 var until:=Time.get_ticks_msec()+120000
 while (g.level==null or g.mode=="loading") and Time.get_ticks_msec()<until:await process_frame
 if g.level==null:quit(1);return
 g.resume();g.sound.muted=true;g.set_immortal(true);b=g.work_board
 var p:Dictionary=b.nearest("loader",g.player.position)
 g.player.position=p.approach;g.level.stream_at(p.approach,true)
 g.camera.reset_smoothing();g.camera.force_update_scroll();g.external_action_age=0.;b.timer=0.
 for i in 5:await process_frame
 b.open();b.sign_up("loader",p.id)
 if b.contract.get("id","")!="loader":print("BLOCKED loader");quit(2);return
 var initial:Dictionary=b.contract.shift.duplicate(true)
 var panel:Control=b.screen.content
 var hero:TextureRect=b.screen.depot_hero
 var ids:Array=b.screen.depot_boxes.map(func(n):return n.get_instance_id())
 var cash:int=g.money
 for repeat in 3:
  var idle:Array=[];var callback:Array=[];var after:Array=[]
  for i in 240:
   var before:=Time.get_ticks_usec()
   await process_frame
   if i>=40:idle.append((Time.get_ticks_usec()-before)/1000.0)
  var dirs:Array=Depot.solution(b.contract.shift)
  if dirs.is_empty():quit(3);return
  # Alternate one legal move with undo, maintaining the exact same puzzle.
  var keys=[KEY_LEFT,KEY_UP,KEY_RIGHT,KEY_DOWN,KEY_Z]
  for i in 12:
   var event:=InputEventKey.new();event.pressed=true;event.keycode=keys[dirs[0] if i%2==0 else 4]
   var start:=Time.get_ticks_usec()
   root.push_input(event,true)
   callback.append((Time.get_ticks_usec()-start)/1000.0)
   var s:Dictionary=b.contract.shift
   check(s.steps==int(initial.steps)+(1 if i%2==0 else 0),"real keyboard step/undo")
   check(b.screen.content==panel and b.screen.depot_hero==hero and b.screen.depot_boxes.map(func(n):return n.get_instance_id())==ids,"retains all board art nodes")
   check(hero.position==Vector2(70+s.hero.x*70,88+s.hero.y*71),"real hero position")
   for k in s.boxes.size():
    check(b.screen.depot_boxes[k].position==Vector2(73+s.boxes[k].x*70,92+s.boxes[k].y*71),"physical crate sprite position")
   for goal in b.screen.depot_goals:
    check(b.screen.depot_goals[goal].color==Color("83ebb5" if goal in s.boxes else "dfab51"),"goal color current occupancy")
   check(b.screen.depot_controls[4].disabled==s.undo.is_empty(),"undo state correct")
   start=Time.get_ticks_usec();await process_frame
   after.append((Time.get_ticks_usec()-start)/1000.0)
  print("LOADER_PROBE ",repeat," active=",b.screen.page," idle=",stats(idle)," direct_event_cpu=",stats(callback)," following_frame=",stats(after))
 var solve:Array=Depot.solution(b.contract.shift)
 for dir in solve:
  if b.contract.is_empty():break
  var btn:Button=b.screen.depot_controls[dir]
  var at:=btn.get_global_rect().get_center()
  for pressed in [true,false]:
   var touch:=InputEventScreenTouch.new()
   touch.index=7;touch.position=at;touch.pressed=pressed
   root.push_input(touch,true);await process_frame
 check(b.contract.is_empty() and b.screen.page=="receipt" and g.money>cash,"actual touch solves and settles once")
 var paid:int=g.money
 b.move_box(0)
 check(g.money==paid,"cannot double-pay")
 print("LOADER_RETAINED ",checks-failures,"/",checks)
 g.queue_free();await process_frame;quit(failures)
