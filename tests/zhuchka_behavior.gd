extends SceneTree
const Dog=preload("res://scripts/jobs/zhuchka_behavior.gd")
var checks:=0
var failures:=0
var cues: Array[StringName]=[]
var poses: Array[StringName]=[]
var routes: Array[StringName]=[]
var gazes: Array[StringName]=[]

func _initialize()->void:_run.call_deferred()

func _check(test:bool,label:String)->void:
 checks+=1
 if not test:failures+=1;printerr(label)

func _new()->Node:
 cues.clear();poses.clear();routes.clear();gazes.clear()
 var dog:=Dog.new()
 root.add_child(dog)
 dog.cue_requested.connect(func(name:StringName,_gain:float):cues.append(name))
 dog.pose_requested.connect(func(name:StringName):poses.append(name))
 dog.gaze_requested.connect(func(name:StringName):gazes.append(name))
 dog.route_requested.connect(func(name:StringName):routes.append(name))
 dog.setup(4482)
 return dog

func _run_to(dog:Node,seconds:float)->void:
 for _i in range(ceili(seconds*10.)):dog.advance(.1)

func _run()->void:
 var dog:=_new()
 # No gaze, touch or view input, representing a player at the yard camera.
 _run_to(dog,160.)
 _check(cues.count(&"blink")>3,"irregular blinking continues without the dog view")
 _check(&"player" in routes and &"bed" in routes,"unprompted route to player and restoration")
 _check(&"standing" in poses and &"sleeping" in poses,"wanders then chooses a resting state")
 _check(&"dream" in cues,"sleep has a small paw-twitch event")
 for _i in 100:
  if dog.pose==&"sleeping":break
  _run_to(dog,1.)
 _check(dog.pose==&"sleeping","fixture catches a genuine sleep state")
 var stretch_count:=cues.count(&"stretch")
 dog.event(&"lamp_on");dog.event(&"lamp_on")
 _check(dog.pose==&"lying" and cues.count(&"stretch")==stretch_count+1,"lamp wakes quietly, repeated toggles cannot spam")
 dog.event(&"pet");dog.event(&"pet")
 _check(cues.count(&"pet")==1,"one deliberate touch earns one pet cue")
 dog.queue_free()
 dog=_new()
 dog.event(&"door_open")
 _check(dog.gaze==&"door" and cues.has(&"ear_left"),"one ear tracks doorway")
 _run_to(dog,.5)
 dog.event(&"kettle_on");dog.event(&"kettle_on")
 _check(dog.gaze==&"kettle" and cues.count(&"ear_right")==1,"steam onset has separate ear response and debounce")
 _run_to(dog,.5)
 dog.event(&"outdoor_rustle");dog.event(&"stranger")
 _check(dog.alert and dog.pose==&"sitting" and dog.gaze==&"window","stranger interrupts quiet pose")
 dog.event(&"pet")
 _check(not cues.has(&"pet"),"does not ignore live threats to solicit petting")
 dog.event(&"yard_clear")
 _check(not dog.alert and dog.pose==&"lying","settles after the watch reports clear")
 dog.event(&"durak_enter")
 _check(dog.playing and dog.pose==&"sitting" and routes.back()==&"table","Durak seats a real dog at dedicated mark")
 dog.event(&"durak_action",{"by_dog":false,"action":"attack"})
 _run_to(dog,1.3)
 _check(not cues.has(&"card_paw"),"human move never triggers dog paw cue")
 var paws:Array[int]=[]
 dog.paw_slot_requested.connect(func(slot:int):paws.append(slot))
 dog.event(&"durak_action",{"by_dog":true,"action":"defend","advantage":true,"slot":1})
 dog.event(&"durak_action",{"by_dog":true,"action":"attack","slot":4})
 _run_to(dog,3.8)
 _check(cues.has(&"card_paw") and cues.has(&"wag"),"dog defense drives paw and tail without affecting play")
 _check(paws==[1,4],"each paw keeps the exact independent slot when queued")
 dog.event(&"durak_action",{"by_dog":true,"action":"take"})
 _run_to(dog,2.)
 _check(cues.count(&"card_sigh")==1,"pickup sigh happens once after legal dog action")
 _run_to(dog,13.)
 _check(cues.count(&"card_rest")==1 and gazes.has(&"cards") and gazes.has(&"player"),"slow human decision produces gaze alternation and one chin rest")
 dog.event(&"outdoor_rustle");dog.event(&"stranger")
 _check(dog.playing and dog.alert and dog.gaze==&"window","alarm gets noticed without closing or pausing Durak")
 dog.event(&"yard_clear")
 dog.event(&"durak_action",{"by_dog":false,"action":"end","result":"loss"})
 dog.event(&"durak_action",{"by_dog":false,"action":"end","result":"loss"})
 _run_to(dog,2.4)
 _check(cues.count(&"card_bark")==1,"one bark on dog victory")
 dog.event(&"durak_round")
 dog.event(&"durak_action",{"by_dog":true,"action":"end","result":"win"})
 _run_to(dog,2.8)
 _check(cues.count(&"card_away")==1,"dog turns away after losing rematch")
 dog.event(&"shift_end")
 var end_time:float=dog.clock
 _run_to(dog,10.)
 _check(not dog.playing and not dog.live and dog.clock==end_time,"morning stops behavior promptly")
 dog.queue_free()
 dog=_new()
 dog.event(&"durak_enter")
 var delayed:Array[int]=[]
 dog.paw_slot_requested.connect(func(slot:int):
  delayed.append(slot)
  dog.hold_paw_until_contact_finished(1.7))
 dog.event(&"durak_action",{"by_dog":true,"action":"attack","slot":2})
 dog.event(&"durak_action",{"by_dog":true,"action":"defend","slot":5})
 _run_to(dog,3.8) # Only first animation is due; rig hasn't reported completion yet.
 _check(delayed==[2],"second paw waits for real driver completion instead of clock alone")
 dog.cue_finished(&"card_paw")
 _run_to(dog,.3)
 _check(delayed==[2,5],"exact second target is dispatched immediately when rig is clear")
 dog.queue_free()
 print("Zhuchka behavior: ",checks-failures,"/",checks)
 quit(1 if failures>0 else 0)
