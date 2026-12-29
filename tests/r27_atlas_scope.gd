extends SceneTree
# Query by lot owner cells (not physical door buckets) including empty, false
# exploration flags, all lots, and out-of-order legacy/synthetic map layouts.
const Portals=preload("res://scripts/interiors/portals.gd")
const Pack=preload("res://scripts/world/fixed_world_pack.gd")
const World=preload("res://scripts/world/world_data.gd")
var checks:=0
var bad:=0
func check(ok:bool,what:String):
 checks+=1
 if not ok:bad+=1;printerr("FAIL ",what)
func run_cases(reg,rows:Array,cells:Dictionary,kinds:Array):
 var truth:Array=rows.filter(func(r):return cells.get(r.cell,false))
 check(reg.query(kinds,[],Vector2.INF,INF,cells)==truth,"lot-cell subset and deterministic order")
func _initialize():
 var m:=World.new()
 var pack:=Pack.new()
 if not pack.open_into(m):quit(2);return
 var p:=Portals.new()
 p.setup(m)
 var kinds:=["shop","police","hospital","civil_admin"]
 var rows:=p.query(kinds)
 var all:={}
 for r:Dictionary in rows:all[r.cell]=true
 var known:={Vector2i(-1,0):true,Vector2i(1,-2):true,Vector2i(m.chunk_count,0):true}
 var sampled:=[]
 for i in rows.size():
  if i%maxi(1,rows.size()/25)==0:sampled.append(rows[i].cell)
 for c:Vector2i in sampled:
  known[c]=true
  run_cases(p,rows,known,kinds)
 run_cases(p,rows,{},kinds)
 run_cases(p,rows,all,kinds)
 for c in sampled:known[c]=false
 run_cases(p,rows,known,kinds)
 p._refs_in_order=false
 run_cases(p,rows,all,kinds)
 run_cases(p,rows,{rows[0].cell:true},kinds)
 var lot_cell:=Vector2i.ZERO
 m.chunks[lot_cell]={"buildings":[{"type":"shop","rect":Rect2(40,770,120,110)}]}
 p.setup(m)
 var cross:=p.at("building-0-0-0")
 var address_cell:=Vector2i((Vector2(cross.door)/800.).floor())
 check(address_cell!=lot_cell,"fixture crosses door bucket")
 check(p.query(kinds,[],Vector2.INF,INF,{lot_cell:true}).has(cross),"owner-cell exploration shows cross-border shop")
 check(not p.query(kinds,[],Vector2.INF,INF,{address_cell:true}).has(cross),"door bucket alone does not grant discovery")
 # Original nonfixed worlds do not have a packed lot ref index.
 var eager:=Portals.new()
 m.world_pack=null;eager.setup(m);m.world_pack=pack
 var eager_rows:=eager.query(kinds)
 run_cases(eager,eager_rows,all,kinds)
 run_cases(eager,eager_rows,{lot_cell:true},kinds)
 run_cases(eager,eager_rows,{address_cell:true},kinds)
 run_cases(eager,eager_rows,{},kinds)
 print("R27_ATLAS_SCOPE ",checks-bad,"/",checks," records=",rows.size()," page reads=",pack.page_reads)
 quit(1 if bad else 0)
