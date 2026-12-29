extends SceneTree
const Deck=preload("res://scripts/cards/shared/deck.gd")
const Reg=preload("res://scripts/cards/shared/registry.gd")
const Session=preload("res://scripts/cards/shared/session.gd")
const Stats=preload("res://scripts/cards/shared/stats.gd")
const Face=preload("res://scripts/cards/shared/card_face.gd")
const Worker=preload("res://scripts/cards/shared/async_jobs.gd")
var checks:=0
var fails:=0
func ck(ok:bool,what:String)->void:
 checks+=1
 if not ok:fails+=1;printerr("FAIL CORE ",what)
func _initialize()->void:_test.call_deferred()
func _test()->void:
 for size:int in [32,36,52,104]:
  for seed_value:int in [-31,0,1,42,2147483647]:
   var deck:=Deck.shuffled(size,seed_value)
   ck(Deck.valid_deck(deck,size) and deck==Deck.shuffled(size,seed_value),"valid reproducible deck %d %d"%[size,seed_value])
   ck(deck!=Deck.shuffled(size,seed_value+1),"different seeded deck")
 ck(not Deck.valid_deck([0,0],32) and Deck.rank(52)==1 and Deck.suit(65)==1,"card identity and duplicate validation")
 ck(Deck.daily_seed("freecell","classic","2026-12-29")==Deck.daily_seed("freecell","classic","2026-12-29") and Deck.daily_seed("freecell","classic","2026-12-30")!=Deck.daily_seed("freecell","classic","2026-12-29"),"daily stable by UTC date")
 var all:=Reg.descriptors();print("CORE PROVIDERS ",all.size())
 ck(all.size()==17,"real providers discoverable")
 var profile:=Stats.fresh()
 for row:Dictionary in all:
  var id:String=row.id;var variant:String=row.variants[0].id
  var a:=Session.new()
  ck(a.start(id,variant,61,{"mode":"random"},Stats.allocate(profile)),"start actual provider "+id+" "+a.failure)
  if a.data.is_empty():continue
  var snapshot:=a.snapshot();var copy:=Session.new()
  ck(copy.restore(bytes_to_var(var_to_bytes(snapshot))) and copy.snapshot()==snapshot,"resume real state "+id)
  var original:=a.snapshot()
  ck(not a.apply_human({"type":"invalid","id":"invalid"}) and a.snapshot()==original,"invalid action atomic "+id)
  var view:=a.observe(a.active_seat())
  ck(not view.is_empty(),"actual provider view "+id)
  var actions:Array=view.get("actions",[])
  if not actions.is_empty() and a.active_seat()==0:
   ck(a.apply_human(actions[0]),"legal action "+id+" "+a.failure)
   if row.players==1 and a.playing():ck(a.undo() and a.data.state==snapshot.state,"undo without redeal "+id)
 var a:=Session.new();ck(a.start("freecell","classic",42,{"mode":"daily","date":"2026-12-29"},1),"daily start")
 var b:=Session.new();ck(b.start("freecell","classic",99,{"mode":"daily","date":"2026-12-29"},2) and a.data.state==b.data.state,"same daily deal")
 var face:=Face.make(0,false);root.add_child(face);face.size=Vector2(70,98);await process_frame
 ck(face.card_id==0 and not face.down,"card renderer real face")
 face.flip_to(52,true);await create_timer(.35).timeout;ck(face.down and face.card_id==52,"actual flip animation")
 var worker:=Worker.new();root.add_child(worker)
 var provider:=Reg.provider_for("freecell");var answer:Array=[]
 worker.completed.connect(func(_ticket:int,_kind:String,result:Variant):answer.append(result))
 ck(worker.launch(provider,"suggest",[a.data.state.duplicate(true),0],"hint")>=0,"worker accepts bounded hint")
 while worker.busy():await process_frame
 ck(answer.size()==1 and answer[0] is Dictionary,"worker completes asynchronously")
 print("CARDS CORE ",checks-fails,"/",checks)
 quit(int(fails>0))
