extends SceneTree
const Rules=preload("res://scripts/jobs/freecell.gd")
const Table=preload("res://scripts/jobs/freecell_table.gd")
var checks:=0
var failures:=0
var signals:Array[String]=[]

func check(ok:bool,title:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: ",title)
func _initialize()->void:_run.call_deferred()

func count_keys()->void:
 var signatures:Dictionary={}
 var min_exchanges:=99
 for seed in range(128):
  var deal:=Rules.certified_deal(seed)
  var s:Dictionary=deal.state
  check(Rules.valid(s) and s.cols.map(func(c):return c.size())==Rules.CAPACITIES,"valid standard layout "+str(seed))
  var key:=str(s.cols)
  check(not signatures.has(key),"new seed generates a distinct deal")
  signatures[key]=true
  min_exchanges=mini(min_exchanges,int(deal.exchanges))
  check(key==str(Rules.create(seed).cols),"reopen same seed is deterministic")
  for i in range(deal.solution.size()):
   var step:Array=deal.solution[i]
   var result:=Rules.move(s,step[0],step[1],step[2],false)
   check(result.ok,"reverse certificate step %d:%d"%[seed,i])
   if not result.ok:break
   check(s.done==(i==deal.solution.size()-1),"no win before all fifty-two")
  check(s.done and Rules.count_home(s)==52 and Rules.valid(s),"verified solvable deal "+str(seed))
 print("Generated %d deals; smallest count of explorable free-cell exchanges %d"%( [signatures.size(),min_exchanges] ))
 check(min_exchanges>=1,"every sampled deal needs more than independent stock-to-home certificates")

func move_rules()->void:
 var s:=Rules.empty_state(1)
 for i in range(6):s.cols[i]=[i]
 s.free=[18,19,-1,-1]
 check(Rules.capacity(s,1)==12,"space uses both empty columns when destination occupied")
 check(Rules.capacity(s,6)==6,"empty destination does not count towards transfer")
 s.cols[0]=[8,20,6];s.cols[1]=[35];s.cols[2]=[16]
 check(Rules.selection(s,0,0).size()==3,"select descending alternating suffix")
 check(not Rules.error(s,0,0,1).is_empty(),"cannot put a nine on a ten of the same colour")
 check(not Rules.error(s,0,0,8).is_empty(),"cannot move a stack to one cell")
 check(not Rules.error(s,0,0,12).is_empty(),"cannot move a stack to a foundation")
 check(Rules.move(s,0,0,6).ok and s.cols[0].is_empty() and s.cols[6]==[8,20,6],"a fitting stack moves intact")
 check(Rules.undo(s) and s.cols[0]==[8,20,6] and s.cols[6].is_empty(),"undo preserves order at both endpoints")
 var valid:=Rules.create(20)
 valid.cols[0][0]=valid.cols[1][0]
 check(not Rules.valid(valid),"duplicate card in saved board rejected")
 valid=Rules.create(20);valid.done=true
 check(not Rules.valid(valid),"false win in saved board rejected")
 var deal:=Rules.certified_deal(12)
 valid=deal.state
 var step:Array=deal.solution[0]
 check(Rules.move(valid,step[0],step[1],step[2]).ok and Rules.valid(valid),"recordable first move legal")
 var data:Dictionary=bytes_to_var(var_to_bytes(valid))
 check(data==valid and Rules.valid(data) and Rules.undo(data) and data.cols==Rules.create(12).cols,"persisted state resumes exact layout plus Undo history")

func control_local(table:Control,at:Vector3)->Vector2:
 var pixel:Vector2=table.camera.unproject_position(table.board_world(at))*table.table_hit.size/Vector2(table.viewport.size)
 return table.table_hit.get_global_transform()*pixel

func tap(at:Vector2,touch:=true)->void:
 for pressed:bool in [true,false]:
  var event:InputEvent
  if touch:
   var e:=InputEventScreenTouch.new()
   e.index=0;e.pressed=pressed;e.position=at;event=e
  else:
   var e:=InputEventMouseButton.new()
   e.button_index=MOUSE_BUTTON_LEFT;e.pressed=pressed;e.position=at;event=e
  root.push_input(event,true)
  await process_frame

func table_for(s:Dictionary,low:bool)->Control:
 var table=Table.new()
 table.setup(s,func(a):signals.append(a),low)
 root.add_child(table)
 return table

func target(table,pos:int,row:int)->Vector2:
 for node:Dictionary in table.positions:
  if node.location==pos and node.row==row:
   return control_local(table,node.pos+Vector3(0,0,-.52))
 return control_local(table,table.anchors[pos])

func usability()->void:
 root.size=Vector2i(960,540)
 Input.emulate_mouse_from_touch=false
 var d:=Rules.certified_deal(42)
 var s:Dictionary=d.state
 var table:=table_for(s,false)
 await process_frame;await process_frame
 check(table.camera.current and table.cards.get_child_count()==52,"visible game is a real 3D camera and a physical 52-card tableau")
 var index:int=0
 var step:Array=d.solution[index]
 var from:=target(table,step[0],step[1])
 var p:Vector2=table.table_hit.get_global_transform().affine_inverse()*from
 check(table._pick(p)==Vector2i(step[0],step[1]),"projection selects exact card row")
 await tap(from)
 await tap(target(table,step[2],-1))
 check(s.moves==1 and Rules.valid(s),"native touch with mouse emulation off makes one legal move")
 await tap(table.undo_button.get_global_rect().get_center(),false)
 check(s.moves==0 and s.cols==Rules.create(42).cols,"visible Undo restores exact deal")
 for child in table.get_children():
  if child is Button and child.text in ["К смене","Новая раздача","Повторить раздачу","Правила"]:
   await tap(child.get_global_rect().get_center(),false)
 for command in ["back","new","restart","manual"]:
  check(signals.count(command)==1,"one callback for "+command)
 check(s.moves==0 and Rules.valid(s),"table back/new/restart requests do not discard state on their own")
 if DisplayServer.get_name()!="headless":
  await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_png("user://guard-table-preview.png")
 table.queue_free();await process_frame
 s=Rules.create(42)
 for i in range(d.solution.size()-1):
  step=d.solution[i]
  Rules.move(s,step[0],step[1],step[2],false)
 table=table_for(s,true);await process_frame;await process_frame
 step=d.solution[-1]
 await tap(target(table,step[0],step[1]),false)
 await tap(target(table,step[2],-1),false)
 await tap(target(table,step[2],-1),false)
 check(s.done and signals.count("win")==1,"52nd card wins, repeated pointer input emits no second win")

func _run()->void:
 count_keys()
 move_rules()
 await usability()
 print("FreeCell: %d checks, %d failures."%[checks,failures])
 quit(0 if failures==0 else 1)
