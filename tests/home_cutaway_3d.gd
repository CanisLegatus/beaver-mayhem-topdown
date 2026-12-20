extends SceneTree
## Projection proof through the real household entrance and native stick.
## Optional -- --capture=/absolute/dir writes live renderer frames only.
const Game=preload("res://scripts/game.gd")
const FieldTap=preload("res://tests/field_hud_tap.gd")
const Layout=preload("res://scripts/home/state.gd")
const Catalog=preload("res://scripts/home/catalog.gd")
var checks:=0
var failures:=0
var capture_dir:=""
func _initialize()->void:_run.call_deferred()
func check(v:bool,msg:String)->void:
 checks+=1
 if not v:failures+=1;printerr("FAIL 3D cutaways: ",msg)
func _frames(n:int=5)->void:
 for _i in n:await process_frame
func _capture(name:String)->void:
 if capture_dir.is_empty() or DisplayServer.get_name()=="headless":return
 await RenderingServer.frame_post_draw
 var image:=root.get_texture().get_image()
 if image!=null and not image.is_empty():
  check(image.save_png(capture_dir.path_join(name+".png"))==OK,"saved actual framebuffer "+name)

func _move_stick(g,held:bool,offset:Vector2,drag:=false)->void:
 if drag:
  var ev:=InputEventScreenDrag.new();ev.index=3;ev.position=g.controls.left_origin+offset;ev.relative=offset
  root.push_input(ev,true)
 else:
  var ev:=InputEventScreenTouch.new();ev.index=3;ev.position=g.controls.left_origin+offset;ev.pressed=held
  root.push_input(ev,true)

func _study_path(room:Control)->Array[Vector2i]:
 var start:Vector2i=room._cell(room.avatar)
 var queue:Array[Vector2i]=[start]
 var links:Dictionary={start:start}
 var goal:=Vector2i(-1,-1)
 var terminal:Vector2=room.cell_center(Layout.TERMINAL)
 while not queue.is_empty():
  var p:Vector2i=queue.pop_front()
  if Layout.room_index(p)==2 and room.cell_center(p).distance_to(terminal)<52. and room._occupied(p)<0:
   goal=p;break
  for step:Vector2i in Layout.SIDES:
   var n:=p+step
   if not Layout.connects(p,n) or links.has(n) or room._occupied(n)>=0:continue
   links[n]=p;queue.append(n)
 var flat:Array[Vector2i]=[]
 if goal.x<0:return flat
 while goal!=start:
  flat.append(goal);goal=links[goal]
 flat.reverse()
 return flat

func _click_at(point:Vector2)->void:
 for pressed:bool in [true,false]:
  var event:=InputEventScreenTouch.new()
  event.index=5;event.pressed=pressed;event.position=point
  root.push_input(event,true)
  await process_frame
 await _frames()

func _edit_floor(g,room:Control,cut)->void:
 var shop:Control=g.home_shop
 if not is_instance_valid(shop):return
 await _click_at(shop.floors_tab.get_global_rect().get_center())
 var wanted_label:String=Catalog.FLOORS.pine.title
 var candidate:Button
 for n:Node in shop.find_children("*","Button",true,false):
  if n.text.contains(wanted_label):candidate=n;break
 # Catalog tiles are themselves buttons and have nested title Labels.
 if candidate==null and shop.cards.has("pine"):
  var entry=shop.cards.pine
  if entry is Button:candidate=entry
 check(is_instance_valid(candidate),"the same computer offers pine sample")
 if not is_instance_valid(candidate):return
 await _click_at(candidate.get_global_rect().get_center())
 var old_wallet:int=g.money
 await _click_at(shop.buy.get_global_rect().get_center())
 check(g.money==old_wallet-int(Catalog.FLOORS.pine.cost) and room.state.stock.get("pine",0)==1,"real shop purchase creates one flooring sample")
 for n:Node in shop.get_children():
  if n is Button and n.text.contains("Редактировать"):await _click_at(n.get_global_rect().get_center());break
 check(room.editing and not cut.visible,"computer opens untouched editor UI with no 3D occlusion")
 if not room.editing:return
 room.select_floor("pine") # fixture selects the option; placement itself is a true room tap
 await _click_at(room.get_global_transform_with_canvas()*(room.room_view*room.cell_center(Layout.TERMINAL)))
 check(room.state.floors.get(2)=="pine","real editor floor tap updates exactly the office")
 await _click_at(room.editor_button.get_global_rect().get_center())
 await _frames(8)
 check(not room.editing and cut.visible and cut.floor_ids[2]=="pine" and cut.floor_mats[2].albedo_texture==room._floor_art("pine"),
  "3D floor immediately follows the authoritative choice when returning to the world")
 check(cut.floor_ids[0]=="pine" and cut.floor_ids[1]=="wood","editing does not bleed into another room")
func _workstation(g,room:Control,cut)->void:
 var path:=_study_path(room)
 check(not path.is_empty(),"real plan has a walkable route from the hall to the workstation")
 if path.is_empty():return
 _move_stick(g,true,Vector2.ZERO)
 await physics_frame
 var legal:=true
 for cell:Vector2i in path:
  var center:Vector2=room.cell_center(cell)
  for _frame in 105:
   var delta:Vector2=center-room.avatar
   if delta.length()<4.5:break
   _move_stick(g,true,delta.normalized()*49.,true)
   await physics_frame
  legal=legal and room._can_step(room.avatar) and room.avatar.distance_to(center)<6.0
  if not legal:break
 _move_stick(g,false,Vector2.ZERO)
 await _frames(10)
 check(legal and Layout.room_index(room._cell(room.avatar))==2 and cut.visible,
  "native movable body walked through the study opening, same cutaway and canvas")
 check(room._computer_near(),"original proximity rule at computer remains usable")
 var action:Button=g.view.hud.interact
 check(action.is_visible_in_tree() and action.text.contains("Компьютер"),"workstation still has its original proximity HUD action")
 if action.is_visible_in_tree() and action.text.contains("Компьютер"):
  await _capture("home-study-in-game")
  await FieldTap.tap(action)
  await _frames()
  check(is_instance_valid(g.home_shop) and room.suspended,"actual HUD opens the usual computer panel after the whole walk")
  if "redecorate" in OS.get_cmdline_user_args():await _edit_floor(g,room,cut)
 print("Study transition: ",path," final ",room.avatar)
func _cpu_proxy(room:Control,cut)->void:
 var samples:PackedInt64Array=PackedInt64Array()
 var idle_samples:PackedInt64Array=PackedInt64Array()
 var seen:=0
 for i in 700:
  var window:=Rect2(Vector2(float(posmod(i,24)-2),float(posmod(i,13)-2)),Vector2(8.0,5.0))
  var now:=Time.get_ticks_usec()
  cut._visibility(window)
  samples.append(Time.get_ticks_usec()-now)
  seen=maxi(seen,cut.visible_static)
 cut.sync(room,room.ORIGIN,room.SIZE)
 var jobs:int=cut.render_requests
 for i in 700:
  var now:=Time.get_ticks_usec()
  cut.sync(room,room.ORIGIN,room.SIZE)
  idle_samples.append(Time.get_ticks_usec()-now)
 samples.sort();idle_samples.sort()
 var p95:=int(float(samples.size())*.95)
 check(cut.render_requests==jobs,"700 CPU-only idle sync calls request zero renders")
 print("Headless CPU proxy (not a renderer/device benchmark): mask p95 ",samples[p95]," µs; static sync p95 ",idle_samples[p95]," µs. Moving 8×5 crop sees ≤",seen," masked groups.")
func _home_check()->void:
 Input.emulate_mouse_from_touch=true
 var g:=Game.new();root.add_child(g);await process_frame
 g.start_level(42,8);g.resume();g.sound.muted=true;g.set_immortal(true)
 g.low_quality="low" in OS.get_cmdline_user_args()
 g.money=100 # Budget fixture; actual deductions and inventory come from the shop.
 g.player.position=g.level.home_site.door
 g.level.stream_at(g.player.position,true)
 for _i in 7:await physics_frame
 await FieldTap.tap(g.view.hud.interact)
 var room:Control=g.home_room
 check(is_instance_valid(room) and g.mode=="home","normal exterior HUD opens the home")
 if not is_instance_valid(room):g.queue_free();return
 await _frames()
 var cut=room.cutaway
 check(is_instance_valid(cut) and cut.camera.current and cut.paths.size()==2 and cut.vp.world_3d!=root.world_3d,"hall/study aperture and lighting are the actual HomeRoom 3D overlay")
 if not is_instance_valid(cut):g.queue_free();return
 check(cut.geometry_height>=.259 and cut.daylight is DirectionalLight3D,"real raised geometry and physical lighting, not an overlay image")
 check(room.architecture.texture_filter==CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS,
  "the same home flooring is filtered while editing")
 for floor_id:String in Catalog.FLOORS:
  var tex:Texture2D=room._floor_art(floor_id)
  check(tex!=null and tex.get_image().has_mipmaps(),"imported floor supplies mip levels: "+floor_id)
 for floor_mat:StandardMaterial3D in cut.floor_mats:
  check(floor_mat.texture_filter==BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS,
   "native cutaway consumes the imported mip levels")
 check(cut.floor_nodes.size()==8 and cut.window_poses.size()==Layout.WINDOWS.size() and cut.lamp_nodes.size()==7,
  "all six rooms plus hall and porch, with every original window and seven local light pools")
 check(cut.draw_groups<=35 and cut.draw_groups*5<cut.cost,"trim is batched into a handful of draw groups instead of one node per bit")
 var visible_default:int=cut.visibility_mask.size()
 cut._visibility(Rect2(14.1,2.1,2.,2.))
 check(cut.visible_static<visible_default and cut.visible_lamps<cut.lamp_nodes.size(),"off-screen geometry groups and lights are masked")
 cut._visibility(Rect2(-3,-3,30,22))
 check(cut.visible_static==cut.visibility_mask.size(),"a wide real opening can restore every relevant batch")
 check(cut.vp.msaa_3d==Viewport.MSAA_DISABLED and not cut.daylight.shadow_enabled if g.low_quality else cut.vp.msaa_3d==Viewport.MSAA_2X and cut.daylight.shadow_enabled,
  "low profile removes MSAA/shadowmaps without removing physical wall/threshold footprints")
 var coverage:=0
 for span:Rect2 in cut.wall_spans:
  var drawn:=Rect2(room.ORIGIN+span.position*room.SIZE,span.size*room.SIZE)
  if room.walls.any(func(wall):return wall.position.distance_to(drawn.position)<.05 and wall.size.distance_to(drawn.size)<.05):coverage+=1
 check(coverage==cut.wall_spans.size() and room.walls.size()-coverage<=2,"cutaway walls coincide with native collision strips (except the two normal open stoop edges)")
 var mm:MultiMesh=cut.furniture_shadow.multimesh
 check(mm.instance_count==room.state.placed.size(),"there is exactly one shadow on each unchanged interactive item")
 for i in room.state.placed.size():
  var item:Dictionary=room.state.placed[i]
  var foot:=Layout.footprint(item.id,item.cell,item.get("rot",0))
  var bounds:=Vector2(foot.position)+Vector2(foot.size)*.5
  var at:Transform3D=cut.shadow_plan[i]
  if DisplayServer.get_name()!="headless":check(mm.get_instance_transform(i).is_equal_approx(at),"uploaded render transform matches CPU contact plan")
  check(Vector2(at.origin.x,at.origin.z).distance_to(bounds)<.001 and at.origin.y<.025,
   "contact is confined to actual furniture footprint: "+str(item.id))
 var gui_state:Dictionary=room.state.snapshot()
 cut._shade_sun(50)
 var daylight_value:float=cut.daylight.light_energy
 cut._shade_sun(3)
 check(cut.daylight.light_energy<daylight_value and room.state.snapshot()==gui_state,
  "world-linked warm and cool lighting varies without changing the save or room contents")
 if "benchmark" in OS.get_cmdline_user_args():_cpu_proxy(room,cut)
 var start:Vector2=room.avatar
 var start_floor:Vector2i=room._cell(start)
 var entry_door:Dictionary=room._near_door(start)
 check(not entry_door.is_empty(),"porch approach has the same real door")
 if not entry_door.is_empty():
  var pos:Vector2=(entry_door.mid-room.ORIGIN)/room.SIZE
  var px:Vector2=cut.camera.unproject_position(Vector3(pos.x,0,pos.y))*room.size/Vector2(cut.vp.size)
  var back:Vector2=room.room_view.affine_inverse()*px
  check(room._near_door(back,8.0)==entry_door and back.distance_to(entry_door.mid)<.65,
   "touch ray at visible porch threshold selects the native door geometry")
 _move_stick(g,true,Vector2.ZERO)
 await physics_frame
 _move_stick(g,true,Vector2(0,-49),true)
 for _i in 74:
  await physics_frame
  if Layout.zone(room._cell(room.avatar))==6 and room.avatar.distance_to(start)>38.0:break
 _move_stick(g,false,Vector2(0,-49))
 await _frames()
 if not entry_door.is_empty():
  var leaf:Vector2=(entry_door.closed as Vector2).rotated(entry_door.goal)
  check(absf(entry_door.goal)>1.0 and leaf.dot(start-entry_door.mid)<0.,
   "outdoor-style left stick physically opens the original door away from the approach")
 check(room.avatar.distance_to(start)>29. and room._can_step(room.avatar) and room._cell(room.avatar)!=start_floor,"genuine movement from porch reaches a different legal hall tile")
 check(Layout.zone(room._cell(room.avatar)) in [6,1],"movement uses the original doorway instead of a second controller")
 var compared:=0
 var error:=0.0
 for y in 13:
  for x in 21:
   var cell:=Vector2i(x,y)
   if not Layout.is_walkable(cell):continue
   var p:Vector2=cut.camera.unproject_position(Vector3(float(cell.x)+.5,0,float(cell.y)+.5))
   var reprojected:Vector2=p*room.size/Vector2(cut.vp.size)
   var expected:Vector2=room.room_view*room.cell_center(cell)
   error=maxf(error,reprojected.distance_to(expected));compared+=1
 check(compared>120 and error<1.4,"all walkable 3D floor and original editor cell centres agree")
 print("Home grid: ",compared," tiles; max difference ",error," px; ",cut.cost," scene pieces via ",cut.draw_groups," groups; visible ",cut.visible_static," groups / ",cut.visible_lamps," lamps; low ",g.low_quality,".")
 check(cut.show_behind_parent and cut.mouse_filter==Control.MOUSE_FILTER_IGNORE,
  "new surface remains behind avatar/furniture and cannot consume HUD or path input")
 for row:Dictionary in cut.thresholds:
  var xyz:Vector3=row.position
  xyz.y=0.
  var pixel:Vector2=cut.camera.unproject_position(xyz)*room.size/Vector2(cut.vp.size)
  var hit:Vector2=room.room_view.affine_inverse()*pixel
  var segment:PackedVector2Array=room._edge(row.a,row.b-row.a)
  var ideal:Vector2=(segment[0]+segment[1])*.5
  check(hit.distance_to(ideal)<.61 and Layout.connects(row.a,row.b),
   "native touch projection matches passage centre: "+str(row.a)+" → "+str(row.b))
 await _frames(120)
 var initial_jobs:int=cut.render_requests
 await _frames(48)
 check(cut.render_requests<=initial_jobs+2,"stationary camera amortizes render and settles after movement")
 print("Home path: ",start," → ",room.avatar," via ",room._cell(room.avatar),"; actual spatial meshes ",cut.cost)
 var prior:Vector2=room.avatar
 await _capture("home-hall-in-game")
 room.enter_editor();await _frames()
 check(not cut.visible and room.room_view==Transform2D.IDENTITY,"editing shows the same unfettered original grid")
 room.leave_editor();await _frames()
 check(cut.visible and room.avatar.distance_to(prior)<1.,"return to the same place, no navigation reset")
 room.set_suspended(true)
 var stored:int=cut.render_requests
 await _frames(20)
 check(not cut.visible and cut.render_requests==stored,"no hidden 3D refresh during a separate activity")
 room.set_suspended(false)
 await _frames()
 check(cut.visible and room.avatar.distance_to(prior)<1.,"unsuspending returns cutaway exactly under player")
 if "study" in OS.get_cmdline_user_args() or "redecorate" in OS.get_cmdline_user_args() or not capture_dir.is_empty():await _workstation(g,room,cut)
 g.queue_free();await _frames()
func _run()->void:
 var args:=OS.get_cmdline_user_args()
 root.size=Vector2i(1200 if "wide" in args else 960,540)
 for arg:String in args:
  if arg.begins_with("capture="):capture_dir=arg.trim_prefix("capture=")
 await _home_check()
 print("Home 3D topology: ",checks," checks, ",failures," failures. Display ",DisplayServer.get_name())
 quit(1 if failures>0 else 0)
