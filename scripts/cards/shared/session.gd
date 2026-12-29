extends RefCounted
## Host-owned session. Keep it in campaign/shift data; UI and scene changes
## only unmount the presentation, never reset the party or advance its time.
const Deck=preload("res://scripts/cards/shared/deck.gd")
const Registry=preload("res://scripts/cards/shared/registry.gd")
const Values=preload("res://scripts/cards/shared/value_guard.gd")
const Stats=preload("res://scripts/cards/shared/stats.gd")
const MAX_HISTORY:=48
const MAX_SNAPSHOT_BYTES:=2*1024*1024
var data:Dictionary={}
var provider:Script
var desc:Dictionary={}
var failure:String=""

func start(game:String,variant:String,seed_value:int,options:Dictionary,session_id:int,override:Script=null)->bool:
 var use:=override if override!=null else Registry.provider_for(game)
 if use==null:return _fail("Игра недоступна.")
 var row:=Registry.descriptor(game,use)
 if row.is_empty():return _fail("Неизвестная игра.")
 var mode:=String(options.get("mode","random"))
 if mode not in ["random","daily","solvable","replay"]:return _fail("Неизвестный режим.")
 if session_id<1:return _fail("Неизвестный номер партии.")
 var chosen:=options.duplicate(true)
 if mode=="daily":seed_value=Deck.daily_seed(game,variant,String(chosen.get("date",Deck.today_utc())))
 var made:Variant=use.call("new_game",game,variant,seed_value,chosen)
 return adopt(game,variant,seed_value,chosen,session_id,made,use)

func adopt(game:String,variant:String,seed_value:int,options:Dictionary,session_id:int,made:Variant,use:Script)->bool:
 var row:=Registry.descriptor(game,use)
 var mode:=String(options.get("mode","random"))
 if use==null or row.is_empty() or session_id<1 or mode not in ["random","daily","solvable","replay"] or not _valid_state(use,made,game,variant):return _fail("Правила не создали допустимую партию.")
 provider=use;desc=row
 data={"version":1,"id":session_id,"game":game,"variant":variant,"mode":mode,"seed":seed_value,"options":options.duplicate(true),"state":made,"history":[],"moves":0,"elapsed":0.,"revision":0,"human_seat":int(options.get("human_seat",0)),"recorded":false}
 failure="";return true

func _valid_state(use:Script,state:Variant,game:String,variant:String)->bool:
 return state is Dictionary and Values.valid(state) and state.get("game")==game and state.get("variant")==variant and state.get("status") in ["playing","won","lost","finished"] and state.get("turn") is int and bool(use.call("validate",state))

func _fail(message:String)->bool:
 failure=message;return false

func snapshot()->Dictionary:
 return data.duplicate(true)

func restore(saved:Variant,override:Script=null)->bool:
 if not saved is Dictionary or not Values.valid(saved) or var_to_bytes(saved).size()>MAX_SNAPSHOT_BYTES:return _fail("Повреждённое сохранение.")
 if saved.get("version")!=1 or not saved.get("game") is String or not saved.get("variant") is String or not saved.get("id") is int or saved.id<1 or not saved.get("seed") is int or saved.get("mode") not in ["random","daily","solvable","replay"]:return _fail("Неизвестный формат партии.")
 if not saved.get("options") is Dictionary or not saved.get("history") is Array or saved.history.size()>MAX_HISTORY or not saved.get("moves") is int or saved.moves<0 or not saved.get("revision") is int or saved.revision<0 or not saved.get("elapsed") is float or saved.elapsed<0. or not saved.get("human_seat") is int or not saved.get("recorded") is bool:return _fail("Повреждённое состояние партии.")
 var use:=override if override!=null else Registry.provider_for(saved.game)
 if use==null or not _valid_state(use,saved.get("state"),saved.game,saved.variant):return _fail("Правила не принимают сохранение.")
 var row:=Registry.descriptor(saved.game,use)
 if row.is_empty():return _fail("Неизвестная игра.")
 var players:=_players_for(row,saved.state)
 if saved.human_seat<0 or saved.human_seat>=players or (players>1 and not saved.history.is_empty()):return _fail("Неверный участник/история.")
 for old in saved.history:
  if not old is Dictionary or not old.get("moves") is int or old.moves<0 or not _valid_state(use,old.get("state"),saved.game,saved.variant):return _fail("Повреждённая история ходов.")
 provider=use;desc=row;data=saved.duplicate(true);failure="";return true

static func _players_for(row:Dictionary,state:Dictionary)->int:
 var advertised:Variant=row.get("players",1)
 if state.get("n") is int:return state.n
 if advertised is int:return advertised
 if state.get("hands") is Array:return state.hands.size()
 return 2
func player_count()->int:return _players_for(desc,data.get("state",{}))
func playing()->bool:return not data.is_empty() and data.state.status=="playing"
func active_seat()->int:return int(data.state.get("turn",-1)) if not data.is_empty() else -1
func observe(seat:int)->Dictionary:
 if provider==null or data.is_empty():return {}
 var view:Variant=provider.call("view",data.state,seat)
 if not view is Dictionary or not Values.valid(view):return {}
 return view.duplicate(true)

func _human_turn()->bool:
 if data.is_empty():return false
 var current:=active_seat()
 if current==int(data.human_seat):return true
 # Bridge's declarer may control the public dummy; provider exposes this
 # explicitly, not by inspecting its hidden state here.
 var view:=observe(int(data.human_seat))
 return current in view.get("controlled_seats",[])

func apply_human(action:Dictionary)->bool:
 if not _human_turn():return _fail("Сейчас ход другого участника.")
 return _apply(action)

func apply_worker(action:Dictionary,revision:int,seat:int)->bool:
 if revision!=int(data.get("revision",-1)) or seat!=active_seat() or _human_turn():return _fail("Ход уже неактуален.")
 return _apply(action)

func _apply(action:Dictionary)->bool:
 if not playing() or not Values.valid(action):return _fail("Недопустимый ход.")
 var previous:Dictionary=data.state
 # Copy before delegation so a buggy module can't mutate a rejected action.
 var result:Variant=provider.call("apply_action",previous.duplicate(true),action.duplicate(true))
 if not result is Dictionary or not result.get("ok",false):return _fail(String(result.get("error","Недопустимый ход.")) if result is Dictionary else "Недопустимый ход.")
 var next:Variant=result.get("state")
 if not _valid_state(provider,next,data.game,data.variant):return _fail("Правила вернули недопустимое состояние.")
 if player_count()==1:
  data.history.append({"state":previous,"moves":data.moves})
  while data.history.size()>MAX_HISTORY:data.history.pop_front()
 data.state=next;data.moves+=1;data.revision+=1;failure=""
 # Avoid retaining excessive history for very large double-deck states.
 while not data.history.is_empty() and var_to_bytes(data).size()>MAX_SNAPSHOT_BYTES:data.history.pop_front()
 return true

func undo()->bool:
 # Never undo after declaring the result or after learning hidden cards from
 # AI play. Solitaire may undo legally, timer is not rewound.
 if not playing() or data.recorded or data.history.is_empty() or player_count()!=1:return false
 var old:Dictionary=data.history.pop_back()
 data.state=old.state;data.moves=old.moves;data.revision+=1;return true

func advance_visible(dt:float)->void:
 if playing() and is_finite(dt) and dt>0.:data.elapsed+=dt

func finish_once(store:Dictionary)->bool:
 return Stats.note_finished(store,data)
