extends "res://tests/jobs_city_boundary.gd"
func _run()->void:
 Input.emulate_mouse_from_touch=true
 root.size=Vector2i(1200 if "wide" in OS.get_cmdline_user_args() else 960,540)
 g=Game.new();root.add_child(g);await process_frame
 g.start_level(42,8);g.resume();g.sound.muted=true;g.set_immortal(true)
 b=g.work_board;h=g.view.hud
 var address:Dictionary=b.nearest("courier",g.player.position)
 await locate(address.approach)
 await touch_control(b.badge,"employer")
 await label(C.title("courier"))
 await label("Забрать")
 if b.contract.is_empty():quit(1);return
 await label("К смене")
 await label("На улицу")
 var order:Dictionary=b.contract.shift.orders[b.contract.shift.target]
 var customer:Dictionary=b.resolve(order.site)
 await locate(customer.approach)
 var point:Vector2=b.badge.get_global_rect().get_center()
 var before:String=b.badge.text
 check(b.badge.visible and before.begins_with("На месте"),"courier at route destination")
 pointer(point,true,7)
 for ignored in 83:await physics_frame
 var after:String=b.badge.text
 print("Held Work while clock ticked: ",before," -> ",after)
 check(before!=after,"timer really changed by ≥1 second")
 pointer(point,false,7);await frames(6)
 check(g.mode=="jobs" and b.screen.page=="manifest","same delivery, clock must not swallow release")
 await label("К смене")
 await label("На улицу")
 pointer(point,true,7);await frames(4)
 var old:int=b.contract.shift.target
 check(b.contract.shift.orders.size()>1,"fixture has another order")
 var orders:Dictionary=b.contract.shift
 orders.target=(old+1)%orders.orders.size()
 await frames(4)
 pointer(point,false,7);await frames(6)
 check(g.mode=="playing","a genuinely changed order does cancel")
 orders.target=old
 await frames(14)
 var before_mouse:String=b.badge.text
 var event:=InputEventMouseButton.new()
 event.button_index=MOUSE_BUTTON_LEFT;event.position=point;event.pressed=true
 root.push_input(event,true)
 await frames(83)
 check(b.badge.text!=before_mouse,"mouse down while real clock advances")
 event.pressed=false;root.push_input(event,true);await frames(6)
 check(g.mode=="jobs" and b.screen.page=="manifest","mouse works over evolving caption")
 print("Courier Work clock ",root.size," ",checks," checks, ",failures," failures.")
 g.queue_free();await process_frame;await process_frame;quit(1 if failures>0 else 0)
