extends SceneTree
const R=preload("res://scripts/cards/spatial/book_3d.gd")
const Page=preload("res://scripts/cards/spatial/book_page.gd")
const Data=preload("res://scripts/cards/library/book_data.gd")
var failures=0
var checks=0
func ck(value,message):
	checks+=1
	if not value:failures+=1;printerr("FAIL ",message)
func _initialize():run.call_deferred()
func run():
	var scene=Node3D.new();root.add_child(scene)
	var cam=Camera3D.new();scene.add_child(cam);cam.position=Vector3(0,1.3,1.0);cam.look_at(Vector3.ZERO);cam.current=true
	var book=R.new();scene.add_child(book)
	var progress={}
	var files=DirAccess.get_files_at("res://assets/books/cards")
	var total=0;var cards=0
	for file in files:
		if not file.ends_with(".json"):continue
		var id=file.get_basename()
		ck(book.setup(id,progress,cam,Vector2(.58,.42)),"open "+id)
		total+=1
		for px in [21,28,38]:
			var pages=Page.paginate(Data.read(id),Data.make_index(Data.read(id)),px)
			for p in pages:
				var h=96+Page._wrap(str(p.title),ThemeDB.fallback_font,px+5,Page.W-Page.M*2).size()*(px+11)
				for row in p.rows:
					h+=int(row.height)
					if row.kind=="cards":cards+=row.cards.size()
				ck(h<=Page.END,"unclipped "+id+" "+str(h))
		ck(book._slots.size()==4 and book._surfaces.size()==4,"four textures")
		ck(book.page_count()>1,"paged")
		ck(book.page_index==0,"toc")
		book.next_page();await create_timer(.8).timeout
		ck(book.page_index==2 and not book._moving,"real physical turn")
		book.toggle_bookmark();ck(book._mark_key(book.page_index) in progress.books[id].marks,"bookmark")
		var link=progress.books[id].chapter
		var old=progress.books[id].page
		book.set_font_scale(1.3)
		ck(progress.books[id].chapter==link and progress.books[id].page==old,"font preserves text position")
		ck(book.setup(id,progress,cam,Vector2(.58,.42)),"reopen")
		ck(book._mark_key(book.page_index) in progress.books[id].marks,"restored bookmark")
		book.goto_page(0);await create_timer(.8).timeout
		var click=cam.unproject_position(Vector3(.18,book._base_y,.0))
		ck(book.choose_screen(click),"ray tap on physical paper")
		await create_timer(.8).timeout
		ck(book.page_index>=2,"ray turn")
	ck(total==18,"all books 18")
	print("physical books ",total," / ",checks," checks, ",cards," card faces paginated / failures ",failures)
	quit(1 if failures>0 else 0)

