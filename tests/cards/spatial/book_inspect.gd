extends SceneTree
const R=preload("res://scripts/cards/spatial/book_3d.gd")
const Catalog=preload("res://scripts/books/catalog.gd")
var checks=0
var failures=0
func ck(condition,label):
	checks+=1
	if not condition:failures+=1;printerr("FAIL "+label)
func _initialize():run.call_deferred()
func run():
	var room=Node3D.new();root.add_child(room)
	var cam=Camera3D.new();room.add_child(cam);cam.position=Vector3(0,1.3,1.0);cam.look_at(Vector3.ZERO);cam.current=true
	var book=R.new();room.add_child(book)
	var progress={}
	var count=0;var original_chars=0
	for file in DirAccess.get_files_at("res://assets/books/cards"):
		if not file.ends_with(".json"):continue
		var id=file.get_basename();count+=1
		ck(book.setup(id,progress,cam,Vector2(.58,.42)),"open card "+id)
		ck(book.begin_inspection() and book.is_inspecting(),"closed initial")
		var before=book._orbit.basis
		ck(book.inspect_drag(Vector2(350,100)) and book._orbit.basis!=before,"two-axis inspect")
		book.inspect_release()
		var old=book.page_index
		ck(not book.choose_screen(Vector2(-1000,-1000)) and book.is_inspecting() and book.page_index==old,"outside tap cannot open")
		if count==1:
			ck(book.open_from_inspection(),"explicit read")
			ck(not book.close_to_inspection(),"guards reentry")
			await create_timer(.65).timeout
			ck(not book.is_inspecting() and book._model.position==Vector3.ZERO,"opened and centered")
			book.next_page();await create_timer(.7).timeout
			book.toggle_bookmark();var saved=book.page_index
			ck(book.close_to_inspection(),"explicit close");await create_timer(.65).timeout
			ck(book.is_inspecting() and book.page_index==saved,"same reading place")
			ck(book.open_from_inspection(),"reopen");await create_timer(.65).timeout
			ck(book.page_index==saved and book._mark_key(saved) in progress.books[id].marks,"bookmark survives")
	for id in Catalog.ORDER:
		var old=Catalog.pages(id)
		ck(not old.is_empty(),"original text "+id)
		if old.is_empty():continue
		var marker=mini(3,old.size()-1)
		ck(book.setup_legacy(id,Catalog.ITEMS[id].title,old,marker,progress,cam,Vector2(.58,.42),Catalog.ITEMS[id]),"lore book "+id)
		ck(book.legacy_page()==marker,"legacy mark "+id)
		ck(book._legacy_geometry,"actual original Cover geometry "+id)
		var exact=[]
		for p in book._index:exact.append(p.content.text);original_chars+=p.content.text.length()
		ck(exact.size()==old.size() and "\n".join(exact)=="\n".join(old),"unmodified text "+id)
		ck(book.begin_inspection() and book._cover_hinge.visible,"visual closed lore "+id)
		ck(book.is_inspecting() and book._slots.size()==4,"bounded viewports "+id)
	ck(count==18,"18 card volumes")
	print("portable books ",count," card + ",Catalog.ORDER.size()," old; ",original_chars," original characters; ",checks," checks, ",failures," failures")
	quit(1 if failures>0 else 0)

