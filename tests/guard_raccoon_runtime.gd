extends SceneTree
const Table=preload("res://scripts/jobs/freecell_table.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Stock=preload("res://scripts/jobs/guard_supply.gd")
const R=preload("res://scripts/jobs/guard_raccoon_state.gd")
const Context=preload("res://tests/guard_context_fixture.gd")
var checks:=0
var bad:=0
var capture:=""
var mass:=false
var only_yard:=false
func _initialize()->void:_test.call_deferred()
func ck(ok:bool,msg:String)->void:
 checks+=1
 if not ok:bad+=1;printerr("FAIL raccoon runtime: ",msg)
func tap(b:Button)->void:
 if not is_instance_valid(b) or not b.is_visible_in_tree() or b.disabled:ck(false,"visible usable button "+str(b));return
 for press in [true,false]:
  var e:=InputEventScreenTouch.new()
  e.index=7;e.position=b.get_global_rect().get_center();e.pressed=press
  root.push_input(e,true);await process_frame
 await process_frame
func snap(table:Control,name:String,eye:Vector3,target:Vector3)->void:
 if capture.is_empty() or DisplayServer.get_name()=="headless":return
 var old:Transform3D=table.camera.global_transform
 var fov:float=table.camera.fov
 table.camera.global_transform=Transform3D(Basis.looking_at(target-eye),eye)
 table.camera.fov=57.
 table.viewport.render_target_update_mode=SubViewport.UPDATE_ONCE
 await process_frame
 RenderingServer.force_draw(false)
 await process_frame
 RenderingServer.force_draw(false)
 ck(root.get_texture().get_image().save_png(capture.path_join(name+".png"))==OK,"actual native "+name)
 table.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
 table.camera.global_transform=old;table.camera.fov=fov
func _test()->void:
 Input.emulate_mouse_from_touch=false
 root.size=Vector2i(1280,720)
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("capture="):capture=arg.trim_prefix("capture=")
  if arg=="mass":mass=true
  if arg=="only_yard":only_yard=true
 if not capture.is_empty():root.size=Vector2i(960,540)
 var count:=25 if mass else 8
 var hand:=Watch.create_shift(0,23)
 hand.night.raids=[];hand.night.radio={};hand.night.chatter=[]
 hand.night.raccoons=R.seed_state(int(hand.night.seed),count,2.)
 var t:=Table.new();t.supply_stock=Stock.fresh()
 t.supply_stock.tea=10;t.supply_stock.coffee=5;t.supply_stock.ammo=20;t.supply_stock.food=5;t.supply_stock.satiety=90.
 t.durak_wallet.assign([func():return 100,func(_delta):return true])
 root.add_child(t);t.setup(hand,func(_action):pass,false);t.set_process(false)
 await process_frame
 if not Context.checked_in(t):printerr("FAIL check-in fixture");quit(2);return
 if not capture.is_empty():t.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
 var c=t.raccoons
 ck(is_instance_valid(c) and c.active()==false and c.source_loaded,"actual model imported and preloaded")
 ck(c.low_count==maxi(0,count-8),"reduced geometry reserved beyond eight high-detail cast members")
 ck(c.actors.size()==count and c.actors.all(func(row):return row.anim!=null and row.anim.has_animation(&"walk") and row.anim.has_animation(&"idle") and row.anim.has_animation(&"climb") and row.anim.has_animation(&"flee")),"unique actual rigs and all clips preloaded")
 # Physically close panes using real hinge transitions at the source.
 var p=t.cozy.portals
 ck(p.toggle("window_left",Vector3(-1.,0.,-3.1)) and p.toggle("window_right",Vector3(1.,0.,-3.1)),"actual sashes close")
 for i in 45:await process_frame
 ck(not c.apertures().values().has(true),"all actual portals closed")
 var initial:=t.supply_stock.duplicate()
 var climbed:=false;var litter:=false
 var captured_fence:=false
 var captured_yard:=false
 for i in range(1,801):
  t.night.seconds=float(i)*.125;c.advance(.125)
  var climbs:Array=c.state.actors.filter(func(a):return absf(a.pos.x)>7.4 and a.pos.y>1.3)
  climbed=climbed or not climbs.is_empty()
  litter=litter or c.state.actors.any(func(a):return absf(a.pos.x)>3.8 and absf(a.pos.x)<6.5 and a.pos.z< -12.25 and a.pos.y>.48)
  if not captured_fence and not climbs.is_empty() and not capture.is_empty() and not mass:
   var toppers:Array=c.actors.filter(func(row):return row.node.visible and row.node.position.y>1.75 and absf(row.node.position.x)>7.5)
   if not toppers.is_empty():
    captured_fence=true
    var target:Vector3=toppers.front().node.position
    await snap(t,"raccoon-fence",target+Vector3(-signf(target.x)*2.25,1.0,1.9),target+Vector3.UP*.15)
  if not captured_yard and not capture.is_empty() and t.night.seconds>=(48. if mass else 25.):
   var group:Array=c.state.actors.filter(func(a):return a.phase in ["yard","enter_yard"] and absf(a.pos.x)<6. and a.pos.z< -8.)
   if group.size()>=(14 if mass else 6):
    captured_yard=true
    await snap(t,"raccoon-yard-group",Vector3(.1,2.35,-7.0),Vector3(0.,.55,-13.7))
    if only_yard:
     print("RACCOON NATIVE MASS ",count," actors, yard group ",group.size())
     t.queue_free();await process_frame;quit(int(bad>0));return
 ck(c.active() and climbed and litter,"live model cast climbs fence and hoppers")
 ck(c.actors.all(func(row):return row.node.visible),"every cast member now visible in actual game")
 ck(t.supply_stock==initial and c.state.actors.all(func(a):return not a.inside),"closed doors and sashes protect supplies")
 if not captured_yard:await snap(t,"raccoon-yard",Vector3(.1,2.1,-7.2),Vector3(-1.1,.55,-12.1))
 if only_yard:t.queue_free();await process_frame;quit(int(bad>0));return
 # Re-open only the actual left pane, then wait with model and dog simulation.
 ck(p.toggle("window_left",Vector3(-1.,0.,-3.1)),"reopen a real window")
 for i in 45:await process_frame
 ck(c.apertures().left and not c.apertures().right,"single physical aperture available")
 var entered:=false;var busy:=false;var got_loot:=false;var captured_window:=false;var attempted_close:=false
 for i in range(801,2401):
  t.night.seconds=float(i)*.125;c.advance(.125)
  entered=entered or c.state.actors.any(func(a):return a.inside)
  busy=busy or c.busy()
  got_loot=got_loot or c.state.damage.values().any(func(n):return int(n)>0)
  if not attempted_close:
   var climbing:Array=c.state.actors.filter(func(a):return a.phase=="enter_room" and a.portal=="left" and a.index==a.cross and not a.inside)
   if not climbing.is_empty():
    attempted_close=true
    var a:Dictionary=climbing.front()
    var target:Vector3=a.pos
    if not capture.is_empty():
     captured_window=true
     await snap(t,"raccoon-window",Vector3(.65,1.62,-2.86),target)
    ck(p.toggle("window_left",Vector3(-1.,0.,-3.1)),"close real sash with animal on outer sill")
    for j in 45:await process_frame
    ck(not c.apertures().left,"pane now physically closed")
    for j in 6:
     t.night.seconds+=.125;c.advance(.125)
    ck(not a.inside and a.phase!="enter_room" and a.pos.z< -4.43,"interrupted climb reverses outside without crossing or teleport")
    ck(p.toggle("window_left",Vector3(-1.,0.,-3.1)),"reopen sash for intrusion")
    for j in 45:await process_frame
  if entered and busy and got_loot and c.busy():
   ck(not t._guard_dog_action_ready() and "енот" in t._guard_dog_block_reason(),"actual dog command blocked during fight")
   var dogs_before:float=t.night.dogs
   t._intercept("dogs")
   ck(t.night.dogs==dogs_before and "енот" in t.notice.text,"manual whistle cannot bypass dog fight")
   t._dog_supply()
   ck(t.night.dogs==dogs_before,"automatic dog dispatch cannot bypass fight")
   break
 ck(attempted_close and entered and busy and got_loot,"physical intrusion, real dog lock and supply damage")
 ck(c.state.actors.all(func(a):return not a.inside or a.entry_portal=="left"),"only open left window entered")
 var present:Array=c.state.actors.filter(func(a):return a.inside and a.phase!="gone")
 if not present.is_empty():await snap(t,"raccoon-room",Vector3(.12,1.56,-2.4),present.front().pos+Vector3.UP*.15)
 # Service is called via actual physical phone UI.
 ck(Context.focus(t,"phone"),"physical phone target")
 await tap(t.head_look.primary)
 for i in 42:await process_frame
 ck(t.supply.mode=="phone" and t.supply.control_service.visible,"animal control option on real phone panel")
 await tap(t.supply.control_service)
 var remaining:int=c.service_remaining()
 ck(remaining>=180 and remaining<=300 and t.supply.control_service.disabled,"phone creates one delayed service")
 var due:float=c.state.service_due
 await snap(t,"raccoon-call",t.camera.global_position,t.supply.props.PHONE_AT)
 t.supply.close()
 for i in 45:await process_frame
 # Existing actual fictional report noise is routed to infestation; verify
 # simultaneous flee without paying per-animal thief interception rewards.
 var prev_scared:int=c.state.scared
 var ammo_before:int=t.supply_stock.ammo
 if ammo_before>0:
  t.head_look.refresh()
  await tap(t.salt.toggle)
  for j in 50:await process_frame
  t.head_look.refresh()
  await tap(t.salt.fire)
  ck(c.state.scared>prev_scared and t.supply_stock.ammo==ammo_before-1,"real guard trigger frightens animals and spends one round")
  t.salt.leave()
 else:
  var n_scared:int=c.frighten(t.camera.global_position)
  ck(n_scared>0 and c.state.scared==prev_scared+n_scared,"scare route after ammo exhausted")
 # May all escape before van arrives; keep at least one trapped for the
 # service fixture by closing the casement. Service opens existing front leaf.
 p.toggle("window_left",Vector3(-1.,0.,-3.1))
 for i in 45:await process_frame
 var start:=int(t.night.seconds/.125)
 var seen_van:=false;var captured_van:=false
 for i in range(start+1,int((due+90.)/.125)+1):
  t.night.seconds=float(i)*.125;c.advance(.125)
  seen_van=seen_van or is_instance_valid(c.van) and c.van.visible
  if seen_van and not captured_van and not capture.is_empty() and absf(c.van.position.x-5.3)<1.:
   captured_van=true;await snap(t,"raccoon-service",Vector3(1.0,2.1,-23.8),c.van.position+Vector3.UP*.7)
  if i%16==0:await process_frame
 ck(seen_van,"service van appears physically on approach")
 ck(c.state.phase=="done" and c.state.actors.all(func(a):return a.phase=="gone"),"service clears saved logical population")
 ck(c.actors.all(func(row):return not row.node.visible),"resolved models are hidden")
 for j in 90:
  t.night.seconds+=.125;c.advance(.125)
 ck(not c.busy() and not t.cozy.dog.has_meta("yard_driver") and t._guard_dog_action_ready(),"actual dog returned and whistle becomes available after service")
 print("RACCOON RUNTIME ",checks-bad,"/",checks," cast=",count," damage=",c.state.damage," scared=",c.state.scared)
 t.queue_free();await process_frame;await process_frame
 quit(int(bad>0))
