extends RefCounted

class Task extends RefCounted:
 var id=-1
 var result
 var elapsed_us=0
 var thread_id:int

 func run(work:Callable):
  thread_id=OS.get_thread_caller_id()
  var started=Time.get_ticks_usec()
  result=work.call()
  elapsed_us=Time.get_ticks_usec()-started

var tasks={}
var completed=0
var peak_active=0
var max_worker_us=0
var worker_ids={}

func submit(key,work:Callable,priority=false):
 var task=Task.new()
 task.id=WorkerThreadPool.add_task(task.run.bind(work),priority)
 tasks[key]=task
 peak_active=maxi(peak_active,tasks.size())

func ready(key)->bool:
 return tasks.has(key) and WorkerThreadPool.is_task_completed(tasks[key].id)

func take(key):
 # Only called after ready(). Joining also releases the engine's task handle.
 var task=tasks[key]
 WorkerThreadPool.wait_for_task_completion(task.id)
 tasks.erase(key)
 completed+=1
 worker_ids[task.thread_id]=true
 max_worker_us=maxi(max_worker_us,task.elapsed_us)
 return task.result

func drain():
 # World teardown owns all outstanding handles, including superseded work.
 for task in tasks.values():
  WorkerThreadPool.wait_for_task_completion(task.id)
 tasks.clear()

func stats()->Dictionary:
 return {"jobs":completed,"peak_in_flight":peak_active,"worker_threads":worker_ids.size(),"max_job_us":max_worker_us}
