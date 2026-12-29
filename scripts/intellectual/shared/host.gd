extends Node
## A disposable presentation controller over one durable physical object.
## Never pauses the tree, creates a duplicate room, or owns the player's purse.
const Registry=preload("res://scripts/intellectual/shared/registry.gd")
const Store=preload("res://scripts/intellectual/shared/store.gd")
const Worker=preload("res://scripts/cards/shared/async_jobs.gd")
const Work=preload("res://scripts/intellectual/shared/work.gd")
const Values=preload("res://scripts/intellectual/shared/value_guard.gd")
signal changed(instance_id:String)
signal ready_for_play
signal hint_ready(result:Dictionary)
signal solution_ready(result:Dictionary)
signal notice(text:String)
signal commands_requested(actions:Array)
signal book_requested(book_id:String)
signal closed(instance_id:String)
var store:Dictionary
var record:Dictionary={}
var instance_id:=""
var anchor:Node3D
var camera:Camera3D
var extent:=Vector2.ONE
var wallet:Array=[]
var provider:Script
var surface:Node3D
var descriptor:Dictionary={}
var broker:Node
var pending:Dictionary={}
var observation:Dictionary={}
var focused:=true
var _closed:=false
var _ready_session:=false
var _tick_acc:=0.
var _ai_retry:=0.
var _current_hint:Variant=null
var _queued_action:Dictionary={}
var _hint_revision:=-1
var _metrics_age:=0.
var _native:Node
var _native_wait:Dictionary={}
var _native_failed:=false
var _native_identity:=""
var last_commands:Array=[]
var _solution_path:Array=[]
var _solution_cursor:=0
var _solution_revision:=-1
var _solution_auto:=false
var _solution_delay:=0.
func setup(data:Dictionary,id:String,world_anchor:Node3D,world_camera:Camera3D,size:Vector2,wallet_callbacks:Array=[])->void:
 store=data;instance_id=id;anchor=world_anchor;camera=world_camera;extent=size;wallet=wallet_callbacks
func _ready()->void:
 var root:=get_tree().root
 broker=root.get_node_or_null("BeaverCardWorker")
 if broker==null:
  broker=Worker.new();broker.name="BeaverCardWorker";root.add_child.call_deferred(broker)
 broker.completed.connect(_completed)
 _resume.call_deferred()
func _resume()->void:
 if _closed:return
 record=store.get("instances",{}).get(instance_id,{})
 if record.is_empty() or not is_instance_valid(anchor) or not is_instance_valid(camera):
  notice.emit("Этот экземпляр больше недоступен.");return
 provider=Registry.provider_for(record.game)
 descriptor=Registry.descriptor(record.game,provider)
 if provider==null or descriptor.is_empty():
  notice.emit("Не удалось загрузить правила игры; сохранение не изменено.");return
 if record.get("state")==null:
  var variants:Array=descriptor.get("variants",[])
  if variants.is_empty():notice.emit("Нет доступных разновидностей.");return
  var default_variant:String={"rubik":"3x3","fifteen":"4x4"}.get(record.game,variants[0].get("id","default"))
  var chosen:=String(record.get("initial_variant",default_variant))
  begin(chosen,record.get("initial_options",{}))
 else:
  var ticket:int=broker.launch(Work,"resume",[provider,record.state,int(record.get("seat",0))],"int.resume")
  if ticket<0:notice.emit("Вычислитель занят. Закройте другую игру.");return
  pending={"ticket":ticket,"revision":record.revision,"kind":"resume"}
func busy()->bool:return not pending.is_empty() or not _native_wait.is_empty()
func begin(variant:String,options:Dictionary={},stake:int=0)->bool:
 if _closed or busy() or provider==null or not Values.valid(options):return false
 # An unfinished object may be retained indefinitely; explicit 'begin'
 # from a physical variant/reset control is required to overwrite it.
 if int(record.get("escrow",0))>0 and not bool(record.get("settled",true)):return false
 var known:=false
 for row:Dictionary in descriptor.get("variants",[]):
  if String(row.get("id",""))==variant:known=true;break
 if not known:return false
 if stake<0 or stake>1000 or (stake>0 and (record.game!="domino" or wallet.size()!=2 or int(wallet[0].call())<stake)):return false
 var o:=options.duplicate(true);o.human_seat=int(o.get("human_seat",0))
 var seed:int=int(record.seed) if record.get("state")==null else hash([record.seed,record.revision,variant])
 var ticket:int=broker.launch(Work,"create",[provider,record.game,variant,seed,o],"int.create")
 if ticket<0:return false
 pending={"ticket":ticket,"revision":record.revision,"kind":"create","variant":variant,"seed":seed,"options":o,"stake":stake}
 return true
func action_requested(action:Dictionary)->bool:
 if not focused or not _ready_session or _closed or not Values.valid(action):return false
 if busy():
  if pending.get("kind")=="apply" and pending.get("action",{}).get("type")=="tick" and _queued_action.is_empty():
   _queued_action=action.duplicate(true);return true
  return false
 return _queue_action(action,false,true)
func _queue_action(action:Dictionary,solution_step:=false,human_tap:=false)->bool:
 if not Values.valid(action):return false
 _current_hint=null;_hint_revision=-1
 if not solution_step:_clear_solution()
 var ticket:int=broker.launch(Work,"apply",[provider,record.state,action,int(record.get("seat",0))],"int.apply")
 if ticket<0:return false
 pending={"ticket":ticket,"revision":record.revision,"kind":"apply","action":action.duplicate(true),"solution_step":solution_step,"human_tap":human_tap}
 return true
func _mount_surface()->bool:
 if is_instance_valid(surface):surface.queue_free();surface=null
 last_commands.clear()
 var script:=Registry.surface_for(record.game)
 if script==null:notice.emit("Нет физической модели этой игры.");return false
 var n:Variant=script.new()
 if not n is Node3D:
  if n is Node:n.queue_free()
  notice.emit("Физический объект не является 3D-моделью.");return false
 surface=n
 anchor.add_child(surface)
 if not surface.has_method("setup") or not surface.has_method("show_view") or not surface.has_signal("action_requested"):
  surface.queue_free();surface=null;notice.emit("Неполный интерфейс 3D-объекта.");return false
 surface.setup(record.game,record.variant,extent,camera)
 if surface.has_method("set_held_view"):surface.set_held_view(anchor.get_parent()==camera)
 surface.action_requested.connect(action_requested)
 if surface.has_signal("commands_requested"):surface.commands_requested.connect(func(actions:Array):
  last_commands=actions.duplicate(true)
  if focused:commands_requested.emit(last_commands))
 if surface.has_signal("book_requested"):surface.book_requested.connect(func(_id:String):book_requested.emit("b.int."+record.game))
 return true
func _completed(ticket:int,kind:String,result:Variant)->void:
 if pending.is_empty() or ticket!=int(pending.ticket):return
 var job:=pending;pending={}
 if _closed or store.instances.get(instance_id,{})!=record or int(record.revision)!=int(job.revision):return
 if job.kind=="hint":
  _current_hint=result;_hint_revision=int(record.revision)
  if result is Dictionary and not result.is_empty():
   notice.emit(String(result.get("label",result.get("message",result.get("explanation","Подтверждён следующий ход")))))
   record.assisted=true;changed.emit(instance_id)
   hint_ready.emit(result.duplicate(true))
   if is_instance_valid(surface) and surface.has_method("show_hint"):surface.show_hint(result)
  else:notice.emit("Для этого состояния ход не подтверждён.")
  return
 if job.kind=="solution":
  _clear_solution()
  if result is Dictionary and result.get("status","")=="solved" and result.get("path",[]) is Array:
   _solution_path=result.path.duplicate(true);_solution_revision=int(record.revision)
   if not _solution_path.is_empty():
    record.assisted=true
    var message:="Найден путь: %d ходов"%_solution_path.size()
    if bool(result.get("optimal",false)):message+=" · минимум доказан"
    else:message+=" · минимум не подтверждён"
    notice.emit(message);changed.emit(instance_id)
   if _solution_path.is_empty():notice.emit("Позиция уже решена.")
   solution_ready.emit(result.duplicate(true))
  else:
   var status:String=String(result.get("status","unknown")) if result is Dictionary else "unknown"
   notice.emit("Доказано: из этой позиции нет решения." if status=="unsolvable" else "Решатель не подтвердил решение за отведённый поиск.")
   solution_ready.emit({"status":status,"path":[]})
  return
 if job.kind=="native_view":
  if focused and result is Dictionary and not result.is_empty():_start_native(result,int(job.seat))
  elif focused:_internal_ai(int(job.seat))
  return
 if job.kind=="ai":
  if result is Dictionary and not result.is_empty():_queue_action(result)
  else:_ai_retry=2.;notice.emit("Сопернику требуется дополнительный расчёт.")
  return
 if not result is Dictionary or not bool(result.get("ok",false)):
  if job.get("solution_step",false):_clear_solution()
  notice.emit(String(result.get("error","Действие отклонено.") if result is Dictionary else "Вычисление не завершилось."));return
 if job.kind=="create":
  var stake:int=int(job.get("stake",0))
  if stake>0 and (wallet.size()!=2 or not bool(wallet[1].call(-stake))):
   notice.emit("Не удалось внести игровую ставку.");return
  record.variant=job.variant;record.seed=job.seed;record.seat=int(job.options.get("human_seat",0));record.elapsed=0.;record.moves=0
  record.recorded=false;record.assisted=false;record.escrow=stake;record.settled=stake==0
  _clear_solution()
 if job.kind!="resume":
  record.state=result.state;record.revision+=1
  if job.kind=="apply" and String(job.action.get("type",""))!="tick":record.moves+=1
  if job.get("human_tap",false) and OS.has_feature("android"):Input.vibrate_handheld(12,.35)
  if job.get("solution_step",false):
   _solution_cursor+=1;_solution_revision=int(record.revision)
   if _solution_cursor>=_solution_path.size():_solution_auto=false
   _solution_delay=.48
 observation=result.view
 if job.kind in ["create","resume"] and not _mount_surface():return
 _ready_session=true
 surface.show_view(observation,job.kind!="resume")
 _update_metrics()
 var msg:=String(observation.get("message",""))
 if not msg.is_empty():notice.emit(msg)
 Store.record_finish(store,record,result.state)
 _settle()
 changed.emit(instance_id)
 if job.kind in ["create","resume"]:ready_for_play.emit()
func _settle()->void:
 if bool(record.get("settled",true)) or wallet.size()!=2:return
 var state:Dictionary=record.state
 if String(state.get("status","playing")) not in ["finished","won","lost","draw","solved","complete"]:return
 var winners:Variant=state.get("winning_seats",observation.get("winning_seats",[]))
 if not winners is Array:return
 var stake:=int(record.escrow)
 var n:=clampi(int(state.get("n",observation.get("player_count",2))),2,9)
 var payout:=stake if winners.is_empty() else (stake*n/int(winners.size()) if int(record.get("seat",0)) in winners else 0)
 if payout>0 and not bool(wallet[1].call(payout)):return
 record.settled=true
 changed.emit(instance_id)
func request_hint()->bool:
 if int(record.get("escrow",0))>0 and not bool(record.get("settled",true)):return false
 if not focused or not _ready_session or busy() or not provider.has_method("suggest"):return false
 var ticket:int=broker.launch(Work,"hint",[provider,record.state,int(record.get("seat",0))],"int.hint")
 if ticket<0:return false
 pending={"ticket":ticket,"revision":record.revision,"kind":"hint"};return true
func has_hint()->bool:
 if not _current_hint is Dictionary or _hint_revision!=int(record.get("revision",-1)):return false
 var action:Variant=_current_hint.get("action",_current_hint)
 return action is Dictionary and action.has("type")
func apply_hint()->bool:
 if not has_hint():return false
 var action:Variant=_current_hint.get("action",_current_hint)
 return action is Dictionary and action.has("type") and action_requested(action)
func _clear_solution()->void:
 _solution_path.clear();_solution_cursor=0;_solution_revision=-1;_solution_auto=false
func request_solution()->bool:
 if int(record.get("escrow",0))>0 and not bool(record.get("settled",true)):return false
 if not focused or not _ready_session or busy() or not provider.has_method("solution"):return false
 var ticket:int=broker.launch(Work,"solution",[provider,record.state,int(record.get("seat",0))],"int.solution")
 if ticket<0:return false
 pending={"ticket":ticket,"revision":record.revision,"kind":"solution"};notice.emit("Вычисляю решение…");return true
func has_solution()->bool:
 return _solution_revision==int(record.get("revision",-1)) and _solution_cursor<_solution_path.size()
func next_solution_step()->bool:
 if not focused or busy() or not has_solution():return false
 var action:Variant=_solution_path[_solution_cursor]
 if not action is Dictionary:return false
 return _queue_action(action,true)
func toggle_solution_playback()->bool:
 if not has_solution():return false
 _solution_auto=not _solution_auto;_solution_delay=0.;return true
func _update_metrics()->void:
 if is_instance_valid(surface) and surface.has_method("set_session_metrics"):
  surface.set_session_metrics(float(record.get("elapsed",0.)),int(record.get("moves",0)),store.stats.get(record.game,{}))
func _process(dt:float)->void:
 if _closed or not _ready_session:return
 _solution_delay=maxf(0.,_solution_delay-dt)
 _metrics_age+=dt
 if focused and _metrics_age>=.25:
  _metrics_age=0.;_update_metrics()
 _ai_retry=maxf(0.,_ai_retry-dt)
 if String(observation.get("status","playing")) in ["won","lost","draw","solved","finished","complete"]:return
 if focused:record.elapsed=float(record.get("elapsed",0.))+dt
 var running:=bool(observation.get("running",false))
 var interval:=clampf(float(observation.get("tick_interval",.1)),.025,5.)
 if running and focused:
  # Account for the time while a bounded worker is running; schedule a
  # deterministic batch instead of paying a full save validation per clock.
  # At overload the simulator visibly runs slower, never invents or drops
  # state transitions, and queued human pause/actions take priority.
  _tick_acc=minf(_tick_acc+dt,interval*64.)
 elif not running:_tick_acc=0.
 if busy() or broker.busy() or not focused:return
 if not _queued_action.is_empty():
  var action:=_queued_action;_queued_action={}
  _queue_action(action,false,true);return
 if _solution_auto and _solution_delay<=0.:
  if not next_solution_step():_solution_auto=false
  return
 if running:
  if _tick_acc>=interval:
   var base_batch:=clampi(int(observation.get("tick_batch",1)),1,64)
   var due:=clampi(floori(_tick_acc/interval),1,maxi(1,64/base_batch))
   if _queue_action({"type":"tick","count":due*base_batch}):_tick_acc-=due*interval
  return
 if _ai_retry>0. or int(descriptor.get("players",1))<2 or not provider.has_method("ai_action"):return
 var turn:Variant=observation.get("turn",record.get("seat",0))
 if not turn is int or int(turn)==int(record.get("seat",0)):return
 # The trusted worker creates an observation; the native or internal
 # opponent receives only its sanctioned public view.
 if _ensure_native():
  var ticket:int=broker.launch(Work,"ai_observation",[provider,record.state,int(turn)],"int.native_view")
  if ticket>=0:pending={"ticket":ticket,"revision":record.revision,"kind":"native_view","seat":int(turn)}
 else:_internal_ai(int(turn))
func _internal_ai(seat:int)->void:
 var ticket:int=broker.launch(Work,"decide_for",[provider,record.state,seat,hash([record.id,record.revision,seat])],"int.ai")
 if ticket>=0:pending={"ticket":ticket,"revision":record.revision,"kind":"ai"}
func _ensure_native()->bool:
 if _native_failed or record.game not in ["shogi","xiangqi"]:return false
 if is_instance_valid(_native):return _native.available(record.game)
 var path:="res://scripts/intellectual/strategy/native_engine.gd"
 if not ResourceLoader.exists(path):
  _native_failed=true;notice.emit("Встроенный соперник: внешняя шахматная машина не установлена.");return false
 var script:=load(path) as Script
 if script==null:
  _native_failed=true;notice.emit("Встроенный соперник: внешняя шахматная машина не загрузилась.");return false
 _native=script.new();add_child(_native)
 _native.engine_ready.connect(func(identity):_native_identity=String(identity);notice.emit("Движок: "+_native_identity))
 _native.answered.connect(_native_answered)
 _native.failed.connect(_native_failure)
 if not _native.available(record.game):
  _native_failed=true;notice.emit("Встроенный соперник: внешний движок недоступен.");_native.queue_free();_native=null;return false
 return true
func _start_native(view:Dictionary,seat:int)->void:
 if not _ensure_native():_internal_ai(seat);return
 var tag:="%s:%d"%[record.id,record.revision]
 _native_wait={"tag":tag,"revision":record.revision,"seat":seat}
 var difficulty:=clampi(int(record.state.get("difficulty",2)),1,4)
 var budget:int=[100,250,650,1500][difficulty-1]
 if not _native.request(view,tag,budget) and not _native_wait.is_empty():_native_failure(tag,"cannot start")
func _native_answered(tag:String,action:Dictionary,_diagnostic:Dictionary)->void:
 if _native_wait.get("tag","")!=tag:return
 var req:=_native_wait;_native_wait={}
 if _closed or int(record.revision)!=int(req.revision):return
 if not _queue_action(action):_ai_retry=.15
func _native_failure(tag:String,_reason:String)->void:
 if _native_wait.get("tag","")!=tag:return
 var req:=_native_wait;_native_wait={};_native_failed=true
 if not _closed and focused and int(record.revision)==int(req.revision):
  notice.emit("Специализированный движок недоступен. Встроенный соперник продолжает.")
  _internal_ai(int(req.seat))
func set_focus(value:bool)->void:
 focused=value
 if not focused:_solution_auto=false
 if not focused and not _native_wait.is_empty():
  _native_wait={}
  if is_instance_valid(_native):_native.stop()
 if is_instance_valid(surface) and surface.has_method("set_focus"):surface.set_focus(value)
 if focused:commands_requested.emit(last_commands)
func pointer_press(px:Vector2)->bool:
 return focused and (not busy() or (pending.get("kind")=="apply" and pending.get("action",{}).get("type")=="tick")) and is_instance_valid(surface) and surface.has_method("pointer_press") and bool(surface.pointer_press(px))
func pointer_drag(px:Vector2,delta:Vector2)->bool:
 return focused and is_instance_valid(surface) and surface.has_method("pointer_drag") and bool(surface.pointer_drag(px,delta))
func pointer_release(px:Vector2,duration_ms:int)->bool:
 return focused and is_instance_valid(surface) and surface.has_method("pointer_release") and bool(surface.pointer_release(px,duration_ms))
func take_into_inventory()->bool:
 if busy() or record.is_empty() or not Store.move(store,instance_id,"inventory",""):return false
 changed.emit(instance_id);suspend();return true
func place(location:String,spot:String)->bool:
 if busy() or record.is_empty() or not Store.move(store,instance_id,location,spot):return false
 changed.emit(instance_id);suspend();return true
func suspend()->void:
 if _closed:return
 _closed=true
 _native_wait={}
 if is_instance_valid(_native):_native.stop();_native.queue_free();_native=null
 if not pending.is_empty() and is_instance_valid(broker):broker.invalidate();pending={}
 if is_instance_valid(surface):surface.queue_free();surface=null
 changed.emit(instance_id)
 closed.emit(instance_id)
func _exit_tree()->void:
 if not _closed:suspend()
