extends SceneTree
# End-to-end GUI recording fixture. Never fast-forward the watch or disable normal processing.
# Sets a deterministic shift, empty store and disposable money in the public test menu only.
const Game=preload("res://scripts/game.gd")
const Ledger=preload("res://scripts/jobs/guard_supply.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Radio=preload("res://scripts/jobs/guard_radio_wave.gd")
const Cast=preload("res://scripts/jobs/guard_radio_actors.gd")
const MAX_ORDER:={"water":1,"tea":10,"coffee":5,"food":5,"ammo":20,"battery":3}
var g
var table
var lab
var flow
var failed:=0
var checks:=0
var trace:=[]
var proof:=""
var bounds_only:=false
var profile_only:=false
var metrics:=[]
var last_check:=0.
var recording:AudioEffectRecord
var audio_started:=0.0

func _initialize()->void:_test.call_deferred()

func check(ok:bool,name:String)->void:
 checks+=1
 if not ok:
  failed+=1
  printerr("FAIL guard polish: ",name)

func mark(name:String)->void:
 var stamp:=float(table.night.seconds) if is_instance_valid(table) else 0.
 trace.append({"at":stamp,"action":name})
 print("GUARD POLISH: %.2f · %s"%[stamp,name])

func wall(seconds:float)->void:
 await create_timer(seconds,true,false,false).timeout

func tap(button:Button, delay:=.10)->void:
 if not is_instance_valid(button) or not button.is_visible_in_tree() or button.disabled:
  check(false,"available touch control "+(String(button.name) if is_instance_valid(button) else "?"));return
 for press:bool in [true,false]:
  var event:=InputEventScreenTouch.new()
  event.position=button.get_global_rect().get_center();event.pressed=press;event.index=4
  root.push_input(event,true);await process_frame
 await wall(delay)

func phase_is(p:String,max_wait:float)->bool:
 var deadline:=Time.get_ticks_msec()+int(max_wait*4000.)
 while Time.get_ticks_msec()<deadline:
  if table.night.delivery.get("phase","idle")==p:return true
  _measure();await process_frame
 return false

func snap(name:String)->void:
 if proof.is_empty() or DisplayServer.get_name()=="headless":return
 await process_frame;await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK,"native frame "+name)

func fixture()->Dictionary:
 var blank:=Ledger.fresh()
 for key:String in Ledger.CAP:blank[key]=0
 blank.satiety=70.
 for i:int in range(1,10000):
  var n:=Watch.create(i)
  Radio.attach(n)
  if n.radio.get("wanted",0)!=5 or n.radio.begin>125. or n.radio.warn_at<63.:continue
  if not n.raids.is_empty() and n.raids[0][0]<n.radio.begin:continue
  var s:=blank.duplicate(true)
  var w:=n.duplicate(true)
  Ledger.place(s,w,MAX_ORDER,true,func():return 500,func(_delta):return true)
  if w.delivery.packed==MAX_ORDER or w.delivery.packed.water!=1:continue
  return {"night":n,"stock":blank}
 return {}

func _start_sfx_record()->void:
 var bus:=AudioServer.get_bus_index(&"SFX")
 if bus<0:return
 recording=AudioEffectRecord.new()
 recording.format=AudioStreamWAV.FORMAT_16_BITS
 AudioServer.add_bus_effect(bus,recording)
 audio_started=Time.get_unix_time_from_system()
 recording.set_recording_active(true)

func _finish_sfx_record()->void:
 if recording==null:return
 recording.set_recording_active(false)
 var mixer_audio:=recording.get_recording()
 if mixer_audio!=null:mixer_audio.save_to_wav(proof.path_join("guard-sfx-mixer.wav"))

func _measure()->void:
 var elapsed:=float(table.night.seconds)
 if elapsed-last_check<.35:return
 last_check=elapsed
 var v:Viewport=table.viewport
 metrics.append({"t":elapsed,"mode":flow.mode,"phase":table.night.delivery.get("phase","idle"),
  "draw_calls":v.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
  "objects":v.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_OBJECTS_IN_FRAME),
  "primitives":v.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
  "process_ms":Performance.get_monitor(Performance.TIME_PROCESS)*1000.})

func wait_until(seconds:float, deadline:float)->bool:
 var until:=Time.get_ticks_msec()+int(deadline*4000.)
 while Time.get_ticks_msec()<until:
  if float(table.night.seconds)>=seconds:return true
  _measure();await process_frame
 return false

func inspect(key:String)->void:
 await tap(flow.launcher)
 await tap(flow.quick[key],.82)
 check(flow.mode==key,"actual stock touch opens "+key)
 mark("Осмотр: "+key)
 await snap("stock_"+key)
 await tap(flow.return_button,.74)

func _bounds()->void:
 var variants:Dictionary={"water":[0,1000,2500,5000],"tea":[0,1,5,10],"coffee":[0,1,2,5],
  "food":[0,1,2,5],"ammo":[0,1,10,20]}
 for key:String in Ledger.UNITS:
  await tap(flow.launcher)
  await tap(flow.quick[key],.95)
  var p=flow.props
  var storage_key:="water_ml" if key=="water" else key
  for value:int in variants[key]:
   flow.stock[storage_key]=value
   flow.sync()
   await wall(.14)
   if key=="water":
    check(is_equal_approx(p.water_amount,float(value)) and p.water_mesh.visible==(value>0),"water has matching physical fill demand %d"%value)
    if value>0:
     var global_surface:Vector3=p.jug.global_basis*p.water_normal
     check(global_surface.normalized().dot(Vector3.UP)>.995,"basin liquid has world-level up at %d mL"%value)
   else:
    var visible:=0
    var locations:Dictionary={}
    for unit:Node3D in p.shelves[key].get_children():
     if unit.is_visible_in_tree():
      visible+=1
      locations[unit.global_position]=true
    check(visible==value and locations.size()==value and p.visible_stock_count(key)==value,"physical pieces and distinct locations for %s / %d"%[key,value])
   await snap("bounds_%s_%02d"%[key,value])
  await tap(flow.return_button,.74)
 # Isolated receiving extreme; exercise the same physical receiver with all 41.
 # This appendix is not the independent real-time shift recording.
 for key:String in Ledger.CAP:flow.stock[key]=0
 flow.sync()
 var now:=float(table.night.seconds)
 var full:=MAX_ORDER.duplicate(true)
 table.night.delivery={"phase":"knock","due":now,"phase_at":now,"until":now+32.,
  "serial":flow.stock.serial,"asked":full.duplicate(true),"packed":full,"away":0.0}
 await tap(flow.rear,1.08);await tap(flow.action,1.30)
 check(flow.mode=="bag" and flow.props.visible_bag_count()==44,"full 44 physical units in organizer")
 var unique:Dictionary={}
 for key:String in Ledger.UNITS:
  var items:Array=flow.props.bag_item_nodes(key)
  check(items.size()==MAX_ORDER[key],"full physical delivery row "+key)
  for unit:Node3D in items:unique[unit.global_position]=true
 check(unique.size()==44,"each piece has unique organizer placement")
 await snap("organizer_full_front")
 await tap(flow.inspect_right,.74);await snap("organizer_full_top")
 print("GUARD POLISH BOUNDS: %d/%d"%[checks-failed,checks])
 quit(int(failed>0))

func _profile_views()->void:
 # Isolate identical camera/world timestamps. No pause/fixture in the live movie.
 table.set_process(false)
 var p=flow.props
 table.night.delivery={"phase":"approach","phase_at":0.,"until":8.}
 p.show_delivery("approach",{},.51)
 for _frame:int in 4:await process_frame
 p.set_process(false)
 for key:String in ["delivery_approach","door"]:
  flow.mode=key
  table.camera.transform=p.camera_pose(key)
  table.camera.fov=p.camera_fov(key)
  table.view_in_motion=false
  var exact_transform:Transform3D=table.camera.transform
  var readings:=[]
  for enabled:bool in [false,true]:
   flow.rear_view_culling=enabled;flow._sync_camera_visibility()
   check(table.camera.transform==exact_transform and table.yard.visible!=enabled,"identical camera with expected front-yard visibility "+key)
   var samples:=[]
   for _frame:int in 9:
    await process_frame;await RenderingServer.frame_post_draw
    samples.append(table.viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))
   samples.sort()
   readings.append(samples[4])
   await snap("perf_%s_%s"%[key,"culled" if enabled else "before"])
  print("GUARD PROFILE ",key,": ",readings[0]," -> ",readings[1]," draw calls")
  check(readings[1]<=readings[0],"rear view culling does not increase draw calls "+key)
 flow.mode=""
 flow._sync_camera_visibility()
 check(table.yard.visible and table.night.delivery.phase=="approach","front yard and unmodified gameplay state restored")
 print("GUARD POLISH PROFILE: %d/%d"%[checks-failed,checks])
 quit(int(failed>0))

func _test()->void:
 for a:String in OS.get_cmdline_user_args():
  if a.begins_with("capture="):proof=a.trim_prefix("capture=")
  elif a=="bounds":bounds_only=true
  elif a=="profile":profile_only=true
 if DisplayServer.get_name()=="headless":
  printerr("guard polish recording requires the real Godot viewport")
  quit(2);return
 Input.emulate_mouse_from_touch=false
 root.size=Vector2i(960,432)
 if not proof.is_empty() and not bounds_only and not profile_only:_start_sfx_record()
 var sample:=fixture()
 check(not sample.is_empty(),"real seed has a full requested order, genuine shortage and a five-visitor warning")
 if sample.is_empty():quit(2);return
 g=Game.new();root.add_child(g);await process_frame
 mark("Вход в смену через техническое меню")
 await tap(g.view.panel.get_node("FrontMenu").actions.Districts)
 await tap(g.view.panel.get_node("OpenTestJobs"))
 await tap(g.view.panel.get_node("GuardShiftLab"))
 lab=g.view.guard_lab
 table=lab.screen.content
 var began:=Time.get_ticks_msec()
 while table.has_meta("guard_warming") and Time.get_ticks_msec()-began<120000:await process_frame
 if not preload("res://tests/guard_context_fixture.gd").checked_in(table):printerr("FAIL check-in fixture");quit(1);return
 check(not table.has_meta("guard_warming") and is_instance_valid(table.supply),"shift preloading finished before play")
 flow=table.supply
 # Disposable stock/seed assignment happens at the start; no clock changes after here.
 var pressed_at:=float(table.night.seconds)
 table.night.clear();table.night.merge(sample.night)
 table.night.seconds=pressed_at
 table.attention.setup(table.night)
 flow.stock.merge(sample.stock,true)
 lab.screen.test_guard_wallet=500
 flow.sync()
 if not is_instance_valid(table.radio_cast):
  table.radio_cast=Cast.new();table.radio_cast.setup(table.yard)
 if bounds_only:
  await _bounds()
  return
 if profile_only:
  await _profile_views()
  return
 mark("Тестовый склад пуст; часы работают в реальном времени")
 for k:String in ["water","tea","coffee","food","ammo"]:await inspect(k)
 await tap(flow.launcher)
 await tap(flow.quick.phone,.85)
 mark("Подняли телефон")
 for id:String in Ledger.UNITS:
  for _unit:int in MAX_ORDER[id]:await tap(flow.plus[id],.01)
 check(flow.counts==MAX_ORDER,"all five SKUs requested from actual buttons at their limits")
 await tap(flow.speed)
 await tap(flow.confirm)
 check(table.night.delivery.asked==MAX_ORDER and is_equal_approx(table.night.delivery.due-table.night.delivery.phase_at,15.),"quoted full express 15-second delivery")
 mark("Максимальный заказ оплачен")
 await wait_until(float(table.night.seconds)+.7,4.)
 await tap(flow.rear,.74)
 await tap(flow.watch_courier,.63)
 mark("Наблюдаем реальный подъезд из игры")
 if not await phase_is("approach",13.):
  check(false,"vehicle begins approach during the express interval");quit(2);return
 await snap("courier_drive")
 await wait_until(float(table.night.delivery.due)-4.5,12.)
 await snap("courier_exit")
 if not await phase_is("knock",17.):
  check(false,"courier reaches contact at full quoted ETA");quit(2);return
 mark("Курьер у двери")
 await tap(flow.return_button,1.12)
 await tap(flow.action,1.42)
 check(table.night.delivery.phase=="open" and flow.mode=="bag","physical door opens and courier reveals bag")
 var asked:Dictionary=table.night.delivery.asked.duplicate(true)
 var packed:Dictionary=table.night.delivery.packed.duplicate(true)
 var actual:=0
 for id:String in Ledger.UNITS:actual+=int(packed[id])
 if flow.props.has_method("visible_bag_count"):
  check(int(flow.props.visible_bag_count())==actual,"exact physical quantities in the max-order tray")
 else:
  check(flow.props.bag_items.get_child_count()==actual,"exact physical quantities in the max-order tray")
 mark("Осмотр реальных товаров")
 await snap("bag_front");await tap(flow.inspect_left,.77);await snap("bag_left")
 await tap(flow.inspect_right,.70);await tap(flow.inspect_right,.70);await snap("bag_right")
 await tap(flow.claim_button,.74)
 for id:String in Ledger.UNITS:
  for _unit:int in (int(asked[id])-int(packed[id])):await tap(flow.plus[id],.035)
 await tap(flow.confirm,.69)
 check(table.night.delivery.phase=="leave" and flow.stock.discount,"factual shortage claim succeeds, goods filled and discount reserved")
 check(flow.stock.water_ml==5000 and flow.stock.tea==10 and flow.stock.coffee==5 and flow.stock.food==5 and flow.stock.ammo==20,"all capacities persist after dispute")
 mark("Точная претензия принята, курьер уходит")
 await tap(flow.watch_courier,.82)
 await snap("courier_departure")
 check(await phase_is("idle",15.),"courier and vehicle left")
 await tap(flow.return_button,.72);await tap(flow.return_button,.72)
 for k:String in ["water","tea","coffee","food","ammo"]:
  if float(table.night.seconds)+3.<float(table.night.radio.warn_at):await inspect(k)
 check(await wait_until(float(table.night.radio.warn_at)+.16,150.),"waited for natural warning in the same live shift")
 check(table.night.radio.warned,"radio warning fired")
 mark("Thrashers Radio сообщает о волне")
 await snap("radio_warned")
 await tap(table.view_button,.72)
 check(await wait_until(float(table.night.radio.begin)+.60,55.),"awaited scheduled surge without changing clock")
 check(Radio.active(table.night) and table.night.radio.actors.size()==5 and table.radio_cast.active_nodes.size()==5,"five independent visible world actors during the same encounter")
 mark("Пятеро одновременно во дворе")
 await snap("five_simultaneous")
 await wall(2.0)
 await tap(table.dogs_button,1.10)
 check(table.night.radio.dog_used,"Zhuchka participated in live arrival")
 await snap("zhuchka_chases")
 await wall(2.1)
 if not proof.is_empty():
  _finish_sfx_record()
  var f:=FileAccess.open(proof.path_join("trace.json"),FileAccess.WRITE)
  if f!=null:f.store_string(JSON.stringify({"timeline":trace,"performance":metrics,"seed":table.night.seed,"audio_started":audio_started}," "))
 print("GUARD POLISH: %d/%d"%[checks-failed,checks])
 quit(int(failed>0))
