extends SceneTree
const Kitchen=preload("res://scripts/kitchen/room.gd")
var room
var n:=0
var bad:=0
func _initialize():go.call_deferred()
func ok(test:bool,label:String):
 n+=1
 if not test:bad+=1
 print("PASS " if test else "FAIL ",label)
func frames(count:int):
 for i in count:await physics_frame
 await process_frame
func go():
 root.size=Vector2i(960,540)
 room=Kitchen.new();room.touch_controls=true;root.add_child(room)
 await frames(5)
 room.hover_enabled=false
 var st=room.stage
 var spout:Vector3=st.position_of("faucet_lip")
 st.player.position=spout+Vector3(0,-.55,.55)
 room._choose("faucet");room._activate_primary();await frames(6)
 ok(room.stream_on and st.flow.visible,"faucet opened, stream visible")
 ok(st.faucet_endpoint.distance_to(st.position_of("faucet_drain"))<.001,"unobstructed jet ends at drain")
 var cup=st.get_prop("cup")
 cup.global_position=spout-Vector3.UP*.15
 var before:float=room.sim.volume("cup")
 await frames(30)
 var after:float=room.sim.volume("cup")
 ok(after>before and st.faucet_endpoint.y>st.position_of("faucet_drain").y,"jet stops on cup, volume increases")
 print("cup volume ",before," -> ",after)
 room._choose("faucet");room._activate_primary();await frames(16)
 ok(is_equal_approx(room.sim.volume("cup"),after) and not st.flow.visible,"no flow or additions when closed")
 room.sim.add("board","potato",120.)
 room._choose("knife");room._activate_primary()
 room._choose("board");room._begin_work("board")
 var c:int=room.sim.vessels.board.parts.size()
 var m:float=room.sim.mass("board")
 room._tool_swipe(Vector2(50,0))
 ok(room.gesture_type=="chop" and room.gesture_time>0,"knife stroke animates")
 ok(room.sim.vessels.board.parts.size()>c and is_equal_approx(m,room.sim.mass("board")),"actual food pieces split; mass conserved")
 print("parts ",c," -> ",room.sim.vessels.board.parts.size(),"; grams ",room.sim.mass("board"))
 print("WORKBENCH ",n-bad,"/",n)
 quit(0 if bad==0 else 1)
