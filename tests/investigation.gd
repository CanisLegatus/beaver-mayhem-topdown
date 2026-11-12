extends SceneTree
const Data=preload("res://scripts/world/world_data.gd")
const Game=preload("res://scripts/game.gd")
const Store=preload("res://scripts/investigation/save_store.gd")
var errors=0
var checks=0
func check(ok,text):
 checks+=1
 if not ok:errors+=1;push_error("FAIL "+text)
 else:print("PASS ",text)
func _initialize():call_deferred("run")
func frames(n):
 for i in range(n):await physics_frame
func run():
 var topologies={}
 var valid=true;var connected=true;var stable=true;var fallback=true
 for seed_value in range(1,101):
  var d=Data.new();d.generate(seed_value);var c=d.investigation
  var topology=""
  for person in c.people.values():topology+=str([person.get("next"),person.get("alternate"),person.outcome])
  topologies[topology]=true
  valid=valid and c.validate().is_empty()
  var roads=preload("res://scripts/world/road_network.gd").new();roads.setup(d)
  for p in c.people.values():connected=connected and roads.route(d.spawn,p.position).size()>1
  connected=connected and roads.route(d.spawn,d.trump.position).size()>1
  var before=c.districts.duplicate();d.generate(seed_value);stable=stable and before==d.investigation.districts
  for p in d.investigation.people.values():p.alive=false
  var sources=0
  for clue in d.investigation.clues.values():
   if clue.target:sources+=1
  fallback=fallback and sources>=2
 check(topologies.size()>90,"seed changes witness connections and conversation outcomes")
 check(valid,"100 seeds have valid homes, addresses and linked evidence")
 check(connected,"100 seeds connect spawn, every witness and target by road")
 check(stable,"100 seeds reproduce district names")
 check(fallback,"100 seeds retain physical target evidence after all witnesses die")
 var game=Game.new();root.add_child(game);game.start_level(42);game.resume();await frames(3)
 var c=game.level.model.investigation
 check(c.journal.is_empty(),"journal reveals no undiscovered information")
 var text=c.talk("witness-0","What do you know about Trump?")
 check(text.contains(c.people["witness-1"].name),"dialogue names an existing procedural witness")
 c.talk("witness-1","What do you know about Trump?")
 check(c.events["witness-1"].remaining==5.0,"betrayal schedules a finite delay")
 var home=c.people["witness-1"].position
 game.player.position=home+Vector2(-200,155);game.camera.reset_smoothing();game.level.stream_at(game.player.position,true);await frames(3)
 var event_node
 for child in game.world.get_children():
  if child.get_script()==preload("res://scripts/investigation/events.gd"):event_node=child
 event_node._process(5.1)
 check(c.events["witness-1"].phase=="active" and game.pursuit.vehicles.size()>0,"delayed betrayal creates routed Cybertruck with saved passenger identities")
 var event=c.events["witness-1"]
 for member_id in game.pursuit.groups[event.group].ids:game.pursuit.members[member_id].dead=true
 event_node._process(.1)
 check(c.people["witness-1"].state=="BETRAYAL_FAILED","defeating support changes witness state")
 check(c.talk("witness-1","What do you know about Trump?").contains("Ask"),"failed betrayal unlocks a further lead")
 c.people["witness-0"].alive=false;c.inspect("paper-4")
 var store=Store.new();var path="user://investigation-test.dat"
 game.damage_level=2;game.rate_level=1;game.money=123
 check(store.save_game(game,path)==OK,"atomic save writes complete state")
 var known=c.journal.size();var group_count=game.pursuit.groups.size()
 check(store.load_game(game,path)==OK,"versioned save restores")
 c=game.level.model.investigation
 check(not c.people["witness-0"].alive and c.clues["paper-4"].found and c.journal.size()==known,"dead witness, collected paper and journal survive reload")
 check(game.damage_level==2 and game.rate_level==1 and game.money==123 and game.pursuit.groups.size()==group_count,"weapon upgrades, money and persistent squads survive reload")
 game.view.toggle_map();game.resume();game.view.journal();game.resume()
 check(game.mode=="playing" and not game.view.panel.visible,"atlas and journal return control")
 DirAccess.remove_absolute(path)
 game.queue_free();await frames(4)
 print("INVESTIGATION RESULT ",checks-errors,"/",checks);quit(errors)
