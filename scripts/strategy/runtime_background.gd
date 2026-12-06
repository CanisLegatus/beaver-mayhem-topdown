extends RefCounted

# These are soft budgets: a single unit already in progress may finish,
# but nothing else starts once its lane or the shared slice is out of time.
var next_lane=0
var now:Callable=Time.get_ticks_usec

func pump(lanes:Array[Callable],limits:Array,deadline:int):
 var first=next_lane
 var serviced=0
 while serviced<lanes.size():
  var started:int=now.call()
  if started>=deadline:break
  var lane=(first+serviced)%lanes.size()
  lanes[lane].call(mini(deadline,started+limits[lane]))
  serviced+=1
 # If the budget runs out, resume with the skipped queue; if everything
 # fit, still rotate the first queue to avoid a fixed priority every frame.
 if serviced>0:
  next_lane=(first+(1 if serviced==lanes.size() else serviced))%lanes.size()
