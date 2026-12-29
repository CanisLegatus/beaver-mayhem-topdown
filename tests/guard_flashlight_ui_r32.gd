extends "res://tests/guard_walk_runtime.gd"
const Context=preload("res://tests/guard_context_fixture.gd")
const Radial=preload("res://scripts/jobs/guard_radial_hud.gd")

func _layout(label:String)->void:
 var chip:Button=table.flashlight_button
 check(chip.get_rect()==Radial.FLASHLIGHT,label+" compact reference location")
 check(chip.size.x==chip.size.y and chip.size.x>=52.,label+" square mobile hit target")
 check(table.table_hit.get_global_rect().encloses(chip.get_global_rect()),label+" inside the live viewport")
 for other:Button in [head.primary,head.secondary,table.dogs_button,table.salt.toggle,table.salt.fire]:
  if other.visible:check(not chip.get_global_rect().intersects(other.get_global_rect()),label+" separate touch rect from "+other.name)
 var icon:=chip.get_node("GuardActionGlyph") as TextureRect
 var charge:=chip.get_node("GuardFlashlightCharge") as Label
 check(icon.texture!=null and icon.mouse_filter==Control.MOUSE_FILTER_IGNORE and charge.mouse_filter==Control.MOUSE_FILTER_IGNORE,label+" actual art, labels cannot eat taps")

func _test()->void:
 Input.emulate_mouse_from_touch=false
 root.size=Vector2i(960,540)
 g=Game.new();root.add_child(g);await process_frame
 await button(g.view.panel.get_node("FrontMenu").actions.Districts)
 await button(g.view.panel.get_node("OpenTestJobs"))
 await button(g.view.panel.get_node("GuardShiftLab"))
 table=g.view.guard_lab.screen.content
 var began:=Time.get_ticks_msec()
 while table.has_meta("guard_warming") and Time.get_ticks_msec()-began<120000:await process_frame
 head=table.head_look;flow=table.supply;walker=head.walk
 check(not table.flashlight_button.visible and not table.flashlight.visible,"pre-check-in chip and hand light stay off")
 check(Context.checked_in(table),"actual paid entry")
 _layout("960x540")
 root.size=Vector2i(1280,540);await process_frame;await process_frame
 _layout("ultrawide")
 root.size=Vector2i(960,540);await process_frame;await process_frame
 var before:float=flow.stock.battery_seconds
 var first:=Time.get_ticks_usec()
 await button(table.flashlight_button)
 print("FLASHLIGHT_TOUCH_HEADLESS_US ",Time.get_ticks_usec()-first)
 check(table.flashlight_on and table.flashlight.visible and table.flashlight.shadow_enabled and table.flashlight_model.visible and not flow.props.flashlight_shelf.visible and flow.stock.battery_seconds>before-1.,"first physical touch lights shadowed scene; only elapsed charge")
 # The active physical FreeCell is selected via normal touch menu.
 check(head.primary.text=="Новый расклад","fresh table starts empty")
 await button(head.primary)
 check(not table.flashlight_button.visible and table.guard_overlay_open(),"modal chooses deal without overlapping equipment")
 var offer:Button
 for node in table.guard_overlay.get_children():
  if node is Button and node.text.begins_with("Обычный"):offer=node;break
 if not is_instance_valid(offer):check(false,"real ordinary-deal offer");quit(1);return
 await button(offer);await wait(1.1)
 check(table.state.get("dealt",false) and not table.flashlight_button.visible and table.flashlight_on and table.flashlight.visible,"card focus hides chip without turning light off")
 # Select an actual visible card through the job viewport's screen-touch
 # route, not a call to the deck's _activate or rules.
 var picked:=false
 for tile:Dictionary in table.positions:
  if tile.location>=8:continue
  var w:Vector3=table.board_world(tile.pos+Vector3.UP*.012)
  var local:Vector2=table.camera.unproject_position(w)/Vector2(table.viewport.size)*table.table_hit.size
  var at:Vector2=table.table_hit.get_global_rect().position+local
  if not Rect2(300,120,360,260).has_point(local) or table._pick(local).x!=tile.location:continue
  await touch(at,true);await touch(at,false)
  if table.selected.x==tile.location:picked=true;break
 check(picked,"physical card accepts normal raw touch during lit deal")
 # A head turn uses genuine raw touch. It restores the chip without
 # relocating the player or discarding their selected card.
 await swipe(Vector2(160,0),7);await wait(.25)
 check(head.looking and table.flashlight_button.visible and table.flashlight_on,"looking away restores thumb chip")
 await button(table.flashlight_button)
 check(not table.flashlight_on and not table.flashlight.visible and flow.props.flashlight_shelf.visible,"second tap turns actual light off")
 await focus("dog_cards")
 await button(head.primary);await wait(1.2)
 check(is_instance_valid(table.durak_panel) and table.durak_panel.visible and not table.flashlight_button.visible,"Durak view also hides chip")
 print("FLASHLIGHT UI R32 ",checks-failure,"/",checks)
 g.queue_free();await process_frame;await process_frame;quit(int(failure>0))
