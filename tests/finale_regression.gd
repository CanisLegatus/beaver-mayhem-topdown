extends SceneTree
# Original target/story flow independent of the new dialogue and clue mechanics.
const Game=preload("res://scripts/game.gd")
var bad:=0
func _initialize()->void:_run.call_deferred()
func check(ok:bool,what:String)->bool:
 print(("PASS " if ok else "FAIL ")+what)
 bad+=int(not ok)
 return ok
func _run()->void:
 var g:=Game.new();root.add_child(g);g.start_level(42);g.resume();g.sound.muted=true
 await physics_frame;await physics_frame
 var story=g.level.model.investigation
 for person in story.people.values():person.alive=false
 check(not story.found and not story.clues["paper-6"].found,"target quest and ground clue untouched")
 var target:Vector2=g.trump.position
 g.player.position=target+Vector2(0,40);g.level.stream_at(target,true)
 g.interact()
 if not check(story.found and g.mode=="comic" and g.finale.page==0,"normal E-equivalent ignores dialogue gate and opens original comic"):quit(1);return
 var panel_count:int=g.finale.SCRIPTS[g.finale.script_index].size()
 for page in panel_count:
  if not check(g.mode=="comic" and g.finale.page==page,"actual comic page "+str(page)):quit(1);return
  var found:=false
  for child in g.view.panel.get_children():
   if child is Button and (child.text.begins_with("NEXT PANEL") or child.text.begins_with("WATCH HIM FLY")):
    child.pressed.emit();found=true;break
  if not check(found,"next real comic control"):quit(1);return
 if not check(g.mode=="cutscene" and is_instance_valid(g.finale.car),"comic opens original Roadster finale"):quit(1);return
 g.finale.set_process(false)
 for i in 144:g.finale._process(.05)
 check(g.mode=="victory" and g.strategy.state.achievements.get("roadster",false),"original Roadster achievement and victory screen")
 g.queue_free();await physics_frame;await physics_frame
 print("FINAL_DIALOGUE_REGRESSION failures=",bad)
 quit(0 if bad==0 else 1)
