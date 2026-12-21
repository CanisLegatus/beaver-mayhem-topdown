extends SceneTree
# Standalone project harness; works on both baseline and candidate without modifying the project.
const Game=preload("res://scripts/game.gd")
const Store=preload("res://scripts/investigation/save_store.gd")
const Station=preload("res://scripts/transit/metro_station.gd")
const APP_PATH:="user://"
const FARE_FACT:="k.fare_receipt"
var bad:=0
func _initialize()->void:_run.call_deferred()
func check(ok:bool,what:String)->bool:
 print(("PASS " if ok else "FAIL ")+what)
 bad+=int(not ok)
 return ok
func read_slot(path:String)->Variant:
 var f:=FileAccess.open(path,FileAccess.READ)
 if f==null:return null
 return f.get_var(false)
func rss(label:String)->void:
 # Procfs status is a pseudo-file with nominal length zero. Read the
 # Godot process by its PID, never /proc/self of the printing child.
 var output:Array=[]
 var status:=OS.execute("cat",["/proc/%d/status"%OS.get_process_id()],output)
 var values:=PackedStringArray()
 if status==0 and not output.is_empty():
  for row:String in str(output[0]).split("\n"):
   if row.begins_with("VmRSS:") or row.begins_with("VmHWM:"):values.append(row.strip_edges())
 print("MEM ",label," "," ".join(values) if values.size()==2 else "unavailable")
func f9(game,marker_money:int,label:String)->bool:
 game.resume()
 var old_id:int=game.level.get_instance_id()
 # Make a legitimate unsaved mutation so a no-op cannot pass.
 game.money=marker_money+187
 rss(label+".before")
 var e:=InputEventKey.new();e.keycode=KEY_F9;e.pressed=true
 game._input(e)
 rss(label+".after")
 return game.level.get_instance_id()!=old_id and game.money==marker_money
func _run()->void:
 var args:=OS.get_cmdline_user_args()
 var flow:="";var fixture:=""
 for arg in args:
  if arg.begins_with("--qa-flow="):flow=arg.trim_prefix("--qa-flow=")
  if arg.begins_with("--qa-fixture="):fixture=arg.trim_prefix("--qa-fixture=")
 var storage:=OS.get_environment("XDG_DATA_HOME")
 if not check(OS.get_environment("WORLD30_ISOLATED_QA")=="1" and storage.begins_with("/tmp/beaver-dialogue-qa-") and fixture.begins_with("/tmp/beaver-dialogue-qa-") and flow in ["old-write","old-reload","candidate-migrate","candidate-reload","candidate-write","candidate-f9"],"isolated fixed-world namespace and valid flow"):
  quit(2);return
 var g:=Game.new();g.low_quality=true;root.add_child(g);g.sound.muted=true
 var deadline:=Time.get_ticks_msec()+150000
 while (g.level==null or g.mode=="loading") and Time.get_ticks_msec()<deadline:await process_frame
 if not check(g.level!=null and g.level.model.generation==12 and g.level.model.world_seed==60,"actual seed60 Gen12 world boot"):
  quit(2);return
 var m=g.level.model
 var slot:=Store.fixed_path_for(m)
 if not check(slot.begins_with(APP_PATH) and not FileAccess.file_exists(slot),"normal Store slot did not exist before fixture import"):
  quit(2);return
 var count:int=m.investigation.people.size()
 m=null # Test must not retain an extra live model during the real load.
 var store:=Store.new()
 var raw:Variant=null
 if flow=="old-write":
  if not check(store.save_game(g)==OK,"native baseline Store.save_game"):quit(1);return
  var base=read_slot(slot)
  check(base is Dictionary and not base.has("social_dialogue"),"old fixture genuinely lacks dialogue payload")
  check(DirAccess.copy_absolute(ProjectSettings.globalize_path(slot),fixture)==OK,"baseline fixture staged")
 elif flow!="candidate-write":
  if not check(DirAccess.copy_absolute(fixture,ProjectSettings.globalize_path(slot))==OK,"private fixture copied to the real normal path"):quit(1);return
  raw=read_slot(slot)
  check(raw is Dictionary and raw.has("social_dialogue")==(flow=="candidate-reload"),"expected old/new save payload")
  print("ENTER_STOCK_LOAD flow=",flow," residents=",count)
  if flow in ["old-reload","candidate-f9"]:
   if not check(f9(g,int(raw.money),flow+".legacy"),"physical F9 input replaced the actual fixed world and restored money"):quit(1);return
  else:
   var rc:=store.load_game(g,slot)
   if not check(rc==OK,"completed full unmodified Store.load_game: "+str(rc)):quit(1);return
  # The discarded old scene queued for deletion by the normal loader must
  # drain naturally before testing the next ordinary interaction.
  await process_frame;await process_frame
  check(g.level.model.investigation.people.size()==count and Store.fixed_path_for(g.level.model)==slot,"fixed roster and slot preserved")
 if flow.begins_with("candidate"):
  var dialogue=g.get("social_dialogue")
  if not check(dialogue!=null and dialogue.sources.has("event/e.metro_fare"),"production corpus and paid source installed by Game"):
   quit(1);return
  if flow in ["candidate-migrate","candidate-write","candidate-f9"]:
   check(not dialogue.known.has(FARE_FACT),"fresh or legacy session has no unearned fare fact")
   var train:=Station.new();train.game=g;train.line={"id":"qa-paid-fare"};train.pose=Vector2(-3.55,-1.23)
   g.money=0;train._interact()
   check(not train.ticket and not dialogue.known.has(FARE_FACT),"failed real fare grants nothing")
   g.money=16;train._interact()
   var learned=dialogue.snapshot()
   check(train.ticket and g.money==8 and dialogue.known.has(FARE_FACT),"successful real fare debit grants fact")
   train._interact()
   check(g.money==8 and dialogue.snapshot()==learned,"one debit and grant, no second grant")
   for spare in [train.gallery.platform,train.gallery.station_atelier.holder,train.gallery.station_art.near,train.gallery.station_art.far,train.gallery.station_art.entrance]:
    if is_instance_valid(spare) and spare.get_parent()==null:train.add_child(spare)
   train.free()
   var path:=fixture+".vnext"
   check(store.save_game(g)==OK,"full normal Store writes new saved fact")
   var after=read_slot(slot)
   check(after is Dictionary and after.get("social_dialogue")==learned,"native save encodes the recorded snapshot")
   check(DirAccess.copy_absolute(ProjectSettings.globalize_path(slot),path)==OK,"vnext fixture staged")
   if flow=="candidate-f9":
    dialogue.restore({}) # Unsaved state mutation: the normal saved block must restore.
    print("ENTER_STOCK_F9_NEW residents=",count)
    if not check(f9(g,int(after.money),"candidate.same_game_new"),"same Game/F9 replaced the world and restored money from new slot"):quit(1);return
    check(g.social_dialogue.known.has(FARE_FACT) and g.social_dialogue.snapshot()==learned,"same Game F9 restores exactly the actually paid fact")

  else:
   check(dialogue.known.has(FARE_FACT) and dialogue.snapshot()==raw.social_dialogue,"full native restore kept the actual recorded fact")
 g.queue_free();await process_frame;await process_frame
 print("FIXED_DIALOGUE_QA ",flow," failures=",bad)
 quit(0 if bad==0 else 1)
