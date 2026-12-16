extends SceneTree
const Game=preload("res://scripts/game.gd")
var checks:=0
var failures:=0
var g
func check(ok:bool,what:String):
 checks+=1
 if not ok:failures+=1;printerr("FAIL: ",what)
func _initialize():run.call_deferred()
func frames():
 await physics_frame;await physics_frame;await process_frame;await process_frame
func tap(b:Button):
 check(b.is_visible_in_tree() and not b.disabled,"tap target visible and enabled: "+b.text)
 var center=b.get_global_rect().get_center()
 for pressed in [true,false]:
  var t:=InputEventScreenTouch.new()
  t.index=7;t.pressed=pressed;t.position=center
  root.push_input(t,true)
  await process_frame
 await frames()
func run():
 root.size=Vector2i(960,540)
 g=Game.new();root.add_child(g);await process_frame
 g.start_level(42,8);g.resume();g.sound.muted=true
 var s=g.strategy.state
 var h=g.view.hud
 for kind in ["house","civil_admin","police","hospital"]:
  s.time=420.0 if kind=="house" else 10.0
  var site:Dictionary
  for candidate in g.building_portals.by_id.values():
   if candidate.kind!=kind:continue
   site=g.building_portals.resolve(g.level,candidate.id)
   if site.is_empty():continue
   g.player.position=site.approach
   g.level.stream_at(g.player.position,true)
   g.camera.reset_smoothing();g.camera.force_update_scroll()
   g.external_action_age=0.0
   await frames()
   if g.nearby_building().get("id")==site.id:break
  await tap(h.building_button if h.building_button.visible else h.interact)
  check(g.mode=="building","through visible facade "+kind)
  if g.mode!="building":quit(1);return
  var room=g.separated
  check(not room.people.is_empty() and not room.person_slots.is_empty(),"resident anchored: "+kind)
  if room.person_slots.is_empty():quit(1);return
  var id=room.people[0].id
  var cell=room.plan.anchors[room.person_slots[id]]
  for direction in [Vector2i.RIGHT,Vector2i.LEFT,Vector2i.UP,Vector2i.DOWN,Vector2i.ZERO]:
   var point=room._centre(cell+direction)
   if room._clear(point):
    room.avatar=point
    if room.person_nearby().get("resident","")==id:break
  await frames()
  var b:Button=h.building_button if h.building_button.visible else h.interact
  print(kind," click ",b.text," resident ",id)
  check("Говорить" in b.text,"person has action independent of furniture and service")
  await tap(b)
  if g.mode=="dialogue":
   check(g.merchant.case_id==id and g.view.panel.visible,"living witness dialogue opened")
   print("witness conversation opened: ",g.merchant.case_id)
   g.resume();await frames();check(g.separated==room and room.visible,"same room after conversation")
  else:check(room.speaking_to==id and is_instance_valid(room.speech) and room.speech.is_visible_in_tree() and not room.reply.text.is_empty(),"real touch opens reply: "+kind)
  if is_instance_valid(room.reply):
   var prev=room.reply.text
   print("reply: ",prev)
   await tap(b)
   check(prev!=room.reply.text,"second native tap advances conversation")
  if kind!="house":
   s.time=440.0;room._refresh_people()
   check(room.people.any(func(r):return r.get("duty",false)),"night duty")
  if kind=="house":
   check(h.dodge.visible and h.map_button.visible and h.tonic.visible and h.heal.visible,"ordinary controls available indoors")
   g.inventory.counts.speed=1
   await frames();await tap(h.tonic)
   check(g.inventory.boost>0,"tonic works")
   await tap(h.dodge)
   check(room.motion.stamina<room.motion.MAX_STAMINA and room.motion==g.player.locomotion,"real dodge spends shared stamina")
   check(g._try_indoor_shot(Vector2(722,395)) and g.player.cooldown>0.0,"fire cycle without pursuers uses the same cooldown")
   await tap(h.quick_slots[-1]);check(g.mode=="inventory","inventory opens")
   g.resume();await frames();check(g.mode=="building" and g.separated==room and room.visible,"same room after inventory")
  g._close_separate();await frames()
 print("Civic touch: ",checks," checks, ",failures," failures")
 quit(1 if failures else 0)
