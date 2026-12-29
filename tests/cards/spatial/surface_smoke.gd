extends SceneTree
const Surface=preload("res://scripts/cards/spatial/surface_3d.gd")
var errors:=0
var checks:=0
var requests:Array=[]
func check(b:bool,msg:String)->void:
 checks+=1
 if not b:errors+=1;push_error(msg)
func _initialize()->void:
 call_deferred("_run")
func _run()->void:
 root.size=Vector2i(1280,720)
 var cam:=Camera3D.new()
 root.add_child(cam);cam.position=Vector3(0,1.5,1.35);cam.look_at(Vector3.ZERO);cam.current=true
 var surface:=Surface.new()
 root.add_child(surface)
 surface.setup(Vector2(1.0,.8),cam)
 surface.action_requested.connect(func(a:Dictionary):requests.append(a))
 var deck:=range(52)
 var input:={"game":"klondike","zones":[{"id":"stock","label":"Колода","cards":deck.duplicate(),"face_down":range(52),"layout":"pile"},{"id":"waste","label":"Сброс","cards":[],"layout":"pile"}],"actions":[{"type":"draw","id":"draw","from":"stock","to":"waste","label":"Сдать"}]}
 surface.show_view(input,true)
 await create_timer(1.).timeout
 check(surface._active.size()==52 and surface._slot_mesh.get_surface_count()==1,"cards physical count")
 var best:Node3D=surface._active["h:stock:51"]
 var pixel:=cam.unproject_position(best.global_position)
 check(surface.choose_screen(pixel),"hit moving cards")
 check(requests.size()==1 and requests[0].id=="draw","tap stock draws directly")
 var zone:Dictionary=surface._zones[1]
 check(surface.choose_screen(cam.unproject_position(surface.to_global(zone.position))),"hit empty destination")
 check(requests.size()==1,"empty destination does not duplicate draw")
 var next=input.duplicate(true)
 next.zones[0].cards.pop_back();next.zones[1].cards=[51];next.actions=[]
 surface.show_view(next)
 await create_timer(.6).timeout
 check(surface._active.size()+surface._pool.size()+surface._retiring.size()<=52+1,"physical reuse during move")
 check(surface._active.has("c51"),"face card at destination")
 # Rapidly deal a double deck followed by a full replacement.
 var full={"game":"spider","zones":[{"id":"stock","label":"Колода","cards":range(104),"layout":"pile","face_down":range(104)}],"actions":[]}
 surface.show_view(full,true)
 full.zones[0].face_down=[]
 surface.show_view(full,true)
 await create_timer(1.25).timeout
 check(surface._active.size()+surface._pool.size()+surface._retiring.size()==104 and surface._active.size()==104 and surface._retiring.is_empty(),"bounded 104 card pool through complete replacement")
 var front:Node3D=surface._active["c103"]
 check(surface.choose_screen(cam.unproject_position(front.global_position)) and surface.selected_card==103,"stack top detected")
 surface.position=Vector3(.1,.05,-.05);surface.rotation.y=.6
 check(surface.choose_screen(cam.unproject_position(front.global_position)),"rotated host: physical ray hit")
 surface.clear()
 check(surface._active.is_empty() and surface._pool.size()==104,"clear releases every mesh into pool")
 surface.show_view(input)
 await create_timer(.4).timeout
 check(surface._active.size()+surface._pool.size()+surface._retiring.size()==104 and surface._active.size()==52,"reuse after reopening")
 # A genuine table action with a physical card and no actual pair slot
 # (e.g. first attack/lead) must not require a separate huge action menu.
 surface.show_view({"game":"whist","zones":[{"id":"hand0","cards":[0,1],"layout":"row","seat":0},{"id":"trick","cards":[],"layout":"row"}],"actions":[{"type":"play","id":"play:0","card":0,"from":"hand0","to":"trick"}]})
 await create_timer(.5).timeout
 check(surface.choose_screen(cam.unproject_position(surface._active["c0"].global_position)),"physical card is clickable")
 check(requests.back().id=="play:0","unambiguous play emits once on card tap")
 print("Spatial checks: ",checks," errors: ",errors)
 quit(0 if errors==0 else 1)
