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
 var quiet=0
 for key in game.level.loaded:
  var thumbnail=presentation(game,key)
  if thumbnail and thumbnail.local_clues.is_empty() and not thumbnail.is_processing():quiet+=1
 check(quiet>0,"road signs without live evidence have no frame process")
 check(site!=null and site.is_processing() and position in site.local_clues and site.inspect_prompts.is_empty(),"live road evidence has its original position, with prompt inactive outside range")
 if site==null:
  game.queue_free();await frames(3);quit(1);return
 game.player.position=position+Vector2(0,95)
 await frames(3)
 check(site.local_clues[site.inspect_prompts[0]]==position if not site.inspect_prompts.is_empty() else false,"entering 100-unit prompt range displays the correct clue")
 game.player.position=position+Vector2(0,100)
 await frames(3)
 check(site.inspect_prompts.is_empty(),"exact range boundary clears the prompt")
 game.player.position=position
 await frames(3)
 game.interact()
 check(game.mode=="notice" and clue.found and position not in site.local_clues,"real interaction collects evidence and redraws immediately even as notice pauses play")
 var restored=clue.duplicate(true);restored.found=false
 c.restore({"clues":{clue.id:restored}})
 check(position in site.local_clues and site.is_processing(),"restoring uncollected data reactivates the correct presentation")
 var destination:Vector2i=cell+Vector2i(1,0) if game.level.loaded.has(cell+Vector2i(1,0)) else cell+Vector2i(-1,0)
 var destination_site=presentation(game,destination)
 restored.cell=destination
 restored.position=Vector2(destination)*800+Vector2(445,435)
 c.restore({"clues":{clue.id:restored}})
 check(destination_site!=null and restored.position in destination_site.local_clues and position not in site.local_clues,"moving evidence invalidates both loaded chunks")
 game.queue_free();await frames(4)
 print("INVESTIGATION REDRAW RESULT ",checks-failures,"/",checks)
 quit(failures)
