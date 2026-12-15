extends SceneTree
# Projection checks don't need permission to open a display server.
const Rules=preload("res://scripts/jobs/freecell.gd")
const Table=preload("res://scripts/jobs/freecell_table.gd")
var checks:=0
var failures:=0
func _initialize()->void:_run.call_deferred()
func check(ok:bool,what:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: ",what)
func cast(table,world:Vector3)->Vector2:
 return table.camera.unproject_position(world)*table.table_hit.size/Vector2(table.viewport.size)
func bounds(table,node:VisualInstance3D)->Rect2:
 var a:=node.get_aabb()
 var min_at:=Vector2(INF,INF);var max_at:=Vector2(-INF,-INF)
 for i in range(8):
  var p:=cast(table,node.global_transform*a.get_endpoint(i))
  min_at=min_at.min(p);max_at=max_at.max(p)
 return Rect2(min_at,max_at-min_at)
func cascade()->Dictionary:
 var state:=Rules.empty_state(7)
 var descending:Array=[]
 for r in range(13,0,-1):
  descending.append((0 if r%2==1 else 1)*13+r-1)
 var other:Array=[]
 for i in range(52):
  if i not in descending:other.append(i)
 state.cols[0]=other.slice(0,6)+descending
 other=other.slice(6)
 for i in range(other.size()):state.cols[i%7+1].append(other[i])
 return state
func _run()->void:
 var state:=cascade()
 check(state.cols[0].size()==19 and Rules.valid(state),"deepest playable stack from a 7-card initial column")
 for width in [960,1200]:
  root.size=Vector2i(width,540)
  var table=Table.new()
  table.setup(state,func(_action):pass,width==1200)
  table.position=Vector2((width-960)/2.0,0)
  root.add_child(table)
  await process_frame;await process_frame
  var minimum_gap:=INF
  var min_rank_height:=INF
  var table_rect:=Rect2(Vector2.ZERO,table.table_hit.size)
  for column in range(8):
   var pile:Array=state.cols[column]
   for i in range(pile.size()):
    var card:MeshInstance3D=table.card_nodes[pile[i]]
    var label:Label3D=card.get_meta("rank_plate")
    var label_box:=bounds(table,label)
    var card_box:=bounds(table,card)
    check(table_rect.encloses(card_box),"%d px layout: complete physical card within table viewport, col %d row %d"%[width,column,i])
    check(label_box.size.x>1.0 and label_box.size.y>1.0 and card_box.grow(.7).encloses(label_box),"%d px layout: physical rank glyph stays within its own card"%width)
    var hit:=table._pick(label_box.get_center())
    check(hit==Vector2i(column,i),"%d px layout: touching projected rank picks the intended row, col %d row %d"%[width,column,i])
    min_rank_height=minf(min_rank_height,label_box.size.y)
    if i+1>=pile.size():continue
    var next:MeshInstance3D=table.card_nodes[pile[i+1]]
    var next_box:=bounds(table,next)
    var gap:=next_box.position.y-label_box.end.y
    minimum_gap=minf(minimum_gap,gap)
    check(gap>=.10,"%d px layout: rank not covered by the next card at col %d row %d (%.3fpx)"%[width,column,i,gap])
  print("%d x 540: minimum physical rank height %.2fpx, minimum clearance %.2fpx"%[width,min_rank_height,minimum_gap])
  table.queue_free();await process_frame
 print("Guard table projection: %d checks, %d failures."%[checks,failures])
 quit(1 if failures>0 else 0)
