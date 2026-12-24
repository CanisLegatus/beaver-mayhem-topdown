extends SceneTree
# Position/collision-projection verification, not a graphics screenshot.
const Rules=preload("res://scripts/jobs/freecell.gd")
const Table=preload("res://scripts/jobs/freecell_table.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
var checks:=0
var failures:=0
var events:Array[String]=[]

func check(ok:bool,what:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: ",what)
func _initialize()->void:_run.call_deferred()

func advance(table,dt:float,tally:int)->void:
 for i in range(tally):table._process(dt)

func click(target:Button)->void:
 for pressed:bool in [true,false]:
  var event:=InputEventScreenTouch.new()
  event.index=3;event.position=target.get_global_rect().get_center();event.pressed=pressed
  root.push_input(event,true)
  await process_frame

func _run()->void:
 root.size=Vector2i(960,540)
 Input.emulate_mouse_from_touch=false
 var seed_value:=42
 var s:=Rules.create(seed_value);s["night"]=Watch.create(seed_value)
 var t=Table.new()
 t.setup(s,func(a):events.append(a),true);root.add_child(t)
 await process_frame
 var n:Dictionary=s.night
 var initial_camera:Camera3D=t.camera
 check(t.yard.bags.size()==6 and t.alarm_face.text.begins_with("20:"),"one real yard with six bag nodes and an in-world alarm clock")
 check("12:00" in t.shift_countdown.text,"full twelve-minute countdown uses minutes and seconds")
 var cards:Node3D=t.cards
 await click(t.view_button)
 check(n.outside and t.cards==cards and t.camera==initial_camera,"touch opens window from the same world and preserves the 3D table")
 t._set_view(true,false)
 check(t.camera.transform.is_equal_approx(t.window_transform) and not t.camera.transform.is_equal_approx(t.table_transform),"window uses a distinct camera orientation in the same scene")
 var max_frame_step:=0.0
 var began:=false
 var last:=Vector3.ZERO
 var moved:=0.0
 for i in range(1900):
  if n.stage=="carry":break
  t._process(.05)
  if n.stage!="approach":continue
  if began:
   var step:float=t.yard.thief.position.distance_to(last)
   max_frame_step=maxf(max_frame_step,step);moved+=step
  began=true;last=t.yard.thief.position
 check(n.stage=="carry" and moved>4.0 and max_frame_step<.2,"thief approaches along a physical continuous path")
 var carry_pos:Vector3=t.yard.bags[0].position
 check(carry_pos.distance_to(t.yard.sack_spots[0])>.15 and carry_pos.distance_to(t.yard.thief.position)<1.0,"thief visibly carries that same sack")
 check(not t.dogs_button.disabled and t.salt.toggle.visible and not t.salt.model.visible,"dog and manual draw available without automatic pickup")
 await click(t.dogs_button)
 check(n.stage=="flee" and n.last=="dogs" and n.dogs>64,"native touch intercepts first theft and starts 65-second cooldown")
 t._process(.05)
 var same_sack:Node3D=t.yard.bags[0]
 check(t.yard.dogs[0].visible and same_sack.position.distance_to(carry_pos)<.3 and same_sack.position.distance_to(t.yard.sack_spots[0])>.1,"dogs enter and the same mesh starts a physical drop rather than snapping to heap")
 var prior:Vector3=same_sack.position
 var max_bag_step:=0.0
 for i in range(65):
  t._process(.05)
  max_bag_step=maxf(max_bag_step,same_sack.position.distance_to(prior));prior=same_sack.position
 check(same_sack==t.yard.bags[0] and same_sack.position.distance_to(t.yard.sack_spots[0])<.001 and max_bag_step<.50,"same sack returns continuously to its spot after the interception")
 check("До 09:00" in t.shift_countdown.text and "%" in t.status.text and "$" in t.status.text,"clock countdown, fraction and net pay have separate visible status")
 for i in range(2000):
  if n.stage=="approach":break
  t._process(.05)
 check(t.dogs_button.disabled and t.salt.toggle.visible and not t.salt.model.visible,"second visitor does not auto-draw during dog cooldown")
 t._intercept("bang")
 t._process(.05)
 check(n.stage=="flee" and n.last=="bang" and t.yard.flash>.5,"warning diverts visitor and triggers stylized light response")
 for i in range(7200):
  if n.lost>0:break
  t._process(.05)
 check(n.lost==1 and not t.yard.bags[0].visible and t.yard.bags[1].visible,"unintercepted visitor removes one physical sack, not all")
 check(t.yard.light_for(0)!=t.yard.light_for(Watch.DURATION*.52) and t.yard.light_for(Watch.DURATION*.52)!=t.yard.light_for(Watch.DURATION),"evening, night and dawn lighting are different")
 check(t.yard.darkness(Watch.DURATION*.52)>.99 and t.yard.darkness(Watch.DURATION*.93)<.35,"sky remains fully dark near the middle and brightens during the computed dawn")
 await click(t.view_button)
 check(not n.outside and t.camera==initial_camera and t.cards==cards,"touch can return to the original table without new deal")
 # Play all except the final move through the same FreeCell rules. Exercise
 # the actual table's completion callback with the final interaction.
 var deal:=Rules.certified_deal(seed_value)
 for i in range(deal.solution.size()-1):
  var row:Array=deal.solution[i]
  var result:=Rules.move(s,row[0],row[1],row[2],false)
  if not result.ok:check(false,"rules accept all certificate moves in watch mode");break
 t._redraw_cards(false)
 var finish:Array=deal.solution[-1]
 t._activate(Vector2i(finish[0],finish[1]))
 t._activate(Vector2i(finish[2],-1))
 check(s.done and not events.has("win") and not events.has("morning"),"cards do not immediately pay out during the night")
 t._set_view(true,false)
 check(n.outside,"window controls stay usable after solving the cards")
 var loops:=0
 while not n.finished and loops<ceili(Watch.DURATION/.05)+2:
  t._process(.05)
  loops+=1
 check(n.finished and Watch.clock(n)=="09:00" and n.seconds==720.0 and events.count("morning")==0,"after 12 minutes of small active-time steps, morning still waits for the audio tail")
 check("00:00" in t.shift_countdown.text and t.alarm_face.text=="09:00","physical alarm and active countdown use different clocks")
 advance(t,.05,30)
 check(events.count("morning")==1 and Watch.pay(s)<=100 and Watch.pay(s)>=0,"only one morning callback and real bag deductions")
 advance(t,.05,40)
 check(events.count("morning")==1,"morning remains idempotent on later frames")
 print("Guard yard: %d checks, %d failures."%[checks,failures])
 quit(1 if failures>0 else 0)
