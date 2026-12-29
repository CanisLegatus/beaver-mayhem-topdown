extends SceneTree
const R=preload("res://scripts/cards/spatial/book_3d.gd")
const Catalog=preload("res://scripts/books/catalog.gd")
var checks=0
var failures=0
func ck(value:bool,label:String):
	checks+=1
	if not value:failures+=1;printerr("FAIL "+label)
func _initialize():run.call_deferred()
func all_labels(n:Node)->int:
	var total=1 if n is Label3D else 0
	for child in n.get_children():total+=all_labels(child)
	return total
func check_uv(b):
	ck(b._ink_meshes.size()==3,"front/rear/spine UV mesh surfaces")
	ck(b._slots.size()==4 and b._ink_view.size==Vector2i(1024,1024),"four page textures + single ink atlas")
	ck(all_labels(b)==0,"no spatial label geometry")
	for m in b._ink_meshes:
		var ar=m.mesh.surface_get_arrays(0);var uv:PackedVector2Array=ar[Mesh.ARRAY_TEX_UV]
		ck(uv.size()==ar[Mesh.ARRAY_VERTEX].size(),"every vertex has binding UV")
		var seen={}
		for p in uv:seen[p]=true
		ck(seen.size()>3 and m.material_override.albedo_texture==b._ink_view.get_texture(),"actual atlas UV attached to mesh "+str(b.book_id)+" "+str(seen.size())+" "+str(m.get_aabb()))
func run():
	var room=Node3D.new();root.add_child(room)
	var cam=Camera3D.new();room.add_child(cam);cam.current=true
	var anchor=Node3D.new();cam.add_child(anchor);anchor.position=Vector3(0,0,-.7);anchor.rotation.x=PI*.5
	var b=R.new();anchor.add_child(b);var progress={}
	ck(b.setup("pyramid",progress,cam,Vector2(.58,.42)),"card book")
	check_uv(b)
	ck(b.begin_inspection(),"closed")
	var pts=b.visual_fit_points();ck(pts.size()==8,"physical fit volume")
	var middle=b._model.to_global(Vector3(.145,.012,0))
	var screen=cam.unproject_position(middle)
	ck(b.book_hit(screen)=="body","ray hit body")
	ck(b.book_hit(Vector2(-1000,-1000))=="outside","outside ray")
	ck(not b.choose_screen(Vector2(-1000,-1000)) and b.is_inspecting(),"outside tap no open")
	b.inspect_drag(Vector2(130,-38));b.inspect_release()
	screen=cam.unproject_position(b._model.to_global(Vector3(.145,.012,0)))
	ck(b.hit_book(screen),"rotated real hit")
	ck(b.choose_screen(screen),"tap physical cover")
	await create_timer(.65).timeout
	ck(not b.is_inspecting(),"opened")
	ck(b.swipe_book(Vector2(-80,2)),"leftward turn")
	await create_timer(.7).timeout
	b.toggle_bookmark();var page=b.page_index
	ck(b.swipe_book(Vector2(0,95)),"downward close")
	await create_timer(.65).timeout
	ck(b.is_inspecting() and b.page_index==page,"closed without losing bookmark")
	for id in Catalog.ORDER:
		if Catalog.is_card(id):continue # rich books have their own dedicated physical-book suite
		var old=Catalog.pages(id)
		ck(b.setup_legacy(id,Catalog.ITEMS[id].title,old,mini(3,old.size()-1),progress,cam,Vector2(.58,.42),Catalog.ITEMS[id]),"lore "+id)
		check_uv(b)
		ck(b._legacy_geometry,"reused original embossed shell")
		b.begin_inspection()
		ck(b.visual_fit_points().size()==pts.size() and b.extent==Vector2(.58,.42),"same physical size as cards")
		var exact=[]
		for p in b._index:exact.append(p.content.text)
		ck("\n".join(exact)=="\n".join(old),"unchanged old lore text")
		if id!="b.navigation":
			ck(b._index.any(func(p):return p.content.has("illustration")),"lazy image metadata survives missing file")
			var path="res://assets/books/lore_illustrations/%s.webp"%id.replace(".","_")
			if ResourceLoader.exists(path):
				var folio=-1
				for j in b._pages.size():
					if b._pages[j].rows.any(func(row):return row.kind=="image"):folio=j;break
				ck(folio>=0,"actual engraving folio")
				if folio>=0:
					b._paint(0,folio)
					ck(b._slots[0].page.get_children().any(func(n):return n is TextureRect and n.texture!=null),"actual lazily painted engraving")
	print("physical ink + gesture: ",checks," checks, ",failures," failures")
	quit(1 if failures>0 else 0)

