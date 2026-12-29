extends Node
## Single outstanding low-priority worker. No stateful Node or live game
## dictionary enters the worker: only a duplicated sanitized observation.
## Own one at the game/session host level so closing a modal does not join it.
signal completed(ticket:int,kind:String,result:Variant)
var task_id:=-1
var ticket:=0
var request_kind:=""
var box:Array=[]
var mutex:=Mutex.new()
var invalidated:=false
func _ready()->void:set_process(busy())
func busy()->bool:return task_id>=0
func launch(provider:Script,method:String,args:Array,kind:String)->int:
 if busy() or provider==null or not provider.has_method(method):return -1
 ticket+=1;request_kind=kind;invalidated=false
 var guard:=mutex
 var result_box:Array=[]
 box=result_box
 var copied:=args.duplicate(true)
 var call:=func():
  var result:Variant=provider.callv(method,copied)
  guard.lock();result_box.append(result);guard.unlock()
 task_id=WorkerThreadPool.add_task(call,false,"BeaverCards:"+kind)
 set_process(true);return ticket
func invalidate()->void:invalidated=true
func _process(_dt:float)->void:
 if task_id<0 or not WorkerThreadPool.is_task_completed(task_id):return
 WorkerThreadPool.wait_for_task_completion(task_id)
 task_id=-1;set_process(false)
 mutex.lock();var result:Variant=box[0] if not box.is_empty() else null;box=[];mutex.unlock()
 if not invalidated:completed.emit(ticket,request_kind,result)
func _exit_tree()->void:
 # This broker lives under SceneTree.root, not inside a card modal or job.
 # Only final game teardown joins the bounded worker; closing any UI never does.
 if task_id>=0:
  WorkerThreadPool.wait_for_task_completion(task_id)
  task_id=-1
