extends SceneTree
const Game=preload("res://scripts/game.gd")
const Presentation=preload("res://scripts/investigation/presentation.gd")
var checks=0
var failures=0
func check(ok:bool,message:String):
 checks+=1
 if ok:print("PASS ",message)
 else:failures+=1;push_error("FAIL "+message)
func _initialize():run.call_deferred()
func presentation(game,cell:Vector2i):
 var chunk=game.level.loaded.get(cell)
 if chunk:
  for child in chunk.get_children():
   if child.get_script()==Presentation:return child
 return null
func frames(n:int):
 for i in n:await process_frame
func run():
 var game=Game.new();root.add_child(game);game.start_level(42);game.resume();game.sound.muted=true;game.immortal=true
 game.player.set_physics_process(false)
 var c=game.level.model.investigation
 var clue=c.clues["paper-0"]
 var cell:Vector2i=clue.cell
 var position:Vector2=clue.position
 game.player.position=position+Vector2(0,125)
 game.level.stream_at(game.player.position,true)
 await frames(3)
 var site=presentation(game,cell)
 check(site!=null and not site.is_processing(),"witness presenter remains without ground markers or per-frame prompts")
 game.player.position=position
 await frames(3)
 game.interact()
 check(not clue.found and not c.journal.has(clue.id),"ordinary interact does not inspect a legacy ground clue")
 var restored=clue.duplicate(true);restored.found=true
 c.restore({"clues":{clue.id:restored}})
 check(c.clues[clue.id].found and not site.is_processing(),"legacy save state restores but does not reactivate presentation")
 c.journal.clear()
 c.record(String(clue.id),"OBSOLETE_PAPER_FIXTURE","Confirmed")
 game.resume()
 game.view.journal()
 var visible_text:=""
 for label:Label in game.view.panel.find_children("*","Label",true,false):visible_text+=label.text
 check(c.journal.has(clue.id) and not visible_text.contains("OBSOLETE_PAPER_FIXTURE") and visible_text.contains("Ask residents about Trump"),"old papers stay save-compatible but are not shown as leads")
 check(not c.address("witness-0").contains("lot ") and not c.target_description().contains("lot "),"witness and target directions refer to districts rather than retired lot signage")
 game.queue_free();await frames(4)
 print("INVESTIGATION REDRAW RESULT ",checks-failures,"/",checks)
 quit(failures)
