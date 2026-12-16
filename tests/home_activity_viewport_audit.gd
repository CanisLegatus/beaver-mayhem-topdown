extends SceneTree
## Real house entry and activity mounts; the setup moves the avatar next to
## each real station only to isolate viewport QA. No engine starts in chess/Go.
## Capture on a workstation: -- --capture=/absolute/folder wide
const Game=preload("res://scripts/game.gd")
const AwaitMount=preload("res://tests/activity_await.gd")
const FieldTap=preload("res://tests/field_hud_tap.gd")
const Rules=preload("res://scripts/twenty_one/rules.gd")
var checks:=0
var failures:=0
var cap:=""
func _initialize()->void:_run.call_deferred()
func _check(ok:bool,msg:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL home activity view: ",msg)
func _frames(n:int=5)->void:
 for _i in n:await process_frame
func _wait(fn:Callable)->bool:
 for _i in 720:
  if fn.call():return true
  await process_frame
 return false
func _shot(name:String)->void:
 if cap.is_empty() or DisplayServer.get_name()=="headless":return
 await RenderingServer.frame_post_draw
 var frame:=root.get_texture().get_image()
 if frame!=null and not frame.is_empty():_check(frame.save_png(cap.path_join(name+".png"))==OK,"live frame "+name)
func _click(b:Button,near_bottom:=false)->void:
 var box:=b.get_global_rect()
 var at:=box.get_center() if not near_bottom else Vector2(box.get_center().x,box.end.y-3.)
 for pressed:bool in [true,false]:
  var event:=InputEventScreenTouch.new();event.position=at;event.index=8;event.pressed=pressed
  root.push_input(event,true);await process_frame
 await _frames()
func _named(n:Node,caption:String)->Button:
 if not is_instance_valid(n):return null
 if n is Button and n.text==caption and n.is_visible_in_tree():return n
 for c:Node in n.get_children():
  var b:=_named(c,caption)
  if b!=null:return b
 return null
func _report(id:String,room:Control)->void:
 var vp:SubViewport=room.sub
 var cm:=vp.get_camera_3d()
 var lights:=0
 var shadow:=0
 for kind in ["OmniLight3D","SpotLight3D","DirectionalLight3D"]:
  for node in vp.find_children("*",kind,true,false):
   lights+=1
   shadow+=int(node.shadow_enabled)
 print(id," room ",room.size," render ",vp.size," root ",root.get_visible_rect().size,
  " camera ",cm.projection," fov ",cm.fov," lights ",lights," shadow ",shadow," msaa ",vp.msaa_3d)
 _check(vp.own_world_3d and cm!=null and cm.current and lights>0,id+" uses its own real live 3D space and lights")
 var rotation:Vector3=cm.rotation
 _check(rotation.is_finite() and vp.size.x>=640 and vp.size.y>=300,id+" healthy camera and landscape framebuffer")
func _seed_for_both_controls()->int:
 var rng:=RandomNumberGenerator.new()
 for i in 100:
  rng.seed=i
  var deck:=Rules.shuffled(rng)
  var hand:Array[int]=[deck[35],deck[33]]
  if Rules.total(hand)>=21:continue
  hand.append(deck[31])
  if Rules.total(hand)<=21:return i
 return -1

func _twenty(g,room:Control,probe:bool)->void:
 if not await _wait(func():return room.phase=="lobby"):
  _check(false,"salon entrance completes");return
 var lobby_actions:=[room.picker,room.stake,room.start_button,_named(room.lobby,"В дом"),_named(room.lobby,"Правила стола")]
 print("XXI lobby target heights ",lobby_actions.map(func(c):return c.get_global_rect().size.y))
 if not probe:
  for c:Control in lobby_actions:
   _check(c.get_global_rect().size.y>=47.9 and room.get_global_rect().grow(.2).encloses(c.get_global_rect()),"XXI lobby native hit area "+str(c))
 var rules:=_named(room.lobby,"Правила стола")
 await _click(rules,true)
 _check(room.rules_card.visible,"real lower-edge touch opens rules")
 var close:=_named(room.rules_card,"За стол")
 await _click(close,true)
 _check(not room.rules_card.visible and room.phase=="lobby","real lower-edge touch closes rules with no deal")
 var before:int=g.money
 room.rng.seed=_seed_for_both_controls()
 await _click(room.start_button,true)
 if not await _wait(func():return room.phase=="player"):
  _check(false,"real button starts the existing deal");return
 _check(int(g.money)==before-room.held and room.player.size()==2 and room.dealer.size()==2,"wager and four existing physical cards unchanged")
 print("XXI hand target heights ",[room.hit_button.size.y,room.stand_button.size.y,_named(room.hud,"В дом").size.y])
 if not probe:
  for c:Control in [room.hit_button,room.stand_button,_named(room.hud,"В дом")]:
   _check(c.get_global_rect().size.y>=47.9 and room.get_global_rect().grow(.2).encloses(c.get_global_rect()),"XXI in-hand native hit area "+c.text)
 var camera:Camera3D=room.sub.get_camera_3d()
 for group in [room.stage.player_cards,room.stage.dealer_cards]:
  for card:Node3D in group:
   var fits:=true
   for dx:float in [-.134,.134]:
    for dz:float in [-.189,.189]:
     var corner:=card.to_global(Vector3(dx,.012,dz))
     var local:Vector2=camera.unproject_position(corner)*room.size/Vector2(room.sub.size)
     var screen:Vector2=room.get_global_transform_with_canvas()*local
     fits=fits and room.get_global_rect().has_point(screen) and not room.stand_button.get_global_rect().has_point(screen) and not room.hit_button.get_global_rect().has_point(screen)
   _check(fits,"all four corners of existing card visible above the action strip")
 await _shot("twenty-one-hand")
 _check(not room.hit_button.disabled,"fixture can use both independent controls")
 var n:int=room.player.size()
 await _click(room.hit_button,true)
 _check(room.player.size()==n+1,"lower edge deals exactly one native card")
 _check(await _wait(func():return room.phase=="player"),"same legal hand retained after drawing")
 await _click(room.stand_button,true)
 _check(room.dealer_visible,"lower edge of Pass reveals the live opponent hand")
 _check(await _wait(func():return room.phase=="done"),"natural buttons advance and settle the existing hand")
 if room.phase=="done":
  var wallet:int=g.money
  if not probe:_check(room.again_button.get_global_rect().size.y>=47.9,"next game touch area is also 48+")
  await _click(room.again_button,true)
  _check(room.phase=="lobby" and int(g.money)==wallet and room.held==0,"repeat resets no stake and pays no second time")
func _run()->void:
 var args:=OS.get_cmdline_user_args()
 root.size=Vector2i(1200 if "wide" in args else 960,540)
 for arg:String in args:
  if arg.begins_with("capture="):cap=arg.trim_prefix("capture=")
 Input.emulate_mouse_from_touch=true
 node_added.connect(func(node):
  if node.get_script()==load("res://scripts/kitchen/room.gd"):node.touch_controls=true
  if node.get_script()==load("res://scripts/billiards/room.gd"):node.touch_ui=true)
 var g:=Game.new();root.add_child(g);await process_frame
 g.start_level(42,8);g.resume();g.sound.muted=true;g.set_immortal(true)
 g.money=200
 g.player.position=g.level.home_site.door;g.level.stream_at(g.player.position,true)
 for _i in 7:await physics_frame
 await FieldTap.tap(g.view.hud.interact)
 var house:Control=g.home_room
 _check(is_instance_valid(house),"actual field HUD entered house")
 if not is_instance_valid(house):quit(1);return
 for id:String in ["kitchen","billiards","chess","go","twenty_one"]:
  var seat:Vector2=house.call(id+"_interaction_point")
  house.avatar=seat;house.last_clear=seat;house._place_view(0)
  await _frames(8)
  await FieldTap.tap(g.view.hud.interact)
  await AwaitMount.mounted(g,id+"_room")
  var room:Control=g.get(id+"_room")
  _check(is_instance_valid(room) and g.mode==id,id+" enters by field HUD action")
  if not is_instance_valid(room):quit(2);return
  await _frames(110)
  _report(id,room)
  if id=="twenty_one":await _twenty(g,room,"probe" in args)
  else:await _shot(id+"-home")
  if id in ["chess","go"]:g.call("_return_from_"+id)
  else:room.cancel()
  await _frames(8)
  _check(g.mode=="home" and g.home_room==house and house.avatar.distance_to(seat)<5.,id+" returns to the actual same place in house")
 print("Home activity views: ",checks," checks, ",failures," failures. ",DisplayServer.get_name())
 g.queue_free();await _frames();quit(1 if failures>0 else 0)
