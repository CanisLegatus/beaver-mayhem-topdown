extends SceneTree
const PowerFixture=preload("res://tests/guard_power_fixture.gd")
const Context=preload("res://tests/guard_context_fixture.gd")
# Drive the ordinary public test-shift menu. Use -- capture=/path in graphical builds.
const Game=preload("res://scripts/game.gd")
const Rules=preload("res://scripts/jobs/freecell.gd")
const Night=preload("res://scripts/jobs/guard_night.gd")
var capture:=""
var post_change:=true
var checks:=0
var failures:=0
func _initialize()->void:_run.call_deferred()
func check(ok:bool,what:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: ",what)
func step(at:Vector2,pressed:bool,touch:bool)->void:
 if touch:
  var e:=InputEventScreenTouch.new()
  e.index=0;e.pressed=pressed;e.position=at;root.push_input(e,true)
 else:
  var e:=InputEventMouseButton.new()
  e.button_index=MOUSE_BUTTON_LEFT;e.position=at;e.pressed=pressed;root.push_input(e,true)
 await process_frame
func tap(at:Vector2,touch:=false)->void:
 await step(at,true,touch)
 await step(at,false,touch)
func click(b:Button)->void:
 await tap(b.get_global_rect().get_center())
func shot(name:String)->void:
 if capture.is_empty():return
 await RenderingServer.frame_post_draw
 await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_png(capture.path_join(name+".png"))==OK,"saved actual frame: "+name)
func local_rect(t:Control,node:VisualInstance3D)->Rect2:
 var lo:=Vector2(INF,INF);var hi:=Vector2(-INF,-INF)
 for i in 8:
  var p:Vector2=t.camera.unproject_position(node.global_transform*node.get_aabb().get_endpoint(i))*t.table_hit.size/Vector2(t.viewport.size)
  lo=lo.min(p);hi=hi.max(p)
 return Rect2(lo,hi-lo)
func world_bounds(node:Node3D)->AABB:
 var result:=AABB()
 var first:=true
 for mesh:MeshInstance3D in node.find_children("*","MeshInstance3D",true,false):
  if mesh.mesh==null:continue
  var box:AABB=mesh.global_transform*mesh.get_aabb()
  result=box if first else result.merge(box)
  first=false
 return result

func all_cards_on_cloth(t:Control)->bool:
 var mat:=Rect2(Vector2(-.55,-4.176),Vector2(1.10,.692))
 for card:Dictionary in t.positions:
  var p:Vector3=t.board_world(card.pos)
  var half:Vector2=Vector2(t.CARD_W,t.CARD_D)*float(t.BOARD_SCALE)*.5
  if not mat.encloses(Rect2(Vector2(p.x,p.z)-half,half*2.)):return false
 for slot:MeshInstance3D in t.slots.values():
  var bounds:AABB=slot.global_transform*slot.get_aabb()
  if not mat.encloses(Rect2(Vector2(bounds.position.x,bounds.position.z),Vector2(bounds.size.x,bounds.size.z))):return false
 return true

func deal_with_deep_cascade()->Dictionary:
 var state:=Rules.empty_state(7)
 var descending:Array=[]
 for r in range(13,0,-1):descending.append((0 if r%2==1 else 1)*13+r-1)
 var other:Array=[]
 for i in 52:
  if i not in descending:other.append(i)
 state.cols[0]=other.slice(0,6)+descending
 other=other.slice(6)
 for i in other.size():state.cols[i%7+1].append(other[i])
 return state

func install_deal(t:Control,deal:Dictionary)->void:
 for key in deal:
  if key!="night":t.state[key]=deal[key]
 t.state.dealt=true;t.state.level=0
 t._redraw_cards(false)

func _run()->void:
 for a in OS.get_cmdline_user_args():
  if a=="baseline":post_change=false
  if a.begins_with("capture="):capture=a.trim_prefix("capture=")
 seed(12345)
 root.size=Vector2i(2048,921)
 var g:=Game.new()
 root.add_child(g);await process_frame
 await click(g.view.panel.get_node("FrontMenu").actions.Districts)
 var jobs:Button=g.view.panel.get_node_or_null("OpenTestJobs")
 if is_instance_valid(jobs):await click(jobs)
 var lab:Button=g.view.panel.get_node_or_null("GuardShiftLab")
 check(is_instance_valid(lab),"guard test shift accessible from the real menu")
 if not is_instance_valid(lab):quit(1);return
 await click(lab)
 var elapsed:=0
 while (not is_instance_valid(g.view.guard_lab) or not is_instance_valid(g.view.guard_lab.screen.content)) and elapsed<2400:
  elapsed+=1;await process_frame
 if not is_instance_valid(g.view.guard_lab):quit(1);return
 var t:Control=g.view.guard_lab.screen.content
 var began:=Time.get_ticks_msec()
 while t.has_meta("guard_warming") and Time.get_ticks_msec()-began<120000:await process_frame
 if not preload("res://tests/guard_context_fixture.gd").checked_in(t):printerr("FAIL check-in fixture");quit(1);return
 check(not t.has_meta("guard_warming"),"native guard preloading completed before gameplay")
 t.set_process(false)
 install_deal(t,Rules.create(483))
 # Repeatable viewport framing and late-night power from the actual shift.
 t.night.seconds=Night.DURATION*.62
 t.night.raids=[]
 t._process(.15)
 await process_frame;await process_frame
 check(t.is_at_table(),"night shift begins at its physical solitaire desk")
 check(t.table_hit.size.x>1000. and root.size==Vector2i(2048,921),"real wide 2048x921 window geometry")
 var bounds:=Rect2(Vector2.ZERO,t.table_hit.size)
 var shown:=0
 var min_height:=INF
 var max_height:=0.
 for col in range(8):
  var pile:Array=t.state.cols[col]
  for row in pile.size():
   var label:Label3D=t.card_nodes[pile[row]].get_meta("rank_plate")
   var box:=local_rect(t,label)
   min_height=minf(min_height,box.size.y)
   max_height=maxf(max_height,box.size.y)
   shown+=1
   check(bounds.encloses(box),"projected rank is in the viewport: %d,%d"%[col,row])
   check(t._pick(box.get_center())==Vector2i(col,row),"tap target is the matching 3D card: %d,%d"%[col,row])
 print("rank height at physical 2048x921 display: %.2f – %.2f physical px"%[min_height*921/540,max_height*921/540])
 check(shown==52,"all 52 ranks reachable")
 check(all_cards_on_cloth(t),"all 52 cards and physical resting slots stay on the narrower mat")
 var clock:Node3D=t.board_space.get_node("DeskClock")
 var clock_box:=world_bounds(clock)
 var phone_box:=world_bounds(t.supply.props.phone)
 var radio_box:=world_bounds(t.supply.props.radio)
 check(absf(clock_box.position.y-.800)<.001 and clock_box.size.x>=.15 and clock_box.size.x<=.19,"real clock body 15–19cm and base on desk, not submerged")
 check(clock_box.end.x<-.55 and clock_box.position.z>=-4.33 and not clock_box.intersects(phone_box) and not clock_box.intersects(radio_box),"clock clear of felt, window edge, phone and radio")
 check(Rect2(Vector2.ZERO,Vector2(t.viewport.size)).has_point(t.camera.unproject_position(t.alarm_face.global_position)),"physical live clock display visible in ordinary card view")
 if post_change:check(min_height*921/540.>=20.,"smallest initial rank has at least 20 projected physical pixels")
 if post_change:check(t.card_font.generate_mipmaps and t.card_font.multichannel_signed_distance_field,"dedicated antialiased card font")
 PowerFixture.all_on(t)
 if post_change:check(t.card_fill.light_energy>0. and t.card_fill.light_cull_mask==t.CARD_INK_LAYER,"warm fill is restricted to board art")
 var render_size:Vector2i=t.viewport.size
 await shot("solitaire")
 var first:=Vector2i(0,t.state.cols[0].size()-1)
 var top:Label3D=t.card_nodes[t.state.cols[0][-1]].get_meta("rank_plate")
 await tap(t.table_hit.get_global_transform()*local_rect(t,top).get_center(),true)
 check(t.selected==first,"real touch selects the projected card")
 await tap(t.table_hit.get_global_transform()*Vector2(12.,t.table_hit.size.y-16.),true)
 check(t.selected.x<0,"touch on empty felt clears selection before the next pick")
 var move=Rules.hint(t.state)
 check(move.size()==3,"reference deal offers a legal move")
 if move.size()==3:
  var source:Label3D=t.card_nodes[t.state.cols[move[0]][move[1]]].get_meta("rank_plate") if move[0]<8 else t.card_nodes[t.state.free[move[0]-8]].get_meta("rank_plate")
  var n:int=t.state.moves
  await tap(t.table_hit.get_global_transform()*local_rect(t,source).get_center(),true)
  var target:int=move[2]
  var point:=local_rect(t,t.slots[target]).get_center()
  if target<8 and not t.state.cols[target].is_empty():point=local_rect(t,t.card_nodes[t.state.cols[target][-1]]).get_center()
  await tap(t.table_hit.get_global_transform()*point,true)
  check(t.state.moves==n+1,"real touch plays a legal move on the physical board")
 t.set_guard_power_available(false)
 check(t.shed_light.light_energy==0. and (not post_change or t.card_fill.light_energy==0.) and not t.alarm_face.visible,"blackout turns off both lights and the clock")
 await shot("blackout")
 t.set_guard_power_available(true)
 if post_change:check(t.card_fill.light_energy==0.,"repair leaves card fill off")
 PowerFixture.circuit(t,7,true)
 if post_change:check(t.card_fill.light_energy>0.,"manual desk breaker restores card fill")
 t._lamp_action()
 if post_change:check(t.card_fill.light_energy>0.,"old switch cannot bypass desk breaker")
 PowerFixture.circuit(t,7,false)
 if post_change:check(t.card_fill.light_energy==0.,"manual desk breaker turns off fill")
 PowerFixture.circuit(t,7,true)
 check(Context.window(t),"lookout fixture")
 await create_timer(.8).timeout
 check(t.night.outside and not t.view_in_motion and t.camera.transform.is_equal_approx(t.window_transform),"window view keeps eye rig and finishes tween")
 await shot("window")
 t._set_view(false)
 await create_timer(.7).timeout
 check(t.is_at_table() and t.camera.transform.is_equal_approx(t.table_transform),"return to desk restores table camera")
 check(Context.focus(t,"dog"),"physical Zhuchka context")
 await click(t.head_look.primary)
 await create_timer(.7).timeout
 check(t.dog_view and t.durak_panel.visible and t.camera.transform.is_equal_approx(t.durak_transform),"Zhuchka contextual action enters the authored Durak camera")
 check(t.viewport.size==render_size,"view changes do not resize the render target")
 t._set_view(false,false)
 var deep:=deal_with_deep_cascade()
 check(Rules.valid(deep) and deep.cols[0].size()==19,"deepest legal cascade fixture")
 install_deal(t,deep)
 check(all_cards_on_cloth(t),"all 52 cards including19-card cascade remain on cloth")
 t.low_quality=true
 root.size=Vector2i(960,540)
 for i in 4:await process_frame
 bounds=Rect2(Vector2.ZERO,t.table_hit.size)
 var prior_end:=-INF
 for row in deep.cols[0].size():
  var label:Label3D=t.card_nodes[deep.cols[0][row]].get_meta("rank_plate")
  var box:=local_rect(t,label)
  check(bounds.encloses(box) and t._pick(box.get_center())==Vector2i(0,row),
   "16:9 lower quality: real viewport sees and picks deep cascade row %d"%row)
  check(box.position.y>=prior_end-.1,"adjacent ranks do not overlap row %d"%row)
  prior_end=box.end.y
 await shot("deep-cascade")
 print("Guard solitaire readability: %d/%d."%[checks-failures,checks])
 g.queue_free();await process_frame
 quit(1 if failures>0 else 0)
