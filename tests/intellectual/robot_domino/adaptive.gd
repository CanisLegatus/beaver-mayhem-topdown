extends SceneTree
const G=preload("res://scripts/intellectual/robot_domino/provider.gd")
const R=preload("res://scripts/intellectual/robot_domino/robot.gd")
func _initialize():
 var cases=JSON.parse_string(FileAccess.get_file_as_string("res://assets/intellectual/robot_domino/adaptive_exercises.json"))
 var checks=0;var fails=0;var paths={};var programs={}
 for c:Dictionary in cases:
  var s=G.new_game("programmable_robot",c.variant,1,c.options)
  if s.is_empty():print("BAD INIT ",c.id);fails+=1;checks+=1;continue
  s=G.apply_action(s,{"type":"run","id":"run"}).state
  var reads={};var branches={};var bumps=0;var jumps_taken=0;var jumps_skipped=0
  for i in range(15000):
   if not s.running:break
   var checking=s.wait==0 and s.pc<s.code.size()
   var old_pc:int=s.pc;var old_op:String=s.code[s.pc].op if checking else ""
   if checking:
    var op=s.code[s.pc].op
    if op=="READ":reads[s.code[s.pc].args[1]]=true
    if op in ["JZ","JNZ","JL","JG"]:branches[s.pc]=true
   s=G.apply_action(s,{"type":"tick","count":1}).state
   if old_op in ["JZ","JNZ","JL","JG"]:
    if s.pc==old_pc+1:jumps_skipped+=1
    else:jumps_taken+=1
   bumps+=int(s.io.BUMPER)
  var ok=s.status=="won" and not reads.is_empty() and not branches.is_empty() and bumps==0 and jumps_taken>0 and jumps_skipped>0
  if c.id.begins_with("line"):ok=ok and s.line_samples>=15
  paths[c.id]=s.covered.duplicate();programs[c.id]=c.options.program
  print(c.id," ",s.status," @ ",s.x,",",s.z," clock ",s.clock," samples ",s.line_samples," bumps ",bumps," ",s.fault)
  checks+=1;if not ok:fails+=1
 for label in ["maze","avoid","line"]:
  checks+=1
  if programs.get(label+"_original")!=programs.get(label+"_changed") or paths.get(label+"_original")==paths.get(label+"_changed"):fails+=1
 # Every exact executable exercise in the checked fixture must appear in the book.
 var book_data=JSON.parse_string(FileAccess.get_file_as_string("res://assets/books/intellectual/programmable_robot.json"))
 for c in cases:
  var matched=false
  for ch in book_data.chapters:
   for p in ch.pages:
    var e=p.get("exercise",{})
    if e.get("variant")==c.variant and e.get("options")==c.options:matched=true
  checks+=1
  if not matched:fails+=1
 print("ADAPTIVE ",checks-fails,"/",checks);quit(int(fails>0))
