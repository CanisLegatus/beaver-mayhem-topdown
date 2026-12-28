extends RefCounted
const Watch=preload("res://scripts/jobs/guard_night.gd")

# Real rolled shift, no injected stage/index/timestamp. Choose a first arrival
# after the opening booth interactions; older saved quiet seeds still remain valid.
static func with_visit_after_opening(first_seed:int)->Dictionary:
 for seed_value in range(first_seed,first_seed+512):
  var night:=Watch.create(seed_value)
  if Watch.visit_count(night)>0 and night.raids[0][0]>=150 and Watch.visitor_style(night)=="rush":
   return night
 push_error("Could not find a nonempty night with enough time for setup")
 return {}

static func advance_to_first_alarm(table:Control,night:Dictionary)->bool:
 if night.is_empty() or night.finished or night.stage!="quiet" or night.index!=0:return false
 var starts:float=float(night.raids[0][0])
 if night.seconds>=starts:return false
 # Exercise the live table and its cues, not just GuardNight.tick or a fake alarm.
 var deadline:=starts+0.68
 while night.seconds<deadline:
  table.attention.state.energy=1.0 # do not advance sleep in a synchronized warning fixture
  table._process(minf(.1,deadline-float(night.seconds)))
 return night.stage=="approach" and night.index==0 and is_equal_approx(float(night.started),starts)

