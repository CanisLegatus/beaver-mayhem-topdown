extends SceneTree

const Reader=preload("res://scripts/books/reader.gd")
var reader:Control
var checks:=0
var failures:=0
var changed_pages:Array[int]=[]
var closed_pages:Array[int]=[]

func _initialize()->void:
 _run.call_deferred()

func _check(ok:bool,description:String)->void:
 checks+=1
 if not ok:
  failures+=1
  printerr("FAIL physical book: ",description)

func _touch(at:Vector2,pressed:bool,index:=1,canceled:=false)->void:
 var event:=InputEventScreenTouch.new()
 event.position=at
 event.index=index
 event.pressed=pressed
 event.canceled=canceled
 root.push_input(event,true)

func _motion(at:Vector2,index:=1)->void:
 var event:=InputEventScreenDrag.new()
 event.position=at
 event.index=index
 root.push_input(event,true)

func _step(count:int)->void:
 for i in count:
  reader._process(1.0/60.0)

func _edge(side:int)->Vector2:
 var cover=reader._cover
 return cover.camera.unproject_position(cover.model.to_global(Vector3(cover.SPINE_X+cover.LEAF_WIDTH*0.91*side,0,cover.SURFACE_Z)))

func _run()->void:
 root.size=Vector2i(960,540)
 reader=Reader.new()
 reader.setup("Книжный тест",["Первая тестовая страница.","Вторая тестовая страница.","Третья тестовая страница.","Четвёртая тестовая страница.","Пятая тестовая страница."])
 reader.changed.connect(func(p:int):changed_pages.append(p))
 reader.closed.connect(func(p:int):closed_pages.append(p))
 root.add_child(reader)
 await process_frame;await process_frame
 reader.set_process(false) # Deterministic spring stepping, real Viewport GUI routing.
 _check(not reader._reading and not reader._cover.left_leaf.visible and not reader._cover.right_leaf.visible,"starts as an inspectable closed volume")
 _check(reader._inspection_view.own_world_3d and reader._cover.camera is Camera3D and reader._cover.model is Node3D,"inspection is one real separate 3D world")
 _check(reader._cover.front_cover.mesh is BoxMesh and reader._cover.rear_cover!=reader._cover.front_cover and reader._cover.spine!=null,"front, rear, and spine are independent geometry")
 _check(reader._cover.title_label.text=="Книжный тест" and reader._cover.spine_label.text=="Книжный тест","Cyrillic is actually drawn on cover and spine")
 var center:Vector2=reader.size*0.5
 var old_yaw:float=reader._cover.yaw
 _touch(center,true)
 _motion(center+Vector2(185,31))
 _touch(center+Vector2(185,31),false)
 _step(9)
 _check(not reader._reading and not reader._opening and absf(reader._cover.yaw-old_yaw)>0.3,"swipe rotates the physical book instead of paging")
 reader._cover.reset_view()
 _touch(center,true)
 _touch(center,false)
 _step(16)
 _check(reader._opening and reader._cover.hinge.rotation.y<-.3 and not reader._reading,"touching the cover opens a hinged 3D object")
 _step(45)
 _check(reader._reading and reader._inspection.visible and reader._cover.left_leaf.visible and reader._cover.right_leaf.visible,"opening shows two facing physical surfaces in the very same 3D world")
 _check(reader._texts[1].text=="Первая тестовая страница." and reader._texts[0].text=="","inside cover faces the first manuscript page")
 var buttons:=0
 for child in reader.get_children():
  if child is Button:buttons+=1
 _check(buttons==1 and reader._close.text=="×","no page buttons or menu; only a dismiss action")
 var start:=_edge(1)
 _touch(start,true)
 _touch(start,false)
 _step(45)
 _check(reader.page_index==0 and reader._direction==0,"tapping the fore-edge never turns a page")
 var reach:float=reader._cover.projected_leaf_width()
 var inside:Vector2=reader._cover.camera.unproject_position(reader._cover.model.to_global(Vector3(reader._cover.SPINE_X+.22,0,reader._cover.SURFACE_Z)))
 _touch(inside,true)
 _motion(inside-Vector2(reach*.56,0))
 _touch(inside-Vector2(reach*.56,0),false)
 _step(70)
 _check(reader.page_index==0 and reader._direction==0,"a swipe starting off the leaf edge never flips")
 var bent:=start-Vector2(reach*.31,26.0)
 _touch(start,true)
 _motion(bent)
 _step(12)
 _check(reader._direction==1 and reader._fold>.15 and reader._fold<.8,"real captured edge swipe changes the physical bend")
 var leaf:MeshInstance3D=reader._cover.turning_leaf
 _check(leaf.visible and leaf.get_parent()==reader._cover.model and leaf.mesh.get_surface_count()==2,"turning leaf is a spine-local mesh with both printed faces")
 var verts:PackedVector3Array=leaf.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
 _check(is_equal_approx(verts[0].x,reader._cover.SPINE_X) and verts[-1].z>verts[1].z+.15,"spine stays attached while free edge lifts in depth")
 _check(reader._texts[2].text=="Первая тестовая страница." and reader._texts[3].text=="Вторая тестовая страница." and reader.page_index==0,"front/back carry real adjacent text without prematurely committing")
 _motion(start+Vector2(1.0,0.0))
 _touch(start,false)
 _step(110)
 _check(reader.page_index==0 and reader._direction==0 and changed_pages.is_empty(),"returning to the edge springs back")
 _touch(start,true)
 var destination:=start-Vector2(reach*.60,0)
 _motion(destination)
 _touch(destination,false)
 _step(130)
 _check(reader.page_index==1 and changed_pages==[1],"committed edge swipe changes exactly one physical leaf")
 _check(reader._texts[0].text=="Вторая тестовая страница." and reader._texts[1].text=="Третья тестовая страница.","new spread shows the correct two facing pages")
 var left:=_edge(-1)
 _touch(left,true)
 _motion(left+Vector2(reach*.55,0))
 _touch(left+Vector2(reach*.55,0),false)
 _step(130)
 _check(reader.page_index==0 and changed_pages==[1,0],"backward edge swipe restores the previous physical leaf")
 _touch(start,true)
 _motion(destination)
 _touch(destination,false,1,true)
 _step(130)
 _check(reader.page_index==0 and reader._direction==0,"canceled touch does not change page")
 reader.request_turn(1)
 _step(130)
 reader.request_turn(1)
 _step(130)
 _check(reader.page_index==3 and reader._texts[0].text=="Четвёртая тестовая страница." and reader._texts[1].text=="Пятая тестовая страница.","next leaf advances a physical two-sided spread")
 reader.request_turn(1)
 _step(130)
 _check(reader.page_index==3 and changed_pages==[1,0,1,3],"no turn or duplicate signal out of range")
 # Retain the saved spread and re-open for isolated foley assertions.
 reader.setup("Книжный тест",reader.pages.duplicate(),0)
 reader.open_book()
 _step(80)
 reader._stop_paper()
 start=_edge(1)
 _touch(start,true)
 for i in range(1,19):
  _motion(start-Vector2(reach*.006*float(i),0))
  _step(3)
 _check(not reader._rustle_started and not reader._rustle.playing,"slow, small paper manipulation has no sharp onset")
 _touch(start-Vector2(reach*.108,0),false,1,true)
 _step(100)
 _check(not reader._landing.playing,"short canceled movement has no landing clap")
 _touch(start,true)
 _motion(start-Vector2(reach*.56,0))
 _step(12)
 _check(reader._rustle_started and reader._rustle.playing and not reader._landing.playing,"real quick swipe starts one paper rustle before any landing")
 _motion(start-Vector2(reach*.30,0))
 _step(15)
 var mid_pitch:float=reader._rustle.pitch_scale
 _motion(start-Vector2(reach*.63,0))
 _step(15)
 _check(reader._rustle.pitch_scale==mid_pitch and not reader._landing.playing,"moving the same held leaf never restarts its rustle")
 _touch(start-Vector2(reach*.63,0),false)
 _step(100)
 _check(reader.page_index==1 and reader._landing.playing and reader._landing.volume_db<=-16.0,"committed swipe plays its quiet landing only after physical settle")
 reader.effects_muted=true
 _check(not reader._rustle.playing and not reader._landing.playing,"mute immediately cuts existing paper sound")
 reader.request_turn(-1)
 _step(100)
 _check(reader.page_index==0 and not reader._rustle_started and not reader._landing.playing,"mute silences both layers without disabling the turn")
 reader.effects_muted=false
 _touch(start,true)
 _motion(start-Vector2(reach*.65,0))
 _step(16)
 _touch(start-Vector2(reach*.65,0),false,1,true)
 _step(130)
 _check(reader.page_index==0 and reader._rustle_started and not reader._landing.playing,"canceled quick touch can rustle but never plays the committed landing")
 reader.request_turn(1)
 _step(130)
 reader.request_turn(1)
 _step(130)
 reader.close_reader()
 reader.close_reader()
 _check(closed_pages==[3],"reports one close at last completed spread")
 var palettes:Array[Color]=[]
 var component_counts:Array[int]=[]
 for style in ["zamshel","censer","thimble"]:
  var volume=Reader.new()
  var long_title:String={"zamshel":"Сказ о Замшеле","censer":"Сказ о великой кадильнице","thimble":"Фукорийский разоблачитель змей и пропавший напалечник"}[style]
  volume.setup(long_title,["Полевой экземпляр."],0,style)
  root.add_child(volume)
  var binding=volume._cover
  palettes.append(binding.front_cover.material_override.albedo_color)
  component_counts.append(binding.front_cover.get_child_count())
  _check(binding.binding_id==style and binding.title_label.text==long_title and binding.spine_label.text.length()>0,"each binding renders the supplied full cover title and spine lettering")
  var original_hinge:Node3D=binding.hinge
  volume.setup(long_title,["Полевой экземпляр."],0,"unknown")
  _check(binding.hinge==original_hinge and binding.binding_id=="zamshel","style reload preserves the physical hinge and unknown styles fall back safely")
  volume.queue_free()
 _check(palettes.all(func(v:Color):return palettes.count(v)==1) and component_counts.all(func(v:int):return component_counts.count(v)==1),"all three bindings have distinct materials and actual geometry, not only recolors")
 reader.queue_free()
 await process_frame
 await create_timer(0.55).timeout
 print("Physical book reader: %d checks, %d failures."%[checks,failures])
 quit(1 if failures>0 else 0)
