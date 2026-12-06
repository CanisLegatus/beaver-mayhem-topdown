extends SceneTree

const Game=preload("res://scripts/game.gd")
var failures=0

func _initialize():call_deferred("run")

func check(ok:bool,label:String):
 print("PASS " if ok else "FAIL ",label)
 if not ok:failures+=1

func run():
 var game=Game.new()
 root.add_child(game)
 game.start_level(42);game.resume();game.sound.muted=true
 var rt=game.strategy;var s=rt.state
 rt.set_process(false);game.level.set_process(false)
 rt.update_simulation_locality()
 var data=game.level.model.investigation
 var search=data.people.values().filter(func(p):return p.alive and p.id.begins_with("citizen-") and not s.simulates_province(s.key(p.home_cell)))
 if search.is_empty():push_error("No distant resident fixture");quit(1);return
 var resident=search[0];var previous=resident.position;var stamp=resident.get("simulated_at",-1)
 var candidates=rt.resident_candidates(data)
 var far_t=s.territories[s.key(resident.home_cell)]
 if far_t.militia.is_empty():push_error("No distant patrol fixture");quit(1);return
 var guard=far_t.militia[0];var guard_pos=guard.position;var guard_hp=guard.hp
 s.tick_interval=1000000.0
 for i in range(20):
  s.advance(.5,true)
  s.living.pump_residents(s,Time.get_ticks_usec()+100000)
  s.pump_patrols(Time.get_ticks_usec()+100000)
 check(resident.position==previous and resident.get("simulated_at",-1)==stamp and not candidates.has(resident.id)
  and s.living.pending_residents.is_empty() and not game.level.model.civilians.route_jobs.has(resident.id),
  "offscreen neither queues a resident nor advances their coordinate")
 check(guard.position==guard_pos and guard.hp==guard_hp and not s.pending_patrols.has(far_t.id),
  "offscreen garrison stays authoritative with no patrol movement")
 game.player.position=resident.position
 game.level.stream_at(game.player.position,true)
 rt.update_simulation_locality()
 check(rt.resident_candidates(data).has(resident.id),"local resident identity is eligible upon arrival")
 for i in range(3):rt.update_civilians()
 var seen={}
 var stable=true
 for chunk in game.level.loaded.values():
  for npc in chunk.npcs:
   if not is_instance_valid(npc) or npc.is_queued_for_deletion():continue
   if seen.has(npc.case_id):stable=false
   seen[npc.case_id]=true
 check(stable and not seen.is_empty(),"local materialization does not duplicate IDs")
 print("FAR RESIDENCY candidates_before=",candidates.size()," population=",data.people.size()," failures=",failures)
 game.queue_free()
 await process_frame
 await process_frame
 quit(0 if failures==0 else 1)
