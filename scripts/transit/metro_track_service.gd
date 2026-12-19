extends RefCounted
## One local cadence; another rail does not inspect this object's hold,
## dwell, boarding or pending departure. No network/scene nodes live here.
const DWELL:=14.0
const BETWEEN:=27.0
const TAIL:=6.0
const SLOT:=24.0
const EXPRESS_OFFSET:=4.0
const CLOSE_SECONDS:=.8
const MIX_GAP:=SLOT-DWELL-CLOSE_SECONDS-TAIL
var entries:Array[Dictionary]=[]
var current:Dictionary={}
var ordinal:=0
var revision:=0
var stage:=0 # 0 approaching, 1 dwell, 2 door closure, 3 tail leaving
var wait_left:=0.0
var dwell_left:=0.0
var tail:=0.0
var slide:=0.0
var departures:=0
var gap:=BETWEEN
var local_counter:=0
# A terminating consist clears the camera at +/-104 m. The single-track
# balloon is then reserved until the return service can enter a free berth.
var pocket:Dictionary={}
var return_in:=0.
const LOOP_TIME:=32.

func reserve_return(run:Dictionary)->void:
 assert(pocket.is_empty(),"Only one consist can occupy a reversal pocket")
 pocket=run.duplicate()
 pocket.alight_only=false
 pocket.arrival_reason=""
 pocket.reversed_run=true
 return_in=LOOP_TIME

func _offer_return()->void:
 current=pocket
 pocket={}
 revision+=1
 stage=0;slide=0.;tail=0.
 wait_left=maxf(8.,return_in)

func _after_tail(pocket_busy:bool)->void:
 # A local service always follows a foreign arrival on this same track.
 # A waiting return service may take only a free slot after that local.
 var can_insert:bool=not current.get("alight_only",false) and not current.get("reversed_run",false)
 if can_insert and not pocket.is_empty():
  _offer_return()
  return
 ordinal+=1
 stage=0
 _select()
 if pocket_busy and current.get("alight_only",false):
  # Do not dispatch a second foreign consist into an occupied reversing
  # pocket. The next regular home departure keeps this platform usable.
  if entries.size()>1:
   ordinal+=1
   _select()
  else:current={}
 if current.is_empty() and not pocket.is_empty():_offer_return()


func setup(service_rows:Array[Dictionary],number:int,initial_wait:float)->void:
 entries=service_rows
 gap=BETWEEN
 ordinal=number
 stage=0;wait_left=initial_wait;dwell_left=0.;tail=0.;slide=0.;departures=0
 _select()

func setup_mix(rows:Array[Dictionary],now:float)->void:
 # Same one railway: a local every 48s with the express halfway between.
 # Resolve the current phase when the scene opens; do not spawn a third car.
 var ordinal_at_open:=floori((now-EXPRESS_OFFSET)/SLOT)
 var elapsed:=fposmod(now-EXPRESS_OFFSET,SLOT)
 setup(rows,ordinal_at_open,0.)
 gap=MIX_GAP
 if elapsed<DWELL:
  stage=1;dwell_left=DWELL-elapsed;slide=clampf(elapsed*1.25,0.,1.)
 elif elapsed<DWELL+CLOSE_SECONDS:
  stage=2;slide=clampf((DWELL+CLOSE_SECONDS-elapsed)/CLOSE_SECONDS,0.,1.)
 elif elapsed<DWELL+CLOSE_SECONDS+TAIL:
  stage=3;tail=DWELL+CLOSE_SECONDS+TAIL-elapsed;wait_left=gap
 else:
  stage=0;ordinal+=1;_select();wait_left=SLOT-elapsed

func express_offer()->Dictionary:
 for i in entries.size():
  var row:=entries[posmod(ordinal+i,entries.size())]
  if row.row.get("service_class","")!="express":continue
  var seconds:=0.
  var remaining_cycle:=0.
  match stage:
   0:remaining_cycle=wait_left+DWELL+CLOSE_SECONDS+TAIL+gap
   1:remaining_cycle=dwell_left+CLOSE_SECONDS+TAIL+gap
   2:remaining_cycle=slide*CLOSE_SECONDS+TAIL+gap
   3:remaining_cycle=tail+gap
  if i>0:seconds=remaining_cycle+(i-1)*SLOT
  elif stage==0:seconds=wait_left
  elif stage>1:seconds=remaining_cycle+SLOT
  return {"terminal":row.terminal,"seconds":seconds}
 return {}

func _select()->void:
 revision+=1
 current={} if entries.is_empty() else entries[posmod(ordinal,entries.size())].duplicate()
 if current.has("operator_id"):
  local_counter+=1
  current.run_id="%s:%d:%d"%[current.line,get_instance_id(),local_counter]

func adopt_open(option:Dictionary,dwell:float,door_slide:float)->void:
 revision+=1
 for i in entries.size():
  if entries[i].line!=option.line:continue
  if entries[i].get("operator_id","")!=option.get("operator_id",""):continue
  if entries[i].get("alight_only",false)!=option.get("alight_only",false):continue
  ordinal-=posmod(ordinal-i,entries.size())
  break
 current=option;stage=1;wait_left=0.;tail=0.
 dwell_left=maxf(0.,dwell);slide=door_slide

func step(dt:float,hold:=false,pocket_busy:=false)->String:
 if not pocket.is_empty():return_in=maxf(0.,return_in-dt)
 if current.is_empty():
  if not pocket.is_empty():_offer_return()
  elif not pocket_busy and not entries.is_empty():_select();wait_left=gap
  else:return ""
 var cue:=""
 match stage:
  0:
   var old:=wait_left
   wait_left=maxf(0.,wait_left-dt)
   if old>12. and wait_left<=12.:cue="approach"
   # The derivative of offset() peaks at the midpoint of the incoming
   # smoothstep. Do not ring while the train is still accelerating.
   var brake_edge:=approach_window()*.5
   if old>brake_edge and wait_left<=brake_edge:cue="brake"
   if wait_left<=0.:
    stage=1;dwell_left=DWELL;cue="door_open"
  1:
   dwell_left=maxf(0.,dwell_left-dt)
   if dwell_left<=0. and not hold:stage=2;cue="door_close"
  2:
   if slide<=.001:
    stage=3;tail=TAIL;wait_left=gap;cue="departure";departures+=1
  3:
   tail=maxf(0.,tail-dt)
   if tail<=0.:
    _after_tail(pocket_busy)
 slide=move_toward(slide,1. if stage==1 else 0.,dt*1.25)
 return cue

func approach_window()->float:
 return 8. if current.get("reversed_run",false) else maxf(.01,minf(8.,gap))

func offset()->float:
 if stage==3:return -104.*pow((TAIL-tail)/TAIL,2.)
 if stage==0:return 104.*smoothstep(0.,approach_window(),wait_left)
 return 0.

func visible()->bool:return not current.is_empty() and (stage!=0 or wait_left<8.)
func real_wait()->float:return wait_left+tail if stage==3 else wait_left
