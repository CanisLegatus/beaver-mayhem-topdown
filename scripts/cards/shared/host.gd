extends Control
## Reusable host. Owner provides a durable campaign dictionary and optional
## in-game wallet callables. No direct references to guard scene or game mode.
const Session=preload("res://scripts/cards/shared/session.gd")
const Store=preload("res://scripts/cards/shared/store.gd")
const Stats=preload("res://scripts/cards/shared/stats.gd")
const Registry=preload("res://scripts/cards/shared/registry.gd")
const Deck=preload("res://scripts/cards/shared/deck.gd")
const Face=preload("res://scripts/cards/shared/card_face.gd")
const GamePanel=preload("res://scripts/cards/shared/session_panel.gd")
const Catalog=preload("res://scripts/cards/library/catalog.gd")
const Reader=preload("res://scripts/cards/library/reader.gd")
const Worker=preload("res://scripts/cards/shared/async_jobs.gd")
const FoolFish=preload("res://scripts/cards/shared/foolfish_runtime.gd")
signal closed
signal changed
signal legacy_durak_requested
signal legacy_freecell_requested
signal solo_win(game:String,variant:String,mode:String,session_id:int)
var store:Dictionary
var location:=""
var slot:=""
var table_kind:="solo"
var wallet:Array=[]
var legacy_freecell:=false
var legacy_durak:=false
# Guard opts in: closing the controls does not collect the physical solo deck.
var keep_spatial_on_close:=false
var session:RefCounted
var record:Dictionary={}
var catalog:Control
var panel:Control
var reader:Control
var broker:Node
var pending:Dictionary={}
var view_epoch:=0
var _return_page:=""
var _replay_origin:="random"
var _ai_delay:=0.
var _page:=""
var _confirm:Control
var _notice:Label
var fish:=FoolFish.new()
var fish_revision:=-1
var fish_seat:=-1
var fish_attempted:=-1
func setup(data:Dictionary,location_id:String,kind:String,wallet_calls:Array=[],use_legacy_freecell:=false,use_legacy_durak:=false)->void:
 store=data;location=location_id;table_kind=kind;slot=location+":"+kind;wallet=wallet_calls
 legacy_freecell=use_legacy_freecell;legacy_durak=use_legacy_durak
var _surface:Node3D
var _book_anchor:Node3D
var _camera:Camera3D
var _book_extent:=Vector2.ONE
var _physical_book:Node3D
var _book_take:Callable
var _book_owned:Callable
var _read_progress:Callable
var _write_progress:Callable
const BOOK_TAP_SLOP:=16.
const BOOK_SWIPE:=64.
const BOOK_HOLD_MS:=600
var _book_press_active:=false
var _book_press_hit:=false
var _book_press_lower:=false
var _book_press_inspect:=false
var _book_travel:=0.
var _book_delta:=Vector2.ZERO
var _book_drag_sent:=false
func set_book_take(callback:Callable,owned:Callable=Callable(),read_progress:Callable=Callable(),write_progress:Callable=Callable())->void:
 _book_take=callback;_book_owned=owned;_read_progress=read_progress;_write_progress=write_progress
 _refresh_book_progress()
func _refresh_book_progress()->void:
 if _read_progress.is_valid():
  var canonical:Variant=_read_progress.call()
  if canonical is Dictionary:store.reading=canonical
func _save_book_progress()->void:
 if _write_progress.is_valid():_write_progress.call(store.reading)
 changed.emit()
func _book_active()->bool:
 return _page=="book" and is_instance_valid(_physical_book) and is_visible_in_tree()
func spatial_book_press(viewport_px:Vector2)->bool:
 if not _book_active():return false
 _book_press_active=true
 var region:String=_physical_book.book_hit(viewport_px)
 _book_press_hit=region!="outside"
 _book_press_lower=region!="body"
 _book_press_inspect=bool(_physical_book.is_inspecting())
 _book_delta=Vector2.ZERO;_book_travel=0.;_book_drag_sent=false
 # Outside taps do nothing; outside down-swipes are deliberate put-away.
 return true
func spatial_book_drag(delta:Vector2)->bool:
 if not _book_active() or not _book_press_active:return false
 _book_travel+=delta.length();_book_delta+=delta
 if _book_press_inspect and _book_press_hit and _book_travel>=BOOK_TAP_SLOP:
  # Lower-edge down-swipe belongs to the dismiss gesture; the center of the
  # closed cover always supports unconstrained pitch/yaw orbit.
  if _book_press_lower and _book_delta.y>absf(_book_delta.x)*1.5:return true
  _physical_book.inspect_drag(delta if _book_drag_sent else _book_delta)
  _book_drag_sent=true
 return true
func spatial_book_cancel()->void:
 _book_press_active=false
 if _book_active() and _book_drag_sent and _physical_book.has_method("inspect_release"):_physical_book.inspect_release()
 _book_drag_sent=false
func spatial_book_release(total:Vector2=Vector2.ZERO,duration_ms:int=0,viewport_px:Vector2=Vector2(-1,-1))->bool:
 if not _book_active() or not _book_press_active:return false
 var hit:=_book_press_hit;var lower:=_book_press_lower;var was_inspecting:=_book_press_inspect
 var travelled:=maxf(_book_travel,total.length());_book_press_active=false
 if _book_drag_sent and _physical_book.has_method("inspect_release"):_physical_book.inspect_release()
 if _physical_book.is_transitioning():return true
 var down:=total.y>BOOK_SWIPE and total.y>absf(total.x)*1.5
 if down and lower:
  if was_inspecting:_return_book()
  else:_physical_book.close_to_inspection()
  return true
 if travelled>=BOOK_TAP_SLOP:
  if not was_inspecting and hit and absf(total.x)>BOOK_SWIPE and absf(total.x)>absf(total.y)*1.45:_physical_book.swipe_book(total)
  return true
 if not hit or not _physical_book.hit_book(viewport_px):return true
 if was_inspecting and duration_ms>=BOOK_HOLD_MS:
  var id:String=_physical_book.book_id
  if _book_take.is_valid() and not (_book_owned.is_valid() and bool(_book_owned.call(id))) and bool(_book_take.call(id)):
   changed.emit();_return_book()
  return true
 _physical_book.choose_screen(viewport_px)
 return true
func _unhandled_key_input(event:InputEvent)->void:
 if not _book_active() or not event is InputEventKey or not event.pressed or event.echo:return
 if _physical_book.is_transitioning():return
 match event.keycode:
  KEY_ESCAPE,KEY_DOWN:
   if _physical_book.is_inspecting():_return_book()
   else:_physical_book.close_to_inspection()
  KEY_ENTER,KEY_KP_ENTER:
   if _physical_book.is_inspecting():_physical_book.open_from_inspection()
   else:return
  KEY_LEFT:
   if _physical_book.is_inspecting():return
   _physical_book.prev_page()
  KEY_RIGHT:
   if _physical_book.is_inspecting():return
   _physical_book.next_page()
  _:return
 get_viewport().set_input_as_handled()
func open_owned_book(id:String)->void:
 _show_book(id,"game" if _page=="game" else "catalog")

var _looking_at_table:=true
func set_spatial_look(looking_at_table:bool)->void:
 _looking_at_table=looking_at_table
 if _page=="game" and is_instance_valid(_surface) and is_instance_valid(panel):panel.spatial_look(looking_at_table)
func attach_spatial(surface:Node3D,book_anchor:Node3D,camera:Camera3D,extent:Vector2,book_extent:Vector2)->void:
 _surface=surface;_book_anchor=book_anchor;_camera=camera;_book_extent=book_extent
 if is_instance_valid(_surface):_surface.setup(extent,camera);_surface.clear();_surface.hide()
func spatial_click(viewport_px:Vector2)->bool:
 if not is_visible_in_tree():return false
 if _page=="book" and is_instance_valid(_physical_book):return bool(_physical_book.choose_screen(viewport_px))
 if _page=="game" and _looking_at_table and is_instance_valid(_surface) and is_instance_valid(panel) and session!=null and session.playing() and session._human_turn() and not panel._busy:
  return bool(_surface.choose_screen(viewport_px))
 return false
func _physical_cleanup()->void:
 if is_instance_valid(_surface):_surface.clear();_surface.hide()
 if is_instance_valid(_physical_book):
  if _physical_book.get_parent()!=null:_physical_book.get_parent().remove_child(_physical_book)
  _physical_book.queue_free()
 _physical_book=null;_book_press_active=false
func _spatial_dock()->void:
 if _page=="game" and is_instance_valid(_surface) and is_instance_valid(panel):
  panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
  panel.spatial_look(_looking_at_table)
func _ready()->void:
 resized.connect(_spatial_dock)
 mouse_filter=Control.MOUSE_FILTER_STOP
 var rt:=get_tree().root
 broker=rt.get_node_or_null("BeaverCardWorker")
 if broker==null:broker=Worker.new();broker.name="BeaverCardWorker";rt.add_child.call_deferred(broker)
 broker.completed.connect(_worker_completed)
 set_process(true)
 if table_kind=="library":_show_catalog();return
 record=store.slots.get(slot,{})
 if not record.is_empty():
  session=Session.new()
  if not session.restore(record.get("session")):
   # Never overwrite a saved game or an escrow when restore fails.
   _show_error("Не удалось восстановить партию. Сохранение не изменено.");return
  record.session=session.data
  _show_session(false);return
 _show_catalog()
func _clear_children()->void:
 _physical_cleanup();mouse_filter=Control.MOUSE_FILTER_STOP
 for child:Node in get_children():remove_child(child);child.queue_free()
 catalog=null;panel=null;reader=null;_confirm=null;_notice=null
func _show_error(message:String)->void:
 _clear_children();_page="error"
 var box:=VBoxContainer.new();box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);add_child(box)
 var label:=Label.new();label.text=message;label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;box.add_child(label)
 var back:=Button.new();back.text="Вернуться";back.pressed.connect(_close);box.add_child(back)
func _show_catalog()->void:
 _clear_children();_page="catalog"
 _refresh_book_progress()
 var rows:Array=[]
 for row:Dictionary in Registry.descriptors():
  var one:bool=row.get("players",1) is int and int(row.get("players",1))==1
  if table_kind=="library" or (one and table_kind=="solo") or (not one and table_kind=="multi"):rows.append(row)
 if legacy_freecell and table_kind=="solo":
  rows.push_front({"id":"guard_freecell","title":"Солитер сторожки","variants":[{"id":"original","title":"Три сложности и премия"}],"players":1,"deck_sizes":[52],"description":"Прежний физический рабочий стол, сертифицированные расклады и заработок.","difficulty":3,"minutes":14,"luck":1,"modes":["random"],"book_id":"freecell"})
 if legacy_durak and table_kind=="multi":
  rows.push_front({"id":"zhuchka_durak","title":"Дурак с Жучкой","variants":[{"id":"original","title":"Подкидной, FoolFish"}],"players":2,"deck_sizes":[36],"description":"Прежний физический стол, ставки и характер Жучки.","difficulty":3,"minutes":12,"luck":3,"modes":["random"],"book_id":"durak"})
 catalog=Catalog.new();add_child(catalog);catalog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 catalog.setup(rows,store.reading,table_kind=="library")
 catalog.close_requested.connect(_close)
 catalog.book_requested.connect(func(id:String):_show_book({"guard_freecell":"freecell","zhuchka_durak":"durak"}.get(id,id),"catalog"))
 catalog.chosen.connect(_select)
func _select(game:String,variant:String,mode:String)->void:
 if table_kind=="library":_show_book(game,"catalog");return
 if game=="guard_freecell":legacy_freecell_requested.emit();return
 if game=="zhuchka_durak":legacy_durak_requested.emit();return
 var number:=int(catalog.get("deal_number")) if bool(catalog.get("use_deal_number")) else randi_range(0,2147483647)
 _replay_origin=String(catalog.get("replay_origin")) if mode=="replay" else "random"
 if game in ["holdem","five_card_draw"] and wallet.size()==2:
  _show_buyin(game,variant,mode,number);return
 _start_async(game,variant,mode,number,0)
func _show_buyin(game:String,variant:String,mode:String,number:int)->void:
 _clear_children();_page="buyin"
 var box:=VBoxContainer.new();box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);add_child(box)
 var label:=Label.new();label.text="Покер · взнос $20 из игрового кошелька.\nВся оставшаяся сумма по завершении раздачи возвращается в кошелёк.";label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;box.add_child(label)
 var balance:int=int(wallet[0].call())
 _notice=Label.new();_notice.text="В кошельке $%d"%balance;box.add_child(_notice)
 var play:=Button.new();play.text="Внести $20 и начать";play.disabled=balance<20;box.add_child(play)
 play.pressed.connect(func():_start_async(game,variant,mode,number,20))
 var back:=Button.new();back.text="Назад";back.pressed.connect(_show_catalog);box.add_child(back)
func _start_async(game:String,variant:String,mode:String,number:int,buyin:int)->void:
 if broker.busy():_show_error("Предыдущий расчёт ещё завершается. Вернитесь за стол через секунду.");return
 var p:=Registry.provider_for(game)
 if p==null:_show_error("Не удалось загрузить правила.");return
 var options:Dictionary={"mode":mode,"human_seat":0,"host_undo":true}
 if mode=="replay":options.original_mode=_replay_origin
 if mode=="daily":options.date=Deck.today_utc();number=Deck.daily_seed(game,variant,options.date)
 if game in ["holdem","five_card_draw"]:
  var stack:=buyin if buyin>0 else 20
  options.merge({"players":4,"chips":[stack,stack,stack,stack],"big_blind":2,"ante":2,"profiles":["novice","calculating","cautious","aggressive"]},true)
 elif game in ["durak","transfer_durak"]:options.players=2
 var ticket:int=broker.launch(p,"new_game",[game,variant,number,options],"create")
 if ticket<0:_show_error("Не удалось начать расчёт партии.");return
 pending={"ticket":ticket,"kind":"create","game":game,"variant":variant,"seed":number,"options":options,"buyin":buyin,"provider":p,"epoch":view_epoch}
 _clear_children();_page="working"
 var msg:=Label.new();msg.text="Готовим расклад…";msg.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;msg.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;add_child(msg);msg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
func _worker_completed(ticket:int,kind:String,result:Variant)->void:
 if pending.is_empty() or ticket!=int(pending.get("ticket",-1)) or pending.epoch!=view_epoch:return
 var req:=pending;pending={}
 match kind:
  "create":
   var created:=Session.new()
   var id:=int(store.statistics.next_id)
   if not created.adopt(req.game,req.variant,req.seed,req.options,id,result,req.provider):_show_error(created.failure);return
   var buyin:int=req.buyin
   if buyin>0 and (wallet.size()!=2 or not bool(wallet[1].call(-buyin))):_show_error("Взнос не принят. Кошелёк не изменён.");return
   Stats.allocate(store.statistics);session=created
   record={"session":session.data,"escrow":buyin,"settled":false};store.slots[slot]=record;changed.emit();_show_session(true)
  "ai":
   if session!=null and session.apply_worker(result if result is Dictionary else {},req.revision,req.seat):_commit()
   else:
    if is_instance_valid(panel):panel.set_busy(false,"Соперник не нашёл допустимого действия. Партия сохранена.")
    _ai_delay=2.
  "hint":
   if is_instance_valid(panel) and session!=null and req.revision==session.data.revision:
    panel.set_busy(false,"Подсказка: "+String(result.get("label","нет подтверждённого хода") if result is Dictionary else "нет подтверждённого хода"))
  "deadlock":
   if is_instance_valid(panel) and session!=null and req.revision==session.data.revision:panel.set_busy(false,"Проверка тупика: "+str(result))
  "auto":
   if session!=null and req.revision==session.data.revision and result is Array:
    # Apply one bounded verified action at a time; update UI asynchronously.
    _auto_queue=result.duplicate(true)
    if is_instance_valid(panel):panel.set_busy(false)
var _auto_queue:Array=[]
func _show_session(deal:bool)->void:
 _clear_children();_page="game"
 panel=GamePanel.new()
 if is_instance_valid(_surface):
  mouse_filter=Control.MOUSE_FILTER_IGNORE;_surface.show();panel.attach_spatial(_surface)
 add_child(panel)
 if is_instance_valid(_surface):
  _spatial_dock()
 else:panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 panel.close_requested.connect(_close)
 panel.book_requested.connect(func(id:String):_show_book(id,"game"))
 panel.action_requested.connect(func(a:Dictionary):
  if session.apply_human(a):_commit()
  else:panel.notice(session.failure))
 panel.undo_requested.connect(func():if session.undo():_commit())
 panel.hint_requested.connect(_hint)
 panel.auto_requested.connect(_auto)
 panel.deadlock_requested.connect(_deadlock)
 panel.finish_requested.connect(_finish)
 _paint(deal)
func _paint(deal:=false)->void:
 if not is_instance_valid(panel) or session==null:return
 var v:Dictionary=session.observe(int(session.data.human_seat));v.seat=int(session.data.human_seat)
 if location=="guard" and table_kind=="multi":
  for z:Dictionary in v.get("zones",[]):
   if z.get("seat",-1)==1:z.label="Жучка · "+String(z.get("label",""))
 panel.set_busy(false)
 var descriptor:Dictionary=session.desc.duplicate(true);descriptor.players=session.player_count()
 panel.update_view(v,descriptor,not session.data.history.is_empty(),deal,session.provider.has_method("suggest"),session.provider.has_method("auto_complete"),session.provider.has_method("deadlock"))
 if not session.playing():panel.notice("Партия завершена. "+String(v.get("message","")))
func _commit()->void:
 record.session=session.data;store.slots[slot]=record;_paint()
 if not session.playing():
  if not _settle_result():changed.emit()
 else:changed.emit()
func _settle_result()->bool:
 if record.get("settled",false):return true
 var state:Dictionary=session.data.state
 var escrow:=int(record.get("escrow",0))
 if escrow>0:
  if wallet.size()!=2 or not state.get("stack") is Array or state.stack.is_empty():return false
  var amount:int=state.stack[int(session.data.human_seat)]
  if amount<0 or not bool(wallet[1].call(amount)):return false
 record.settled=true
 if session.player_count()==1 and state.status=="won" and session.data.mode not in ["replay"]:solo_win.emit(session.data.game,session.data.variant,session.data.mode,session.data.id)
 session.finish_once(store.statistics);record.session=session.data;store.slots[slot]=record;changed.emit();return true
func _finish()->void:
 if session==null or session.playing():return
 if not _settle_result():panel.notice("Расчёт пока недоступен. Партия сохранена.");return
 store.slots.erase(slot);changed.emit();session=null;record={};_show_catalog()
func _hint()->void:
 if broker.busy() or session==null or not session.playing():return
 var ticket:int=broker.launch(session.provider,"suggest",[session.data.state.duplicate(true),int(session.data.human_seat)],"hint")
 if ticket<0:return
 pending={"ticket":ticket,"kind":"hint","epoch":view_epoch,"revision":session.data.revision};panel.set_busy(true,"Ищем допустимый ход…")
func _deadlock()->void:
 if broker.busy() or session==null or not session.playing():return
 var ticket:int=broker.launch(session.provider,"deadlock",[session.data.state.duplicate(true),128],"deadlock")
 if ticket<0:return
 pending={"ticket":ticket,"kind":"deadlock","epoch":view_epoch,"revision":session.data.revision};panel.set_busy(true,"Проверяем достижимые позиции…")
func _auto()->void:
 if broker.busy() or session==null or not session.playing():return
 var ticket:int=broker.launch(session.provider,"auto_complete",[session.data.state.duplicate(true)],"auto")
 if ticket<0:return
 pending={"ticket":ticket,"kind":"auto","epoch":view_epoch,"revision":session.data.revision};panel.set_busy(true,"Проверяем завершение…")
func _process(dt:float)->void:
 if _page!="game" or session==null or not is_visible_in_tree() or not session.playing():return
 if is_instance_valid(_surface) and not _looking_at_table:return
 session.advance_visible(dt)
 if not _auto_queue.is_empty() and not broker.busy():
  _ai_delay=maxf(0.,_ai_delay-dt)
  if _ai_delay==0.:
   if session.apply_human(_auto_queue.pop_front()):_commit();_ai_delay=.11
   else:_auto_queue.clear();panel.notice("Автозавершение остановлено: ход требует решения.")
  return
 if fish.busy():
  var advised:Dictionary=fish.poll(dt)
  if not advised.ready:return
  if not advised.action.is_empty() and session.apply_worker(advised.action,fish_revision,fish_seat):_commit();return
  # Native unavailable or no legal answer: use the same fair observation AI.
  if is_instance_valid(panel):panel.set_busy(false)
 if session._human_turn() or not pending.is_empty() or broker.busy():return
 _ai_delay=maxf(0.,_ai_delay-dt)
 if _ai_delay>0.:return
 var seat:int=session.active_seat()
 var observation:Dictionary=session.observe(seat)
 if not session.provider.has_method("ai_action") or observation.is_empty():panel.notice("Соперник недоступен; партия сохранена.");_ai_delay=2.;return
 # Independent public deterministic seed: never send the deal seed/secret
 # ordering to an opponent, since they could reconstruct every hand.
 if session.data.game=="durak" and fish_attempted!=int(session.data.revision):
  fish_attempted=int(session.data.revision)
  if fish.begin(observation):
   fish_revision=int(session.data.revision);fish_seat=seat;panel.set_busy(true,"Ход соперника…");return
 var public_seed:=hash([session.data.id,session.data.revision,seat,"beaver-ai-action"])
 var ticket:int=broker.launch(session.provider,"ai_action",[observation,public_seed],"ai")
 if ticket<0:return
 pending={"ticket":ticket,"kind":"ai","epoch":view_epoch,"revision":session.data.revision,"seat":seat};_ai_delay=.28;panel.set_busy(true,"Ход соперника…")
func _show_book(id:String,return_page:String)->void:
 _invalidate_pending();_save();_return_page=return_page
 _clear_children();_page="book"
 _refresh_book_progress()
 if is_instance_valid(_book_anchor) or is_instance_valid(_surface):
  _show_spatial_book(id);return
 reader=Reader.new();reader.setup(store.reading,Face.make);add_child(reader);reader.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 reader.progress_changed.connect(func(p:Dictionary):store.reading=p;_save_book_progress())
 reader.close_requested.connect(func():
  if _return_page=="game":_show_session(false)
  else:_show_catalog())
 if not reader.open(id):_show_error("Книга не найдена.")
func _return_book()->void:
 if _return_page=="game":_show_session(false)
 else:_show_catalog()
func _show_spatial_book(id:String)->void:
 if not is_instance_valid(_book_anchor) or not is_instance_valid(_camera):_show_error("Книга недоступна на этом столе.");return
 var file:="res://scripts/cards/spatial/book_3d.gd"
 if not ResourceLoader.exists(file):_show_error("Физическая книга не найдена.");return
 _physical_book=load(file).new()
 _book_anchor.add_child(_physical_book)
 if not bool(_physical_book.setup(id,store.reading,_camera,_book_extent)):_show_error("Книга не найдена.");return
 mouse_filter=Control.MOUSE_FILTER_IGNORE
 _physical_book.changed.connect(_save_book_progress)
 _save_book_progress()
 _physical_book.begin_inspection()
func _save()->void:
 if session!=null and not record.is_empty():record.session=session.data;store.slots[slot]=record;changed.emit()
func _invalidate_pending()->void:
 view_epoch+=1;_auto_queue.clear();fish.cancel()
 if not pending.is_empty():broker.invalidate();pending={}
func suspend(keep_spatial:=false)->void:
 _invalidate_pending();_save()
 # Detach our reference before cleanup/exit so the world owns the parked deck.
 if keep_spatial:_surface=null
 _physical_cleanup()
func _close()->void:
 suspend(keep_spatial_on_close and _page=="game" and session!=null);closed.emit()
func _exit_tree()->void:
 _physical_cleanup()
 if is_instance_valid(broker) and not pending.is_empty():_invalidate_pending()
 if session!=null and not record.is_empty():_save()
