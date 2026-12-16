extends SceneTree
# Real Godot events through the field HUD/house. Only initial street position
# and a kitchen-seat positioning fixture are injected; no fire/exit callbacks.
const Game=preload("res://scripts/game.gd")
const FieldTap=preload("res://tests/field_hud_tap.gd")
const AwaitMount=preload("res://tests/activity_await.gd")
const Projectile=preload("res://scripts/projectile.gd")
var checks:=0
var failures:=0
func _initialize()->void:_run.call_deferred()
func _check(ok:bool,msg:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL home weapon: ",msg)
func _frames(n:=2)->void:
 for _i in n:await process_frame
func _physics(n:=1)->void:
 for _i in n:await physics_frame
func _touch(at:Vector2,down:bool,id:=17)->void:
 var event:=InputEventScreenTouch.new()
 event.index=id;event.position=at;event.pressed=down
 root.push_input(event,true);await _physics()
func _drag(from:Vector2,to:Vector2,id:=17)->void:
 var event:=InputEventScreenDrag.new()
 event.index=id;event.position=to;event.relative=to-from
 root.push_input(event,true);await _physics()
func _mouse(at:Vector2)->void:
 var event:=InputEventMouseButton.new()
 event.position=at;event.global_position=at;event.button_index=MOUSE_BUTTON_LEFT
 event.pressed=true;root.push_input(event,true)
 event.pressed=false;root.push_input(event,true)
func _key(k:Key)->void:
 var event:=InputEventKey.new()
 event.keycode=k;event.physical_keycode=k;event.pressed=true;root.push_input(event,true)
 event.pressed=false;root.push_input(event,true)
func _geometry_shot(g,house:Control,far:=false)->Vector2:
 var holder:Node2D=house.combat_layer
 var origin:Vector2=house.avatar
 for dir:Vector2 in [Vector2.UP,Vector2.LEFT,Vector2.RIGHT,Vector2.DOWN,
  Vector2(1,-1).normalized(),Vector2(-1,-1).normalized(),Vector2(1,1).normalized(),Vector2(-1,1).normalized()]:
  var end:=origin+dir*180.
  var t:float=g.indoor_encounter._wall_fraction(house,origin,end)
  var distance:=180.0*minf(1.0,t)
  if distance<(52. if far else 20.) or (not far and distance>104.):continue
  var input:Vector2=holder.get_global_transform_with_canvas()*(origin+dir*80.)
  if not root.get_visible_rect().has_point(input) or g.view.blocks_gameplay(input):continue
  return dir
 return Vector2.ZERO

func _run()->void:
 var wide:bool="wide" in OS.get_cmdline_user_args()
 root.size=Vector2i(1200 if wide else 960,540)
 var g:=Game.new();root.add_child(g);await _frames()
 g.low_quality="low" in OS.get_cmdline_user_args()
 var generation:=10 if "--large-district-test" in OS.get_cmdline_user_args() else 8
 if g.level.model.generation!=generation or g.world_seed!=42:g.start_level(42,generation)
 g.resume();g.sound.muted=true;g.set_immortal(true)
 g.player.position=g.level.home_site.door;g.level.stream_at(g.player.position,true)
 for _i in 7:await physics_frame
 await FieldTap.tap(g.view.hud.interact);await _physics(4)
 var house:Control=g.home_room
 _check(g.mode=="home" and is_instance_valid(house) and g.indoor_room_shots==house.combat_layer,"native field HUD enters actual family house and active combat layer")
 if g.mode!="home" or not is_instance_valid(house):quit(1);return
 var outside:Vector2=g.player.position
 var from:Vector2=house.avatar
 var start:Vector2=g.view.hud.get_global_transform_with_canvas()*g.view.hud.stick_home(false)
 await _touch(start,true);await _drag(start,start-Vector2(0,47))
 await _physics(16);await _touch(start-Vector2(0,47),false)
 _check(house.avatar.distance_to(from)>19. and house.motion==g.player.locomotion,"real stick walks through porch using original player locomotion")
 var pre_stamina:float=g.player.locomotion.stamina
 await FieldTap.tap(g.view.hud.dodge)
 _check(is_equal_approx(g.player.locomotion.stamina,pre_stamina-g.player.locomotion.DODGE_COST),"same HUD dodge spends the original controller stamina")
 await _physics(19)
 _check(g.player.position.is_equal_approx(outside) and house._can_step(house.avatar),"dash was local and did not cross a solid")
 var aim:=_geometry_shot(g,house)
 _check(aim!=Vector2.ZERO,"fixture exposes an actual wall and clear muzzle lane")
 if aim==Vector2.ZERO:quit(1);return
 var muzzle_origin:Vector2=house.avatar
 var expected:Vector2=muzzle_origin+aim*(180.0*g.indoor_encounter._wall_fraction(house,muzzle_origin,muzzle_origin+aim*180.))
 var screen:Vector2=house.combat_layer.get_global_transform_with_canvas()*(muzzle_origin+aim*80.)
 _mouse(screen)
 var saw:=false
 var hit:=Vector2.INF
 for _i in 28:
  for shot:Node2D in house.combat_layer.get_children():
   if shot.get_script()==Projectile and shot.kind=="log" and shot.speed==720.0:saw=true
  if not g.indoor_encounter._marks.is_empty():
   hit=g.indoor_encounter._marks[-1].point;break
  await _physics()
 _check(saw and hit.is_finite() and hit.distance_to(expected)<5.0,"native mouse launches the real log into the drawn house wall")
 _check(g.shots.get_child_count()==0 and g.player.cooldown>0.0,"no street shot was spawned, same weapon cooldown was spent")
 await _physics(42)
 house.avatar=house.kitchen_interaction_point();house.last_clear=house.avatar;house._place_view(0.)
 await _frames(8)
 var seat:Vector2=house.avatar
 var launch:=_geometry_shot(g,house,true)
 _check(launch!=Vector2.ZERO,"kitchen seat has a clear test muzzle lane")
 var pos:Vector2=house.combat_layer.get_global_transform_with_canvas()*(seat+launch*80.)
 _mouse(pos)
 await _physics(2)
 _check(house.combat_layer.get_child_count()>0,"one shot is still in flight before opening the activity")
 await FieldTap.tap(g.view.hud.interact)
 _check(await AwaitMount.mounted(g,"kitchen_room"),"native kitchen approach HUD opens real 3D room")
 if g.mode!="kitchen":quit(1);return
 _check(house.suspended and house.combat_layer.get_child_count()==0 and not g.controls.firing(),"entering 3D cancels pending 2D fire and in-flight logs")
 var saved_cooldown:float=g.player.cooldown
 await _physics(35)
 _check(is_equal_approx(g.player.cooldown,saved_cooldown),"3D activity does not advance 2D weapon state")
 _key(KEY_ESCAPE)
 await _physics(8);await _frames(6)
 _check(g.mode=="home" and g.home_room==house and house.avatar.distance_to(seat)<5.,"normal kitchen exit returns to the same 2D house and seat")
 _check(house.combat_layer.get_child_count()==0 and g.shots.get_child_count()==0 and not g.controls.firing(),"return does not resurrect or repeat previous shot")
 await _physics(42)
 launch=_geometry_shot(g,house,true)
 start=g.view.hud.get_global_transform_with_canvas()*g.view.hud.stick_home(true)
 await _touch(start,true,22);await _drag(start,start+launch*52.,22)
 await _physics(2)
 _check(house.combat_layer.get_child_count()>0,"fresh native right stick fires on return")
 await _touch(start+launch*52.,false,22)
 print("Home weapon journey ",root.size,": ",checks," checks, ",failures," failures.")
 g.queue_free();await _frames(5);quit(1 if failures>0 else 0)
