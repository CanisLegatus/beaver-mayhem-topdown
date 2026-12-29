extends SceneTree
# Run in merged intellectual project, not electronics-only fixture.
const Data=preload("res://scripts/cards/library/book_data.gd")
const Page=preload("res://scripts/cards/spatial/book_page.gd")
const Physical=preload("res://scripts/cards/spatial/book_3d.gd")
const Registry=preload("res://scripts/intellectual/shared/registry.gd")
var failures:Array=[]
func _initialize()->void:call_deferred("_test")
func ck(value:bool,name:String)->void:
 if not value:failures.append(name)
func _test()->void:
 var scene=Node3D.new();root.add_child(scene)
 var cam=Camera3D.new();scene.add_child(cam);cam.position=Vector3(0,.64,.65);cam.look_at(Vector3.ZERO);cam.current=true
 var count=0;var original=0;var total=0;var illustrations=0;var tasks=0;var actual_taps=0
 for row in Registry.rows():
  var id:String=row.id;var book=Data.read(id)
  ck(not book.is_empty(),"book "+id)
  if book.is_empty():continue
  count+=1
  var index=Data.make_index(book);original+=index.size()
  ck(ResourceLoader.exists("res://assets/books/intellectual/covers/"+id+".svg"),"cover "+id)
  for rec in index:
   var content:Dictionary=rec.content
   if content.has("illustration"):
    illustrations+=1
    ck(ResourceLoader.exists(str(content.illustration)),"illustration "+id+" "+str(content.illustration))
   if content.has("exercise"):
    tasks+=1
    var e=content.exercise
    var provider=Registry.provider_for(str(e.get("game","")))
    ck(provider!=null,"exercise provider "+id)
    if provider!=null:
     var state=provider.new_game(str(e.game),str(e.variant),int(e.get("seed",0)),e.get("options",{}))
     ck(state is Dictionary and provider.validate(state),"exercise state "+id+" "+str(e.title))
  for font in [21,28,37]:
   var pages=Page.paginate(book,index,font)
   ck(pages.size()>=index.size(),"pagination "+id)
   for p in pages:
    ck(not p.rows.is_empty(),"empty physical page "+id+" "+str(p.chapter))
   if font==28:total+=pages.size()
  var node=Physical.new();scene.add_child(node)
  ck(node.setup(id,{},cam,Vector2(.58,.42)),"physical setup "+id)
  if node.page_count()>0:
   ck(node._slots.size()==4 and node.page_count()>=index.size(),"four page texture pool "+id)
   var emitted:Array=[];node.exercise_requested.connect(func(ex):emitted.append(ex))
   for pi in range(node._pages.size()):
    var pp:Dictionary=node._pages[pi]
    if not pp.rows.any(func(rec):return rec.kind=="exercise"):continue
    node.page_index=pi;node._display(pi)
    var slot:int=pi%2;var links:Array=node._slots[slot].page.links
    var found=false
    for link in links:
     if not link.has("exercise"):continue
     var xy:Vector2=link.rect.get_center()
     var u:float=xy.x/float(Page.W);var v:float=xy.y/float(Page.H)
     var point=Vector3((u-1.)*node.extent.x*.5 if slot==0 else u*node.extent.x*.5,node._base_y,(v-.5)*node.extent.y)
     var before=emitted.size()
     node.choose_screen(cam.unproject_position(node.to_global(point)))
     ck(emitted.size()==before+1 and emitted.back()==link.exercise,"printed exercise tap "+id+" "+str(pi))
     if emitted.size()==before+1:actual_taps+=1
     found=true;break
    ck(found,"exercise ink region "+id)
   node.begin_inspection();ck(node.is_inspecting(),"closed binding "+id)
  node.queue_free();await process_frame
 print("BOOK QA: ",count," books, ",original," source pages, ",total," printed pages at default, ",illustrations," illustration refs, ",tasks," exercise links, ",actual_taps," actual printed exercise taps, ",failures.size()," findings")
 for f in failures:printerr(f)
 quit(0 if failures.is_empty() else 1)
