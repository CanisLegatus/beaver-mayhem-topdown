extends SceneTree
# Cross-feature check over the real booth Control and actual input dispatch.
const FreeCell=preload("res://scripts/jobs/freecell.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Table=preload("res://scripts/jobs/freecell_table.gd")
var checks:=0
var failures:=0
var t:Control
var capture_dir:=""
var actions:Array[String]=[]

func _initialize()->void:_run.call_deferred()

func _check(v:bool,msg:String)->bool:
 checks+=1
 if not v:failures+=1;printerr("FAIL cozy integration: ",msg)
 return v

func _frames(n:=4)->void:
 for _i in range(n):await process_frame

func _tap(button:Button,desc:String)->bool:
 if not _check(is_instance_valid(button) and button.is_visible_in_tree() and not button.disabled,desc+" control is available"):return false
 var at:=button.get_global_rect().get_center()
 if not _check(root.get_visible_rect().has_point(at),desc+" control is on screen"):return false
 for pressed in [true,false]:
  var event:=InputEventScreenTouch.new()
  event.position=at;event.index=4;event.pressed=pressed
  root.push_input(event,true)
  await process_frame
 await _frames()
 return true

func _capture(name:String)->void:
 if capture_dir.is_empty() or DisplayServer.get_name()=="headless":return
 await RenderingServer.frame_post_draw
 var image:=root.get_texture().get_image()
 _check(image!=null and not image.is_empty() and image.save_png(capture_dir.path_join(name+".png"))==OK,"saved actual framebuffer "+name)

func _advance(seconds:float)->void:
 for _i in roundi(seconds/.05):
  t._process(.05)

func _run()->void:
 for arg:String in OS.get_cmdline_user_args():
  if arg.begins_with("capture="):capture_dir=arg.trim_prefix("capture=")
 root.size=Vector2i(960,540)
 Input.emulate_mouse_from_touch=false
 var hand:=FreeCell.create(42)
 hand.night=Watch.create(42)
 t=Table.new()
 t.setup(hand,func(a:String):actions.append(a),false)
 root.add_child(t);await _frames()
 _check(t.camera.current and t.cards.get_child_count()==52,"shift starts at the real 52-card table")
 _check(t.camera.projection==Camera3D.PROJECTION_ORTHOGONAL,"default table remains readable")
 var original_world:World3D=t.viewport.world_3d
 if await _tap(t.drink_button,"Choose coffee") and await _tap(t.tea_button,"Switch on the kettle"):
  _advance(13.2)
  _check(t.tea.heat>=.9 and not t.tea.heating,"kettle boils without pausing the shift")
  if await _tap(t.tea_button,"Pour coffee"):
   _advance(1.40)
   _check(t.tea.served=="coffee" and t.tea.amount>.98,"real coffee is filling the existing cup")
   await _capture("guard-cozy-coffee")
   if await _tap(t.tea_button,"Drink the coffee"):
    _advance(.9)
    _check(t.tea.amount>0. and t.tea.amount<.99,"one sip visibly lowers the coffee level")
 if await _tap(t.dog_button,"Look left"):
  await create_timer(.62).timeout
  _check(t.camera.projection==Camera3D.PROJECTION_PERSPECTIVE and t.viewport.world_3d==original_world,"left view turns in the same live booth")
  await _capture("guard-cozy-look-left")
  if await _tap(t.lamp_button,"Turn off the light"):
   _check(not t.lamp_on and t.shed_light.light_energy==0.,"room light actually goes out")
   await _capture("guard-cozy-lamp-off")
   if await _tap(t.lamp_button,"Turn the light back on"):
    _check(t.lamp_on and t.shed_light.light_energy>.0,"room light actually comes back")
  if await _tap(t.durak_button,"Play with Жучка"):
   var panel:Control=t.durak_panel
   _check(is_instance_valid(panel) and panel.visible,"Durak opens inside the working booth")
   var start:float=hand.night.seconds
   _advance(2.)
   _check(hand.night.seconds>=start+1.99,"playing Durak never stops the shift")
   await create_timer(.62).timeout
   # Show a real hand in flight, not an empty mockup of the table.
   if panel.rules.table.is_empty():
    for card in panel._cards.get_children():
     if card is Button and not card.disabled:
      await _tap(card,"Play a legal card");break
   _check(not panel.rules.table.is_empty(),"a real card is on the table")
   await _capture("guard-cozy-durak")
   for _i in range(1200):
    if Watch.active(hand.night):break
    t._process(.05)
   _check(Watch.active(hand.night),"an actual yard alarm fires while the Durak panel is open")
   await _capture("guard-cozy-durak-alarm")
   if await _tap(t.view_button,"Check the yard while Durak is open"):
    await create_timer(.62).timeout
    _check(hand.night.outside and not panel.visible and t.viewport.world_3d==original_world,"one touch leaves cards to check real yard")
    await _capture("guard-cozy-window")
    if await _tap(t.dogs_button,"Use shift action after the alert"):
     _check(hand.night.stage=="flee","the yard remains playable while Durak is suspended")
    await _tap(t.view_button,"Return to the table")
    if not t.durak_button.visible:await _tap(t.dog_button,"Turn back to Жучка")
    if await _tap(t.durak_button,"Resume Durak"):
     _check(t.durak_panel==panel and panel.visible,"return keeps the same Durak game instance")
     _advance(Watch.DURATION-float(hand.night.seconds)+1.2)
     _check(not panel.visible and "morning" in actions,"09:00 ends the shift even with cards open")
 print("Guard cozy integration: ",checks-failures,"/",checks," checks, ",failures," failures. Display ",DisplayServer.get_name())
 t.queue_free();await _frames()
 quit(1 if failures>0 else 0)
