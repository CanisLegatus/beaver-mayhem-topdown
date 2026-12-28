extends SceneTree
const PowerFixture=preload("res://tests/guard_power_fixture.gd")
const Context=preload("res://tests/guard_context_fixture.gd")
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

func _focus(t:Control,key:String)->bool:
 return _check(Context.focus(t,key),"visible physical context: "+key)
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
 hand.night=preload("res://tests/guard_raid_fixture.gd").with_visit_after_opening(42)
 if not _check(not hand.night.is_empty(),"real night with a planned raid"):quit(1);return
 t=Table.new()
 t.setup(hand,func(a:String):actions.append(a),false)
 root.add_child(t);await _frames()
 _check(t.camera.current and t.cards.get_child_count()==52,"shift starts at the real 52-card table")
 _check(t.camera.projection==Camera3D.PROJECTION_PERSPECTIVE,"desk and yard share the continuous perspective camera")
 var inside:=0
 for tile:Dictionary in t.positions:
  var point:Vector2=t.camera.unproject_position(t.board_world(tile.pos))
  if Rect2(Vector2.ZERO,Vector2(t.viewport.size)).has_point(point):
   inside+=1
 var clock_px:Vector2=t.camera.unproject_position(t.alarm_face.global_position)
 _check(inside==52 and Rect2(Vector2.ZERO,Vector2(t.viewport.size)).has_point(clock_px) and t.alarm_face.text==Watch.clock(t.night),
  "every actual card and the physical clock stay framed, and the clock prints the current time")
 var rank:Node3D=t.card_nodes[hand.cols[0][-1]].get_meta("rank_plate")
 var tap:Vector2=t.camera.unproject_position(rank.global_position)*t.table_hit.size/Vector2(t.viewport.size)
 _check(t._pick(tap)==Vector2i(0,hand.cols[0].size()-1),"native perspective ray still selects the correct physical card")
 var original_world:World3D=t.viewport.world_3d
 if _focus(t,"kettle") and await _tap(t.head_look.primary,"Switch on the kettle"):
  _advance(18.2)
  _check(t.tea.heat>=.9 and not t.tea.heating,"kettle boils without pausing the shift")
  if _focus(t,"kettle") and await _tap(t.head_look.primary,"Pour tea"):
   _advance(1.40)
   _check(t.tea.served=="tea" and t.tea.amount>.98,"real tea is filling the existing cup")
   await _capture("guard-cozy-tea")
   if _focus(t,"cup") and await _tap(t.head_look.primary,"Drink the tea"):
    _advance(.9)
    _check(t.tea.amount>0. and t.tea.amount<.99,"one sip visibly lowers the tea level")
 if _check(Context.focus(t,"dog"),"Look left at Zhuchka"):
  await create_timer(.62).timeout
  _check(t.camera.projection==Camera3D.PROJECTION_PERSPECTIVE and t.viewport.world_3d==original_world,"left view turns in the same live booth")
  await _capture("guard-cozy-look-left")
  if _focus(t,"lever") and await _tap(t.head_look.primary,"Turn off the light"):
   PowerFixture.circuit(t,7,false);PowerFixture.circuit(t,8,false)
   _check(not t.lamp_on and t.shed_light.light_energy==0.,"room and desk breakers actually go out")
   await _capture("guard-cozy-lamp-off")
   if _focus(t,"lever") and await _tap(t.head_look.primary,"Turn the light back on"):
    _check(not t.lamp_on and t.shed_light.light_energy==0.,"legacy switch cannot bypass outside panel")
    PowerFixture.all_on(t)
    _check(t.lamp_on and t.shed_light.light_energy>.0,"manual circuits restore desk and room")
  if _focus(t,"dog") and await _tap(t.head_look.primary,"Play with Жучка"):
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
   var alarm:bool=preload("res://tests/guard_raid_fixture.gd").advance_to_first_alarm(t,hand.night)
   _check(alarm and panel.visible and t.zhuchka_link.behavior.alert,"first scheduled alarm actually fired with Durak visible and Zhuchka alert")
   await _capture("guard-cozy-durak-alarm")
   if _check(Context.window(t),"Lookout fixture after leaving Durak"):
    await create_timer(.62).timeout
    _check(hand.night.outside and not panel.visible and t.viewport.world_3d==original_world,"one touch leaves cards to check real yard")
    await _capture("guard-cozy-window")
    var dog:Node3D=t.cozy.dog
    t.cozy.dog=null
    t._refresh_watch()
    _check(t.dogs_button.disabled and t.dogs_button.text=="Жучка недоступна","no callable dog without the actual actor")
    var was_stage:String=hand.night.stage
    t._intercept("dogs")
    _check(hand.night.stage==was_stage and hand.night.dogs<=0.,"missing actor cannot intercept or spend the cooldown")
    t.cozy.dog=dog
    t._refresh_watch()
    _check(t.dogs_button.text=="Позвать Жучку","yard names the booth dog")
    if await _tap(t.dogs_button,"Позвать Жучку"):
     _check(hand.night.stage=="flee" and hand.night.last=="dogs","real tap sends Zhuchka while Durak is suspended")
     _check(t.dogs_button.text.begins_with("Жучка · ") and t.notice.text=="Жучка спугнула вора.",
      "the single Zhuchka caption and report follow successful intervention")
    var before:Array=[panel.rules.hands.duplicate(true),panel.rules.stock.duplicate(),panel.rules.table.duplicate(true),panel.rules.turn()]
    _check(Context.focus(t,"desk"),"Return to the physical desk context")
    await _tap(t.head_look.primary,"Return to the desk")
    await create_timer(.62).timeout
    if _focus(t,"dog") and await _tap(t.head_look.primary,"Turn back to Жучка"):
     var after:Array=[panel.rules.hands,panel.rules.stock,panel.rules.table,panel.rules.turn()]
     _check(t.durak_panel==panel and panel.visible and before==after,"looking back immediately resumes the same hands, stock, table and turn")
     _advance(Watch.DURATION-float(hand.night.seconds)+1.2)
     _check(not panel.visible and "morning" in actions,"09:00 ends the shift even with cards open")
 print("Guard cozy integration: ",checks-failures,"/",checks," checks, ",failures," failures. Display ",DisplayServer.get_name())
 t.queue_free();await _frames()
 quit(1 if failures>0 else 0)
