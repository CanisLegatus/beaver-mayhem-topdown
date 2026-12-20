extends SceneTree
# Diagnostic reel of the actual game's rig, not a reconstruction of the booth.
const Motion=preload("res://scripts/jobs/zhuchka_motion.gd")
const Rig=preload("res://assets/jobs/guard/zhuchka-rigged.glb")
var stage:Node3D
var dog:Node3D
var cam:Camera3D
var desk:MeshInstance3D
var card:MeshInstance3D
var caption:Label
var at:=0.
var previous:=0.
func _initialize()->void:_stage.call_deferred()
func _box(position:Vector3,dims:Vector3,color:Color)->MeshInstance3D:
 var mesh:=BoxMesh.new();mesh.size=dims
 var mat:=StandardMaterial3D.new();mat.albedo_color=color
 var n:=MeshInstance3D.new();n.mesh=mesh;n.material_override=mat
 stage.add_child(n);n.position=position
 return n
func _stage()->void:
 root.size=Vector2i(640,360)
 stage=Node3D.new();root.add_child(stage)
 var world:=WorldEnvironment.new()
 world.environment=Environment.new()
 world.environment.background_mode=Environment.BG_COLOR
 world.environment.background_color=Color("#162420")
 world.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 world.environment.ambient_light_color=Color("#979b92")
 world.environment.ambient_light_energy=.42
 stage.add_child(world)
 _box(Vector3(0,-.02,0),Vector3(4.,.04,4.),Color("#493327"))
 var window:=OmniLight3D.new();window.position=Vector3(-.43,.93,-.7)
 window.light_color=Color("#91c6ee");window.light_energy=.78;window.omni_range=2.;stage.add_child(window)
 var lamp:=OmniLight3D.new();lamp.position=Vector3(.58,.85,.64)
 lamp.light_color=Color("#ffce89");lamp.light_energy=1.28;lamp.omni_range=2.2
 lamp.shadow_enabled=true;stage.add_child(lamp)
 desk=_box(Vector3(.448,.365,0),Vector3(.245,.023,.34),Color("#744f37"));desk.hide()
 card=_box(Vector3(.356,.38,-.035),Vector3(.042,.006,.062),Color("#ebd29c"));card.hide()
 dog=Motion.new();stage.add_child(dog)
 var asset:=Rig.instantiate();dog.add_child(asset)
 dog.configure(asset.find_children("*","Skeleton3D",true,false)[0])
 dog.set_process(false)
 dog.paw_contact.connect(func(_point:Vector3):
  var push:=create_tween()
  push.tween_property(card,"position:x",.400,.25))
 dog.set_pose(&"sleeping")
 for i in range(63):dog._evaluate(1./60.)
 cam=Camera3D.new();stage.add_child(cam);cam.current=true
 var ui:=CanvasLayer.new();root.add_child(ui)
 caption=Label.new();caption.position=Vector2(19,319)
 caption.add_theme_color_override("font_color",Color("#f9e1bc"))
 caption.add_theme_font_size_override("font_size",19)
 caption.add_theme_color_override("font_outline_color",Color("#131611"))
 caption.add_theme_constant_override("outline_size",6);ui.add_child(caption)
 process_frame.connect(_frame)
func _f(threshold:float)->bool:return previous<threshold and at>=threshold
func _frame()->void:
 previous=at;at+=1./60.
 dog._evaluate(1./60.)
 if _f(.75):dog.play_cue(&"dream",.8)
 if _f(1.92):dog.play_cue(&"ear_left",.7)
 if _f(2.18):dog.set_pose(&"lying");dog.play_cue(&"yawn",.92)
 if _f(3.92):dog.play_cue(&"stretch",.8)
 if _f(4.44):dog.set_pose(&"standing")
 if _f(5.18):dog.play_cue(&"wag",.87);dog.look_at_target(Vector3(.63,.93,.34))
 if _f(6.23):dog.go_to_mark(&"player",Vector3(.21,0,0))
 if _f(8.74):dog.go_to_mark(&"table",Vector3.ZERO)
 if _f(10.49):
  desk.show();card.show()
  dog.set_paw_target(Vector3(.356,.39,-.035))
  dog.look_at_target(card.global_position)
 if _f(11.16):dog.play_cue(&"card_paw",1.)
 if _f(12.88):dog.play_cue(&"card_sigh",.8)
 if _f(13.45):dog.play_cue(&"wag",.75)
 if at<4.2:
  caption.text="Сон → реакция на звук → пробуждение"
  cam.fov=46.
  cam.look_at_from_position(Vector3(.68,.51,.98),Vector3(.03,.24,0))
 elif at<10.5:
  caption.text="Встаёт и подходит: четыре опорные лапы"
  cam.fov=47.
  cam.look_at_from_position(Vector3(.60,.55,1.10),Vector3(.05,.35,0))
 else:
  caption.text="Карта сдвигается на контакте лапы"
  cam.fov=42.
  cam.look_at_from_position(Vector3(.70,.56,.81),Vector3(.08,.35,-.015))
 if at>=14.8:quit()
