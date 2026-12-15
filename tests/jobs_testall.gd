extends "res://tests/jobs_test.gd"
const Services=preload("res://scripts/jobs/services.gd")
const Craft=preload("res://scripts/jobs/craft.gd")
const Yard=preload("res://scripts/jobs/yard.gd")
var presses=0
var minimum=Vector2(1000,1000)

func action(i:int)->void:
 var target:Button
 for el in b.screen.content.get_children():
  if el is Button and el.get_meta("shift_action",-1)==i:target=el
 if not is_instance_valid(target) or target.disabled:
  printerr("Missing action ",i," / ",b.contract.get("id","?")," / ",b.screen.page)
  quit(1)
  await process_frame;return
 var rect=target.get_global_rect()
 check(root.get_visible_rect().encloses(rect),"onscreen "+target.text)
 minimum=minimum.min(rect.size)
 var old=b.screen.content
 await tap(rect.get_center())
 check(not is_instance_valid(old) or old!=b.screen.content,"replaced action: "+str(i))
 presses+=1

func switch_input(i:int)->void:
 touch=bool((i%2)==0)
 root.size=Vector2i(1200,540) if i%4 in [0,1] else Vector2i(960,540)

func farm_plan(s):return preload("res://tests/jobs_farm_fixture.gd").actions(s)

func bake_visible(s:Dictionary) -> void:
 for i in 4:
  if s.orders[i].closed!=0:continue
  var row:Dictionary=s.orders[i]
  var recipe:Array=Craft.Bakery.RECIPES[row.sku]
  while s.q<row.arrive:await process_frame
  await action(i)
  await action(19+recipe[5])
  await action(3+row.qty)
  while Craft.Bakery.tray_state(s.racks[s.rack],s.q)<2:await process_frame
  await action(24)
  while s.ovens[0].tray.get("energy",99999)<recipe[4]:await process_frame
  await action(25)
  await action(9)
 await action(12)

func solve(id,s):
 var path=[]
 match id:
  "farmer":path=farm_plan(s)
  "radio":
   var radio=preload("res://scripts/jobs/radio_model.gd")
   var target:Dictionary=s.carriers.filter(func(row):return row.code==s.goal)[0]
   if not s.narrow:await action(4)
   for step in 50:
    var goal:=roundi(radio.center(target,s.clock,s.level))
    var gap:int=goal-s.dial
    if gap==0:break
    await action(0 if gap<=-6 else 3 if gap>=6 else 1 if gap<0 else 2)
   for frame in 400:
    if radio._can_record(s,radio.sense(s)):break
    await process_frame
   await action(5)
   for frame in 1600:
    if s.capture<0:break
    await process_frame
   check(s.tape>=0,"recorded real packet")
   await create_timer(.11).timeout
   for digit in target.data:await action(6+digit)
   await action(9)
  "electrician":
   for i in 6:path.append(i);path.append(6+s.solution[i])
   path.append(10)
  "plumber":
   for i in 16:
    if s.proof[i]>=0:
     for step in posmod(s.proof[i]-s.rot[i],4):path.append(i)
   path.append(16)
  "cleaner":path=s.reference.duplicate()
  "picker":path=Yard.Picker.score_plan(s,true).inputs
  "saw":
   var used=[]
   for k in 6:
    if k in used:continue
    path.append(int(used.size()/2));path.append(3+k);used.append(k)
    for j in 6:
     if j not in used and s.deck[j]+s.deck[k]==12:
      used.append(j);path.append(3+j);break
  "dispatch":
   path=s.proof.duplicate()
   path.append(6)
  "surveyor":
   var survey=preload("res://scripts/jobs/survey_shift.gd")
   for k in survey.proof(s):
    path.append(survey.N+k);path.append(survey.PRIMARY)
   path.append(s.target);path.append(survey.PEG)
  "baker":await bake_visible(s)
  "sorter":
   for j in 14:
    if Yard.Match.complete(s):break
    var moves=Yard.Match.hint(s)
    if moves.is_empty():break
    await action(moves[0])
    await action(moves[1])
    var limit=Time.get_ticks_msec()+6000
    while not s.fx.is_empty() and Time.get_ticks_msec()<limit:await process_frame
   await action(32)
  "fish":
   var fish=preload("res://scripts/jobs/fishing_shift.gd")
   for k in 3:
    await action(6+fish.depth_for(s.species,s.level))
    await action(9+s.species)
    await action(0)
    while s.phase=="wait":await process_frame
    await action(1)
    while s.phase=="hook":
     if s.distance<=1.45 and s.strain>=.18 and s.strain<=.84:
      await action(5);break
     var command:=4 if s.strain>.86 else 3 if s.beat==2 and s.force>.53 and s.strain>.20 else 2
     if s.fight!=["reel","neutral","release"][command-2]:await action(command)
     await process_frame
    check(s.fish==k+1,"species landed through visible tactic and net")
 for j in path:
  if s.done:break
  await action(j)

func _run():
 Input.emulate_mouse_from_touch=true
 g=Game.new();root.add_child(g);await process_frame
 if g.level.model.generation!=8:g.start_level(42,8)
 g.resume();g.sound.muted=true;g.set_immortal(true)
 b=g.work_board
 b.hiring=C.LIST.keys() # Internal catalogue fixture, not a launch menu.
 var ids=Yard.KEYS+Craft.KEYS+Services.JOB_IDS
 check(C.LIST.size()==16,"full list")
 for index in ids.size():
  var id=ids[index]
  switch_input(index);await process_frame
  print("ENTER ",id," ",root.size," ",("touch" if touch else "mouse"))
  await start(id)
  var cash=g.money
  var s=b.contract.shift
  await solve(id,s)
  check(b.screen.page=="receipt" and b.contract.is_empty(),"finished "+id)
  check(g.money>cash and g.money<=cash+C.wage(id),"pay "+id)
  if not b.contract.is_empty():
   printerr(id," unfinished: ",s);quit(1);return
  var balance=g.money
  b.action(3)
  check(balance==g.money,"no second pay "+id)
  await press("На улицу")
  print("PAID ",id," $",balance-cash)
 print("All auxiliary shifts ",checks," checks, ",failures," failures. Inputs: ",presses," minimum button ",minimum)
 g.queue_free();await process_frame;await process_frame;quit(1 if failures>0 else 0)
