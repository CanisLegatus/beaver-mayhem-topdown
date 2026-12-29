extends RefCounted
## All heavy provider calls operate on copies inside the existing shared
## WorkerThreadPool broker. No Node or mutable world state enters the task.
const Store=preload("res://scripts/intellectual/shared/store.gd")
const Values=preload("res://scripts/intellectual/shared/value_guard.gd")
static func _result(p:Script,state:Dictionary,seat:int=0)->Dictionary:
 if not Store.valid_state(state) or not p.validate(state):return {"ok":false,"error":"Некорректное состояние игры."}
 var view:Variant=p.view_validated(state,seat) if p.has_method("view_validated") else p.view(state,seat)
 if not view is Dictionary or not Values.valid(view):return {"ok":false,"error":"Некорректное представление игры."}
 return {"ok":true,"state":state,"view":view}
static func create(p:Script,game:String,variant:String,seed:int,options:Dictionary)->Dictionary:
 var s:Variant=p.new_game(game,variant,seed,options)
 return _result(p,s,int(options.get("human_seat",0))) if s is Dictionary else {"ok":false,"error":"Игра не создала состояние."}
static func resume(p:Script,state:Dictionary,seat:int)->Dictionary:return _result(p,state,seat)
static func apply(p:Script,state:Dictionary,action:Dictionary,seat:int)->Dictionary:
 if not Store.valid_state(state) or not Values.valid(action):return {"ok":false,"error":"Недопустимый формат действия."}
 var r:Variant=p.apply_action(state,action)
 if not r is Dictionary or not bool(r.get("ok",false)) or not r.get("state") is Dictionary:
  return {"ok":false,"error":String(r.get("error","Недопустимое действие.")) if r is Dictionary else "Недопустимое действие."}
 return _result(p,r.state,seat)
static func decide(p:Script,observation:Dictionary,seed:int)->Dictionary:
 if not p.has_method("ai_action") or not Values.valid(observation):return {}
 var a:Variant=p.ai_action(observation,seed)
 return a if a is Dictionary and Values.valid(a) else {}
static func ai_observation(p:Script,state:Dictionary,seat:int)->Dictionary:
 if not Store.valid_state(state):return {}
 var observation:Variant=p.view(state,seat)
 return observation if observation is Dictionary and Values.valid(observation) else {}
static func decide_for(p:Script,state:Dictionary,seat:int,seed:int)->Dictionary:
 return decide(p,ai_observation(p,state,seat),seed)
static func hint(p:Script,state:Dictionary,seat:int)->Variant:
 if not p.has_method("suggest") or not Store.valid_state(state):return {}
 var result:Variant=p.suggest(state,seat)
 return result if Values.valid(result) else {}

static func solution(p:Script,state:Dictionary,seat:int)->Dictionary:
 if not p.has_method("solution") or not Store.valid_state(state):return {"status":"unknown","path":[],"optimal":false}
 var result:Variant=p.solution(state,seat)
 if not result is Dictionary or not Values.valid(result) or not result.get("path",[]) is Array or result.path.size()>4096:return {"status":"unknown","path":[],"optimal":false}
 return result
