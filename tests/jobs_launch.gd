extends "res://tests/jobs_test.gd"
# Gate actual entry points, not just the number of job definitions. Keep
# unfinished shifts from preview saves, but never offer new hidden contracts.
const EXPECT=["guard","clerk","courier","loader","baker"]
const Legacy=preload("res://scripts/jobs/services.gd")

func _list(expected:Array)->void:
 var ids:Array=[]
 var boxes:Array[Rect2]=[]
 for node in b.screen.content.get_children():
  if not node is Button or not node.has_meta("job_id"):continue
  var id=node.get_meta("job_id")
  ids.append(id)
  var rect=node.get_global_rect()
  check(root.get_visible_rect().encloses(rect) and rect.size.y>=60,"unclipped launch card "+id)
  for other in boxes:check(not other.intersects(rect),"separate cards "+id)
  boxes.append(rect)
 check(ids==expected,"exact visible titles: "+str(ids))
 for id in C.LIST:
  check((find_button(b.screen,C.title(id))!=null)==expected.has(id),"no hidden buttons "+id)

func _run():
 Input.emulate_mouse_from_touch=true
 root.size=Vector2i(960,540)
 g=Game.new();root.add_child(g);await process_frame
 if g.level.model.generation!=8 or g.world_seed!=42:g.start_level(42,8)
 g.resume();g.sound.muted=true;g.set_immortal(true);b=g.work_board
 check(b.hiring==EXPECT,"only the five approved public offers")
 var money=g.money
 for id in b.vacancies():check(id in EXPECT,"no hidden address in job search")
 for size in [Vector2i(960,540),Vector2i(1200,540)]:
  root.size=size
  touch=size.x==960
  await process_frame
  await tap(g.view.hud.pause_button.get_global_rect().get_center());await press("РАБОТА")
  if find_button(g.view.panel,"Все вакансии"):await press("Все вакансии")
  _list(EXPECT)
  for id in C.LIST:
   if id in EXPECT:continue
   b.select(id,"ignored");b.sign_up(id,"ignored")
   check(g.mode=="jobs" and b.offer=="" and b.contract.is_empty(),"cannot hire hidden job "+id)
  await press("На улицу")
  for id in EXPECT:
   var p=b.nearest(id,g.player.position)
   if p.is_empty():check(false,"missing address "+id);quit(1);return
   await walk_fixture(p)
   for i in 12:await physics_frame
   if not b.badge.visible:check(false,"missing local badge "+id);quit(1);return
   await tap(b.badge.get_global_rect().get_center())
   var local:Array=[]
   for known in EXPECT:
    if C.accepts(known,p):local.append(known)
   _list(local)
   await press(C.title(id))
   check(b.screen.page=="detail","correct local entry "+id)
   await press("На улицу")
 check(g.money==money,"previewing jobs costs nothing")
 var p=b.nearest("farmer",g.player.position)
 var draft={"number":1,"site":p.id,"address":b.address_key(p),"id":"farmer","variant":42,"debit":0,"shift":Legacy.create("farmer",42)}
 b.restore({"schema":1,"serial":1,"offer":"farmer","route":p.id,"active":draft})
 check(b.contract==draft and b.hiring==EXPECT and b.offer=="","preserve hidden preview state without reopening hiring")
 b.restore({"schema":1,"serial":1,"offer":"farmer","route":p.id,"active":{}})
 check(b.contract.is_empty() and b.route=="" and b.offer=="" and g.money==money,"no dangling route to unavailable work")
 g.queue_free();await process_frame;await process_frame
 print("Launch directory: ",checks," checks, ",failures," failures.")
 quit(1 if failures>0 else 0)
