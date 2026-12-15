extends SceneTree
const Proof=preload("res://tests/family_capture.gd")
## Acceptance for all handbooks before hire, through the real pause menu.
const Game=preload("res://scripts/game.gd")
const Catalog=preload("res://scripts/jobs/catalog.gd")
const Bindings=preload("res://scripts/books/job_bindings.gd")
var g
var b
var checks:=0
var failures:=0
var books_read:=0
var highest:=0
var worst_page:=""
var covers:Dictionary={}

func _initialize()->void:_run.call_deferred()

func _check(ok:bool,what:String)->bool:
 checks+=1
 if not ok:
  failures+=1
  printerr("FAIL field manuals: ",what)
 return ok

func _frames(n:=3)->void:
 for i in n:await process_frame

func _touch(at:Vector2,pressed:bool,index:=1)->void:
 var ev:=InputEventScreenTouch.new()
 ev.position=at;ev.index=index;ev.pressed=pressed
 root.push_input(ev,true)

func _drag(at:Vector2,index:=1)->void:
 var ev:=InputEventScreenDrag.new()
 ev.position=at;ev.index=index
 root.push_input(ev,true)

func _button(node:Node,caption:String)->Button:
 if node is Button and node.is_visible_in_tree() and not node.disabled and node.text==caption:return node
 for child:Node in node.get_children():
  var match_child:=_button(child,caption)
  if match_child!=null:return match_child
 return null

func _tap(control:Button,label:String)->bool:
 if not _check(is_instance_valid(control),label+" found"):return false
 var r:=control.get_global_rect()
 if not _check(control.is_visible_in_tree() and not control.disabled and root.get_visible_rect().grow(.7).encloses(r),label+" tap rect visible "+str(r)):return false
 var point:=r.get_center()
 _touch(point,true)
 await process_frame
 _touch(point,false)
 await _frames()
 return true

func _tap_here(point:Vector2)->void:
 _touch(point,true)
 await process_frame
 _touch(point,false)
 await _frames()

func _step(reader:Control,frames:int)->void:
 for i in frames:reader._process(1./60.)

func _swipe(reader:Control,side:int)->void:
 var model:Node3D=reader._cover.model
 var camera:Camera3D=reader._cover.camera
 var edge:Vector2=camera.unproject_position(model.to_global(Vector3(reader._cover.SPINE_X+reader._cover.LEAF_WIDTH*.91*side,0,reader._cover.SURFACE_Z)))
 var width:float=reader._cover.projected_leaf_width()
 var source:=reader.get_global_transform_with_canvas()*edge
 var target:=reader.get_global_transform_with_canvas()*(edge-Vector2(width*.61*side,0.))
 _touch(source,true)
 _drag(source.lerp(target,.53))
 _step(reader,9)
 _drag(target)
 _touch(target,false)
 _step(reader,130)
 await _frames()

func _measure_spread(reader:Control,id:String)->void:
 await _frames()
 for i in 2:
  var index:int=reader._drawn_index[i]
  var surface:RichTextLabel=reader._texts[i]
  if index<0 or index>=reader.pages.size():continue
  var height:=surface.get_content_height()
  var lines:Array=reader.pages[index].split("\n",true,1)
  var plain:String=lines[0]+"\n\n"+str(lines[1] if lines.size()>1 else "")
  _check(surface.get_parsed_text()==plain,"%s page %d has real manuscript ink"%[id,index+1])
  _check(height>0 and float(height)<=surface.size.y,"%s page %d layout fits (%d / %d)"%[id,index+1,height,roundi(surface.size.y)])
  if height>highest:
   highest=height;worst_page="%s/%d"%[id,index+1]

func _read_book(id:String)->bool:
 var before_money:int=g.money
 var before_receipts:String=b.last_receipt
 var site=root.get_visible_rect()
 if not await _tap(g.view.hud.pause_button,id+" Pause from world"):return false
 if not _check(g.mode=="paused",id+" world is paused"):return false
 if not await _tap(_button(g.view.panel,"РАБОТА  /  СМЕНА"),id+" Work from pause"):return false
 if not _check(g.mode=="jobs" and is_instance_valid(b.screen) and b.screen.page=="list",id+" reaches live jobs directory"):return false
 if id=="courier":await Proof.frame(self,"work-directory")
 var entry:=_button(b.screen,Catalog.title(id))
 if not await _tap(entry,id+" real listing"):return false
 if not _check(b.screen.page=="detail" and b.contract.is_empty(),id+" shows detail without signing a contract"):return false
 var stake:="До $%d"%Catalog.wage(id)
 var wage_found:=false
 for badge in b.screen.content.find_children("*","Label",true,false):
  if badge.text.begins_with(stake):wage_found=true
 _check(wage_found,id+" displayed wage agrees with the catalog")
 if not await _tap(_button(b.screen,"Книга"),id+" Book from detail"):return false
 var reader:Control=b.screen.manual
 if not _check(is_instance_valid(reader) and not b.screen.visible and g.mode=="jobs",id+" overlays current job with physical reader"):return false
 _check(reader._inspection_view.own_world_3d and reader._cover.model is Node3D and not reader._reading,id+" starts from a closed 3D binding")
 _check(reader.book_title==Bindings.ITEMS[id][4] and reader.book_style=="job_"+id and not covers.has(reader.book_title),id+" has its own correct cover title and binding")
 covers[reader.book_title]=true
 await Proof.frame(self,"manual-"+id+"-cover")
 var leaf_count:=9 if id=="guard" else 7
 _check(reader.pages.size()==leaf_count and reader.pages[0].contains("Ставка: до $%d"%Catalog.wage(id)),id+" complete contents and accurate title-page wage")
 if reader.pages.size()!=leaf_count:return false
 for chapter in range(1,leaf_count):
  var leaf:String=reader.pages[chapter]
  _check(leaf.contains("\n") and leaf.length()<=270 and not leaf.strip_edges().is_empty(),"%s chapter %d fits the print contract"%[id,chapter])
 var center:=reader.get_global_transform_with_canvas()*(reader.size*.5)
 if not _check(site.has_point(center),id+" cover center is within visible bounds"):return false
 reader.set_process(false) # Deterministic spring stepping, real GUI events.
 await _tap_here(center)
 _step(reader,80)
 if not _check(reader._reading and reader._cover.right_leaf.visible and reader.page_index==0,id+" opens by a real center tap"):return false
 await _measure_spread(reader,id)
 await _swipe(reader,1)
 await Proof.frame(self,"manual-"+id+"-spread")
 _check(reader.page_index==1,id+" forward edge swipe turns one leaf")
 await _measure_spread(reader,id)
 await _swipe(reader,-1)
 _check(reader.page_index==0,id+" backward edge swipe restores opening")
 await _swipe(reader,1)
 await _swipe(reader,1)
 _check(reader.page_index==3,id+" reaches middle pages by touch only")
 await _measure_spread(reader,id)
 for wanted in range(5,leaf_count-1,2):
  await _swipe(reader,1)
  _check(reader.page_index==wanted,id+" reaches spread "+str(wanted)+" by touch")
  await _measure_spread(reader,id)
 await _swipe(reader,1)
 _check(reader.page_index==leaf_count-2,id+" cannot turn past the rear cover")
 for i in range(int(leaf_count/2)):
  await _swipe(reader,-1)
 _check(reader.page_index==0,id+" paging back reaches first page")
 if not await _tap(reader._close,id+" physical reader Close"):return false
 _check(not is_instance_valid(b.screen.manual) and b.screen.page=="detail" and b.screen.visible and g.mode=="jobs",
  id+" returns to the same job card, not the street")
 _check(b.contract.is_empty() and g.money==before_money and b.last_receipt==before_receipts,id+" no hire or payment during reading")
 if not await _tap(_button(b.screen,"На улицу"),id+" back to world"):return false
 _check(g.mode=="playing",id+" street correctly restored")
 return true

func _run()->void:
 Input.emulate_mouse_from_touch=true
 root.size=Vector2i(1200 if "wide" in OS.get_cmdline_user_args() else 960,540)
 g=Game.new()
 root.add_child(g)
 await process_frame
 g.start_level(42,8);g.resume();g.sound.muted=true;g.set_immortal(true)
 await _frames()
 b=g.work_board
 for id:String in Catalog.HIRING:
  var previous:=failures
  if not await _read_book(id):
   printerr("Book could not complete: ",id)
   if is_instance_valid(b.screen) and is_instance_valid(b.screen.manual):b.screen.close_manual()
   if g.mode=="jobs":b.leave()
   if g.mode!="playing":g.resume()
   await _frames()
  elif previous==failures:
   books_read+=1
   print("Manual OK ",id," · ",Catalog.wage(id)," · ",9 if id=="guard" else 7," pages")
 _check(books_read==5 and Catalog.HIRING.size()==5 and covers.size()==5,"the five available manuals were physically read")
 print("Guide geometry worst: ",worst_page," ",highest," / 718 pixels")
 print("Manual acceptance: ",books_read,"/5 volumes; ",checks," checks, ",failures," failures.")
 g.queue_free()
 await _frames()
 quit(1 if failures>0 else 0)
