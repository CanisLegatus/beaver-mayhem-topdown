extends "res://tests/jobs_city_boundary.gd"
## Deterministic two-person fixture; real pointer capture/keyboard routing.
const NPC=preload("res://scripts/systems/npc.gd")
var a:Node2D
var b_actor:Node2D
var centre:Vector2
var normal:Vector2
var spot:Vector2

func actors(first:float,second:float)->void:
 a.position=centre+normal*first
 b_actor.position=centre+normal*second
 a.afraid=false
 await frames(4)

func click_phase(down:bool)->void:
 var event:=InputEventMouseButton.new()
 event.button_index=MOUSE_BUTTON_LEFT;event.position=spot;event.pressed=down
 root.push_input(event,true)
 await process_frame

func close_dialogue()->void:
 key(KEY_ESCAPE)
 await frames(8)

func _run()->void:
 Input.emulate_mouse_from_touch=false
 root.size=Vector2i(1200 if "wide" in OS.get_cmdline_user_args() else 960,540)
 g=Game.new();root.add_child(g);await process_frame
 g.start_level(42,8);g.resume();g.sound.muted=true;g.set_immortal(true)
 b=g.work_board;h=g.view.hud
 var p:Dictionary=b.nearest("courier",g.player.position)
 await locate(p.approach)
 centre=g.player.position;normal=p.normal
 var chunk=g.level.loaded[Vector2i((centre/800.).floor())]
 a=NPC.new();a.setup(g,"keeper",centre+normal*23);a.role="citizen";a.name="Probe_A"
 b_actor=NPC.new();b_actor.setup(g,"keeper",centre+normal*66);b_actor.role="citizen";b_actor.name="Probe_B"
 for npc in [a,b_actor]:
  chunk.add_child(npc);chunk.npcs.append(npc);npc.set_process(false)
 await frames(12)
 check(b.badge.visible and h.interact.visible and h.building_button.visible,"Work / Entry / Talk all simultaneously live")
 check(g.nearby_npc()==a and h.interact.text=="E · ГОВОРИТЬ","A at press")
 spot=h.interact.get_global_rect().get_center()
 var work_focus:Vector2=b.badge.get_global_rect().get_center()

 pointer(spot,true,7)
 await actors(77.,19.)
 check(g.nearby_npc()==b_actor and h.interact.text=="E · ГОВОРИТЬ","B now closest; on-screen caption didn't change")
 pointer(spot,false,7)
 await frames(6)
 check(g.mode=="greet" and g.merchant==a,"release speaks to reachable A, not newly closer B")
 await close_dialogue()

 await actors(23.,66.)
 pointer(spot,true,7)
 await actors(115.,19.)
 pointer(spot,false,7);await frames(6)
 check(g.mode=="playing" and h.talk_note.visible,"A out of range; no fallback to B, clear feedback")
 await actors(23.,66.)
 await click_phase(true)
 await actors(113.,117.)
 await click_phase(false)
 await frames(4)
 check(g.mode=="playing" and h.talk_note.visible,"mouse gives feedback even when talk disappears")

 await actors(23.,66.)
 await click_phase(true)
 await actors(77.,19.)
 await click_phase(false)
 await frames()
 check(g.mode=="greet" and g.merchant==a,"mouse release locks the same identity")
 await close_dialogue()

 await actors(23.,66.)
 pointer(spot,true,7);await frames(2)
 a.afraid=true
 pointer(spot,false,7);await frames(6)
 check(g.mode=="playing" and h.talk_note.visible,"panic rejects captured actor")

 await actors(23.,66.)
 pointer(spot,true,7);await frames(2)
 g.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
 await frames(3)
 key(KEY_ESCAPE);await frames(3)
 pointer(spot,false,7);await frames(4)
 check(g.mode=="playing" and not a.talking,"focus loss clears the held finger")

 pointer(spot,true,7);await frames(2)
 key(KEY_G)
 await frames(6)
 pointer(spot,false,7);await frames(6)
 check(g.mode=="building" and g.active_portal.id==p.id and not b.badge.visible and not a.talking,"G enters before release; no stale dialogue")
 key(KEY_ESCAPE);await frames(14)

 await actors(23.,66.)
 pointer(spot,true,7);await frames(3)
 pointer(work_focus,true,8);await frames(3)
 pointer(work_focus,false,8);await frames(4)
 pointer(spot,false,7);await frames(4)
 check(g.mode=="jobs" and b.screen.page=="list" and not a.talking,"second finger chooses Work without passing the old touch to A")
 touch=false
 await label("На улицу")
 await actors(23.,66.)
 key(KEY_E);await frames(6)
 check(g.mode=="greet" and g.merchant==a,"keyboard E still opens normal dialogue")
 print("NPC target guard ",root.size," ",checks," checks, ",failures," failures.")
 g.queue_free();await process_frame;await process_frame;quit(1 if failures>0 else 0)
