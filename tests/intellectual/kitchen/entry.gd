extends SceneTree
# Runs against the real existing kitchen scenes and cooking simulation.
const Room=preload("res://scripts/kitchen/room.gd")
const Sim=preload("res://scripts/kitchen/simulation.gd")
const Store=preload("res://scripts/intellectual/shared/store.gd")
const Registry=preload("res://scripts/intellectual/shared/registry.gd")
const Inventory=preload("res://scripts/systems/inventory.gd")
var checks:=0
var failures:=0
const VENUE="home:kitchen:qa"
func ck(b:bool,m:String):
 checks+=1
 if not b:failures+=1;printerr("FAIL KITCHEN ",m)
func _initialize()->void:_test.call_deferred()
func wait_host(room:Control)->bool:
 var deadline:=Time.get_ticks_msec()+12000
 while Time.get_ticks_msec()<deadline:
  if is_instance_valid(room.intellectual.host) and room.intellectual.host._ready_session and not room.intellectual.host.busy():return true
  await process_frame
 return false
func mount(sim,data:Dictionary,inv)->Control:
 var wrapper:=Control.new();root.add_child(wrapper);wrapper.size=Vector2(1280,720)
 var room:=Room.new();room.setup(null,Vector2.ZERO,sim);wrapper.add_child(room);room.size=wrapper.size
 room.setup_intellectual(data,VENUE,[],inv)
 return room
func press_more(room:Control,label:String)->bool:
 for b in room.more_list.get_children():
  if b is Button and b.text==label:
   b.pressed.emit();return true
 return false
func has_more(room:Control,label:String)->bool:
 for b in room.more_list.get_children():
  if b is Button and b.text==label:return true
 return false
func tap_scene(room:Control,pixel:Vector2)->void:
 var global_px:Vector2=room.scene.global_position+pixel*room.scene.size/Vector2(room.sub.size)
 var local_px:Vector2=room.get_global_transform_with_canvas().affine_inverse()*global_px
 for down in [true,false]:
  var e:=InputEventScreenTouch.new();e.position=local_px;e.index=7;e.pressed=down
  room._int_gui(e)
func tap_world_target(room:Control,local:Vector3)->void:
 var surface:Node3D=room.intellectual.host.surface
 tap_scene(room,room.stage.camera.unproject_position(surface.to_global(local)))
func capture(name_:String)->void:
 var folder:=OS.get_environment("KITCHEN_CAPTURE_DIR")
 if folder.is_empty():return
 await RenderingServer.frame_post_draw
 var img:=root.get_texture().get_image()
 if img!=null and not img.is_empty():img.save_png(folder.path_join(name_+".png"))
func _test()->void:
 root.size=Vector2i(1280,720)
 var sim=Sim.new();var data=Store.fresh();var inv=Inventory.new();inv.take_book("b.int.domino")
 var record=Store.create(data,"guard","cabinet:domino","domino",13)
 Store.move(data,record.id,"inventory","")
 var room:=mount(sim,data,inv);await process_frame
 ck(is_instance_valid(room.intellectual) and room.intellectual.camera==room.stage.camera and room.intellectual.scene==room.stage,"actual kitchen camera and scene binding")
 ck(room.select_intellectual_item(record.id),"select real held record")
 room._int_try_place()
 ck(record.location=="inventory","cannot place from entrance")
 room.stage.player.global_position=Vector3(.82,.82,.65)
 var initial_pos:Vector3=room.stage.player.global_position
 var real_table:Node3D=room.stage.anchors.table
 room._int_try_place()
 ck(record.location=="inventory","table initially cluttered, placement refused")
 # Test fixture only: move loose utensils to floor to model completed manual
 # clearing. Production code never moves a kitchen prop automatically.
 for prop:RigidBody3D in room.stage.props.values():
  prop.freeze=true;prop.global_position=Vector3(-2.2,.1,1.9)
 var recipe:Node3D=room.stage.anchors.recipe;var before:=recipe.global_position
 room._int_move_recipe()
 ck(recipe.global_position!=before and recipe.is_visible_in_tree(),"physical recipe book parked, not concealed")
 room._int_try_place()
 var ready:=await wait_host(room)
 ck(ready and record.location==VENUE and not record.anchor.is_empty(),"actual game placed on real free tabletop")
 if not ready:
  print("KITCHEN ENTRY ",checks-failures,"/",checks);quit(1);return
 await create_timer(.4).timeout
 ck(room.stage.player.global_position.distance_to(initial_pos)<.08,"camera lean never moves walking body")
 ck(room._int_viewing and room.intellectual.anchor.get_parent()==real_table,"same table physical anchor")
 var extent_px:=Rect2()
 var first_corner=true
 for node in room.intellectual.host.surface.find_children("*","MeshInstance3D",true,false):
  if node.mesh==null or not node.is_visible_in_tree():continue
  var bound:AABB=node.global_transform*node.get_aabb()
  for i in range(8):
   var px:Vector2=room.stage.camera.unproject_position(bound.get_endpoint(i))
   if first_corner:extent_px=Rect2(px,Vector2.ZERO);first_corner=false
   else:extent_px=extent_px.expand(px)
 var viewport_rect:=Rect2(Vector2.ZERO,Vector2(room.sub.size))
 ck(viewport_rect.encloses(extent_px) and extent_px.size.x>viewport_rect.size.x*.73 and extent_px.size.y>viewport_rect.size.y*.42,"actual game field fills viewport without clipping")
 ck(room._int_point_blocked(room.intellectual.anchor.global_position,.13),"cooking placement refuses game footprint")
 ck(room.sim==sim,"same live cooking simulation")
 # Compact setup menu must select the actual variant, actual participant count,
 # difficulty and fictional stake before a new ordinary game is started.
 room._actions()
 ck(press_more(room,"Новая партия…") and press_more(room,"Классическое"),"new Domino variant menu")
 ck(press_more(room,"Участников · 2") and press_more(room,"Участников · 3"),"participants selected through compact menu")
 ck(press_more(room,"Сложность · Обычный") and has_more(room,"Сложность · Сильный"),"difficulty selected through compact menu")
 ck(has_more(room,"Ставка · $0") and press_more(room,"Начать новую партию"),"explicit zero fictional stake and launch")
 ready=await wait_host(room)
 ck(ready and record.state.n==4 and record.state.difficulty==3 and record.state.variant=="classic" and int(record.get("escrow",0))==0,"actual new game uses selected player count and difficulty")
 await create_timer(.40).timeout
 # Ordinary team variants reject three players through the menu.
 room._actions();ck(press_more(room,"Новая партия…") and press_more(room,"Козёл"),"team variant config")
 ck(press_more(room,"Участников · 4") and has_more(room,"Участников · 2"),"team count cycles between two and four only")
 room._int_setup_open=false;room._actions()
 var until=Time.get_ticks_msec()+6000
 while (room.intellectual.host.busy() or int(record.state.turn)!=0) and Time.get_ticks_msec()<until:await process_frame
 var surface=room.intellectual.host.surface
 var chosen:Dictionary={}
 for a:Dictionary in room.intellectual.host.observation.actions:
  if a.type=="place" or a.type in ["draw","pass","next_round"]:chosen=a;break
 var rev_before:int=record.revision
 if chosen.get("type")=="place":
  var target_found=false
  for t:Dictionary in surface.targets:
   if t.action.type=="select" and t.action.tile==chosen.tile:tap_world_target(room,t.pos);target_found=true;break
  ck(target_found,"actual legal physical tile target")
 for t:Dictionary in surface.targets:
  if t.action.get("id","")==chosen.get("id","missing"):tap_world_target(room,t.pos);break
 until=Time.get_ticks_msec()+6000
 while record.revision==rev_before and Time.get_ticks_msec()<until:await process_frame
 ck(record.revision>rev_before,"touch gesture forwarded to real placed game and committed")
 await capture("kitchen_domino")
 until=Time.get_ticks_msec()+6000
 while room.intellectual.host.busy() and Time.get_ticks_msec()<until:await process_frame
 ck(room.open_intellectual_book("b.int.domino"),"owned inventory book opens on actual kitchen camera")
 if is_instance_valid(room.intellectual.reading_node):
  var reader:Node3D=room.intellectual.reading_node
  ck(reader.get_world_3d()==room.stage.get_world_3d() and reader.is_inspecting(),"closed 3D book in same kitchen")
  var hit:=Vector2(-1,-1)
  for yy in range(20,room.sub.size.y-20,12):
   for xx in range(20,room.sub.size.x-20,12):
    if reader.hit_book(Vector2(xx,yy)):hit=Vector2(xx,yy);break
   if hit.x>=0:break
  ck(hit.x>=0,"physical cover projected on real viewport")
  if hit.x>=0:tap_scene(room,hit)
  var book_deadline:=Time.get_ticks_msec()+12000
  while reader.is_inspecting() and Time.get_ticks_msec()<book_deadline:await process_frame
  ck(not reader.is_inspecting(),"own book opens by forwarded physical touch")
  await capture("kitchen_book")
  room._int_leave();await process_frame
  ck(not is_instance_valid(room.intellectual.reading_node) and inv.card_book_progress().get("books",{}).has("domino"),"reading progress persisted in actual inventory")
 # Selecting a printed exercise while the existing game is placed preserves
 # that live game and its escrow, creates only a distinct exercise record.
 var lesson={"game":"domino","variant":"block","seed":3,"options":{"players":2,"lesson":"block"}}
 var saved_state=record.state.duplicate(true);var saved_rev:int=record.revision
 var body_before:Vector3=room.stage.player.global_position
 room._int_exercise(lesson)
 var practice_id:String=room._int_selected
 var practice:Dictionary=data.instances.get(practice_id,{})
 ck(not practice.is_empty() and practice.id!=record.id and practice.seed==3 and practice.initial_variant=="block" and practice.practice and practice.state==null,"exact printed task separate canonical inventory record")
 ck(record.state==saved_state and record.revision==saved_rev and record.location==VENUE,"printed task preserves live game state")
 ck(room.stage.player.global_position.distance_to(body_before)<.08 and not room._int_captures(),"exercise selection does not teleport or enter modal")
 var count=data.instances.size()
 room._int_exercise(lesson)
 ck(data.instances.size()==count and room._int_selected==practice_id,"repeat task finds same persistent record")
 room._int_try_place()
 ck(practice.location=="inventory" and record.location==VENUE,"exercise cannot erase or overlap occupied table")
 var r=record.revision
 room._int_leave();await process_frame
 ck(not room._int_captures() and record.location==VENUE and is_instance_valid(room.intellectual.anchor),"return to cooking leaves actual game on table")
 ck(record.revision>=r,"state remains durable")
 await capture("kitchen_resume_cooking")
 var snapshot:Dictionary=room._snapshot_room()
 ck(snapshot.get("recipe_pose")==recipe.global_position,"recipe placement saved")
 room.sim.room_snapshot=snapshot
 room.cancel();room.get_parent().queue_free();await process_frame;await process_frame
 ck(record.location==VENUE,"exit kitchen preserves tabletop object")
 room=mount(sim,data,inv);await process_frame
 ready=await wait_host(room)
 ck(ready and record.location==VENUE and room.intellectual.glancing,"reopen kitchen restores same object without entering its modal")
 if ready:
  room.stage.player.global_position=Vector3(.82,.82,.65)
  room._int_take_spot(record.anchor);await process_frame
  ck(record.location=="inventory","take same physical instance back")
  for prop:RigidBody3D in room.stage.props.values():
   prop.freeze=true;prop.global_position=Vector3(-2.2,.1,1.9)
  ck(room.select_intellectual_item(practice_id),"same practice instance selected after reopening")
  room._int_try_place();ready=await wait_host(room)
  ck(ready and practice.location==VENUE and practice.state.variant=="block" and practice.seed==3 and practice.state.ends==[2,4] and practice.state.pass_count==1 and practice.state.hands[0]==[9,18],"exact book seed and legal prefix mounted on physical table")
  var restored=Store.restore(data)
  ck(restored.instances.has(practice_id) and restored.instances[practice_id].exercise_key==practice.exercise_key and restored.instances[practice_id].state==practice.state,"practice persists through canonical save/restore")
  room._actions();ck(press_more(room,"Помощь") and not has_more(room,"Найти решение"),"Domino has lawful hint only, no invented solver")
  room._int_take_spot(practice.anchor);await process_frame
  var hanoi:=Store.create(data,"inventory","test:hanoi","hanoi",19)
  hanoi.initial_variant="3";hanoi.initial_options={}
  Store.move(data,hanoi.id,"inventory","")
  ck(room.select_intellectual_item(hanoi.id),"select mechanical game for solver test")
  room._int_try_place();ready=await wait_host(room)
  ck(ready and hanoi.location==VENUE and is_instance_valid(room.intellectual.host.surface),"physical Hanoi board in actual kitchen")
  if ready:
   room._actions();ck(press_more(room,"Помощь") and has_more(room,"Найти решение"),"capability gated solution button on real physical game")
   ck(press_more(room,"Найти решение"),"solution requested by compact contextual button")
   var until_solution:=Time.get_ticks_msec()+15000
   var h=room.intellectual.host
   while h.busy() and Time.get_ticks_msec()<until_solution:await process_frame
   ck(h.has_solution() and hanoi.get("assisted",false),"worker returns verified path and marks assistance")
   room._actions();ck(press_more(room,"Следующий ход решения"),"actual next solution step via compact menu")
   var deadline_step:=Time.get_ticks_msec()+15000
   while h.busy() and Time.get_ticks_msec()<deadline_step:await process_frame
   ck(hanoi.moves==1 and hanoi.state.status=="playing" and h.has_solution(),"one actual legal 3D solution action committed")
   room._actions();ck(press_more(room,"Показать решение"),"start actual autoplay from remaining path")
   var deadline_finish:=Time.get_ticks_msec()+30000
   while hanoi.state.status=="playing" and Time.get_ticks_msec()<deadline_finish:await process_frame
   ck(hanoi.state.status=="won" and hanoi.moves==7 and not h.has_solution() and is_instance_valid(h.surface),"all seven authentic physical Hanoi actions replayed")

 room.cancel();room.get_parent().queue_free();await process_frame
 print("KITCHEN ENTRY ",checks-failures,"/",checks);quit(int(failures>0))
