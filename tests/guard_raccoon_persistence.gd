extends "res://tests/jobs_test.gd"
const R=preload("res://scripts/jobs/guard_raccoon_state.gd")
const Context=preload("res://tests/guard_context_fixture.gd")
const Store=preload("res://scripts/investigation/save_store.gd")
func _run():
 Input.emulate_mouse_from_touch=false;root.size=Vector2i(960,540)
 g=Game.new();root.add_child(g);await process_frame
 if g.level.model.generation!=8:g.start_level(42,8)
 g.resume();g.sound.muted=true;g.set_immortal(true);b=g.work_board
 var site:Dictionary=b.nearest("guard",g.player.position)
 if site.is_empty():printerr("FAIL no guard site");quit(2);return
 await walk_fixture(site);b.open();b.sign_up("guard",site.id)
 if not is_instance_valid(b.screen) or b.contract.get("id")!="guard":printerr("FAIL actual guard contract");quit(2);return
 var table:Control=b.screen.content
 var night:Dictionary=b.contract.shift.night
 night.raccoons=R.seed_state(int(night.seed),8,2.)
 night.raids=[];night.radio={};night.chatter=[]
 b.leave();b.open()
 table=b.screen.content;table.set_process(false)
 if not Context.checked_in(table):printerr("FAIL paid campaign check-in fixture");quit(2);return
 var rc=table.raccoons
 check(rc.state.count==8 and rc.actors.size()==8,"real campaign table with preloaded cast")
 var initial:Dictionary=b.guard_stock.duplicate()
 for i in range(1,2401):
  night.seconds=float(i)*.125;rc.advance(.125)
  if b.guard_stock!=initial and rc.state.actors.any(func(a):return a.inside):break
 var delay:int=rc.call_service()
 check(delay>=180 and delay<=300 and b.guard_stock!=initial,"actual intrusion and in-progress call exist")
 var exact:Dictionary=rc.state.duplicate(true)
 var exact_stock:Dictionary=b.guard_stock.duplicate(true)
 var exact_seconds:float=night.seconds
 var remaining:int=rc.service_remaining()
 b.leave();await process_frame
 var snapshot:Dictionary=b.snapshot()
 var path:="user://guard_raccoon_state_codec.dat"
 var out:=FileAccess.open(path,FileAccess.WRITE);out.store_var(snapshot);out.close()
 var f:=FileAccess.open(path,FileAccess.READ);var raw:Dictionary=f.get_var(false);f.close()
 # This is the exact Variant codec and work board snapshot/restore path
 # used by SaveStore. Preserve every Vector3, route and individual clock.
 check(raw.active.shift.night.raccoons==exact and raw.guard_stock==exact_stock,"disk Variant codec preserves actual cast and stocks")
 b.restore(raw);b.open()
 if not is_instance_valid(b.screen) or b.contract.get("id")!="guard":printerr("FAIL actual resume");quit(2);return
 table=b.screen.content;table.set_process(false)
 rc=table.raccoons
 check(rc.state==exact and b.guard_stock==exact_stock and table.night.seconds==exact_seconds,"recreated actual campaign booth holds exact in-flight actors")
 check(rc.service_remaining()==remaining,"remaining service delay unchanged")
 check(rc.state.actors.any(func(a):return a.inside and a.pos is Vector3),"restored indoor animals stay in room")
 var before_stock:Dictionary=b.guard_stock.duplicate()
 rc.advance(0.0)
 check(b.guard_stock==before_stock,"same timestamp resume never consumes or charges twice")
 print("RACCOON PERSISTENCE ",checks-failures,"/",checks)
 g.queue_free();await process_frame;await process_frame
 quit(int(failures>0))
