extends SceneTree
# Isolated mixer test; the Game's real FreeCell/Durak entry remains covered by
# tests/guard_drink_sound.gd and the guard/durak scene integration tests.
const Layer=preload("res://scripts/jobs/guard_sound.gd")
const Drink=preload("res://scripts/jobs/guard_drink_sound.gd")

class Owner extends Control:
 var receipt_sent:=false
 # The live warning cue has always selected only audible rush thieves
 # since visitor styles were added. Use a valid rolled watch, not a legacy
 # dictionary that the production mixer correctly interprets as steady.
 var night:=preload("res://tests/guard_raid_fixture.gd").with_visit_after_opening(142)
 signal guard_power_changed(enabled:bool)
 var attention:=preload("res://scripts/jobs/guard_attention.gd").new()
 func _init()->void:attention.setup(night)
 var yard:=Yard.new()
 var camera:=Camera3D.new()
 var zhuchka_link:=Link.new()
 var durak_panel:Control
class Link extends Node:
 signal performance_cue(cue:StringName,strength:float)
class Yard extends Node3D:
 var traffic:=Node3D.new()
class Page extends Node:
 var page:="shift"
 var board:Node
class Board extends Node:
 var game:Node
class Game extends Node:
 var mode:="jobs"
 var sound:Node
class Mix extends Node:
 var muted:=false

var failures:=0
func check(ok:bool,msg:String)->void:
 if not ok:failures+=1;printerr("FAIL: ",msg)

func _initialize()->void:_test.call_deferred()

func _test()->void:
 var page:=Page.new();root.add_child(page)
 var board:=Board.new();page.add_child(board);page.board=board
 var game:=Game.new();board.add_child(game);board.game=game
 var mix:=Mix.new();game.add_child(mix);game.sound=mix
 var table:=Owner.new();page.add_child(table)
 table.add_child(table.yard);table.yard.add_child(table.yard.traffic);table.yard.traffic.hide()
 table.add_child(table.camera);table.add_child(table.zhuchka_link)
 var layer:=Layer.new();table.add_child(layer);layer.setup(table);layer.set_process(false)
 var count:=AudioServer.get_bus_count()
 for bank:String in ["card_slap","dog_guard","dog_content","dog_bark","road_car"]:
  var last:AudioStream
  for i in 12:
   var clip:=layer._pick_clip(bank)
   check(clip!=null and clip!=last,"stream present and changes: "+bank)
   last=clip
 var drink:=Drink.new();table.add_child(drink)
 for id:StringName in [&"boil",&"pour",&"sip"]:
  var last_pitch:=0.
  for i in 8:
   var choice:=drink._variation(id)
   check(choice!=last_pitch and absf(choice-1.)<.05,"timbre changes: "+id)
   last_pitch=choice
 layer.card_contact();check(layer.cards.playing,"card contact")
 layer._dog_performance(&"pet",1.)
 check(layer.dog_voice.playing and "dog_content" in layer.dog_voice.stream.resource_path,"affection")
 layer.dog_voice.stop();layer.cue("warning")
 check(layer.dog_voice.playing and "dog_guard" in layer.dog_voice.stream.resource_path,"warning growl")
 layer.dog_voice.stop();layer._dog_performance(&"card_bark",1.)
 check("dog_bark" in layer.dog_voice.stream.resource_path,"victory bark")
 table.yard.traffic.position=Vector3(-12.,0.,-12.);table.yard.traffic.show()
 layer._update_traffic(.25)
 var first:=layer.traffic_voice.stream
 var approach_db:=layer.traffic_voice.volume_db
 check(layer.traffic_voice.playing and layer.traffic_pan.pan<-.2,"car enters on left")
 table.yard.traffic.position.x=0;layer._update_traffic(.25)
 check(layer.traffic_voice.volume_db>=approach_db,"source envelope is not darkened at closest point")
 table.yard.traffic.position.x=12.;layer._update_traffic(.25)
 check(layer.traffic_pan.pan>.2,"receding on right")
 table.yard.traffic.hide();layer._update_traffic(.1)
 check(not layer.traffic_voice.playing,"no phantom car")
 table.yard.traffic.show();layer._update_traffic(.1)
 check(first!=layer.traffic_voice.stream,"second car uses another motor")
 mix.muted=true;layer._process(.01)
 check(not layer.cards.playing and not layer.traffic_voice.playing and not layer.dog_voice.playing,"mute")
 page.queue_free()
 for _cleanup in 6:
  OS.delay_msec(30)
  await process_frame
 check(AudioServer.get_bus_count()==count-2,"both private buses released")
 print("Guard shift Foley mixer: failures=",failures)
 quit(1 if failures else 0)
