extends SceneTree
# Exercise the exact quarry staging callbacks before first interaction.
# A headless run validates real mounted nodes and shader state, not GPU timing.
const Lab=preload("res://scripts/jobs/mining/lab.gd")
const Ops=preload("res://scripts/jobs/mining/field_ops.gd")
const Weather=preload("res://scripts/jobs/guard_weather.gd")
const Machine=preload("res://scripts/jobs/mining/excavator.gd")
var checks:=0
var failures:=0
func _initialize()->void:_test.call_deferred()
func check(ok:bool,what:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL QUARRY WARM: ",what)
func _test()->void:
 var lab=Lab.new();root.add_child(lab);lab.set_physics_process(false)
 var op=Ops.new();lab.add_child(op);lab.ops=op
 var scene=Node3D.new();lab.add_child(scene)
 op.machine=Machine.new();scene.add_child(op.machine)
 op.machine.lamp=SpotLight3D.new();op.machine.cab_lamp=OmniLight3D.new()
 op.machine.add_child(op.machine.lamp);op.machine.add_child(op.machine.cab_lamp)
 op.machine.lamp.hide();op.machine.cab_lamp.hide()
 op.dog=Node3D.new();op.thief=Node3D.new();op.feed_portion=Node3D.new();op.ore_pile=Node3D.new();op.thief_fuel=Node3D.new()
 for thing:Node3D in [op.dog,op.thief,op.feed_portion,op.ore_pile,op.thief_fuel]:scene.add_child(thing);thing.hide()
 op.thief.position=Vector3(1.,2.,3.)
 var found:Dictionary={}
 for seed_ in range(1,100):
  var plan=Weather.forecast(seed_)
  if found.has(plan.kind):continue
  found[plan.kind]=seed_
  var state:Dictionary={"seed":seed_,"seconds":0.0}
  op.weather=Weather.new();scene.add_child(op.weather);op.weather.setup(state,true,true)
  op.weather.observe(0.)
  var wet=op.weather.wet_mat.get_shader_parameter("wetness") if op.weather.wet_mat else null
  var fore:Dictionary=op.weather.plan.duplicate(true)
  lab._warm_yard()
  check(op.dog.visible and op.thief.visible and op.feed_portion.visible,"actors posed for "+plan.kind)
  if plan.kind!="clear":
   check(op.weather.wet.visible and op.weather.drops.visible and op.weather.splash.visible,"rain, splash and wet submitted")
   check(op.weather.lightning.visible==(plan.kind=="storm"),"light only in storm")
   check(op.weather.wet_mat.get_shader_parameter("wetness")>.01,"wetness nonzero")
  else:check(op.weather.drops==null,"no phantom rain allocation")
  lab._restore_warm_yard()
  check(not op.dog.visible and not op.thief.visible and not op.feed_portion.visible and op.thief.position==Vector3(1.,2.,3.),"actors restored")
  if plan.kind!="clear":
   check(not op.weather.wet.visible and not op.weather.drops.visible and not op.weather.splash.visible and not op.weather.lightning.visible,"dry scenes stay dry")
   check(op.weather.wet_mat.get_shader_parameter("wetness")==wet,"shader unchanged after loading")
  check(state.seconds==0. and fore==op.weather.plan and op.weather.flash==0. and op.weather.strike==-1,"no live weather/time mutated")
  op.weather.free();op.weather=null
  if found.size()==3:break
 check(found.size()==3,"all three forecasts")
 lab._warm_cab();check(op.machine.lamp.visible and op.machine.cab_lamp.visible and not op.machine.running,"cab lights warmed without ignition")
 lab._restore_warm_nodes();check(not op.machine.lamp.visible and not op.machine.cab_lamp.visible and not op.machine.running,"cab restored")
 lab.free()
 print("R27_QUARRY_WARM ",checks-failures,"/",checks," seeds=",found)
 quit(0 if failures==0 else 1)
