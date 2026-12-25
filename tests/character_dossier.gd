extends SceneTree
const Game=preload("res://scripts/game.gd")
const Actor=preload("res://scripts/actor.gd")
const Character=preload("res://scripts/dossier/character.gd")
var checks:=0
var failures:=0
class View:
 var game
 var body:Control
 var dossier_state:Dictionary={}
 func open_dossier(id:String)->void:
  assert(id=="character")
  for child in body.get_children():
   body.remove_child(child);child.queue_free()
  Character.build(self,body)
func _initialize()->void:_run.call_deferred()
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL character dossier: ",label)
func _run()->void:
 var view:=View.new()
 var game:=Game.new()
 view.game=game
 game.player=Actor.new()
 game.player.hp=51;game.player.max_hp=100
 game.inventory.armor=1
 game.damage_level=2;game.rate_level=3
 game.money=123;game.kills=9;game.elapsed=3665.
 game.jigota_charge.refill()
 view.body=Control.new();view.body.size=Vector2(904,354);root.add_child(view.body)
 view.open_dossier("character")
 await process_frame
 var d:=Character.read(game)
 check(d.hp==51 and d.max_hp==100 and d.armor==1,"reads player and inventory live")
 check(d.damage==66 and is_equal_approx(d.rate,.52/1.3),"reads combat modifiers")
 check(d.cash==123 and d.kills==9 and d.elapsed==3665.,"reads campaign records")
 check(d.speed==100 and d.charge_fraction>.99,"reads charge and speed")
 check(_contains(view.body,"51 / 100"),"health text")
 check(_contains(view.body,"1 / 4"),"armor text")
 var portrait:TextureRect=view.body.find_child("CharacterPortrait",true,false)
 check(is_instance_valid(portrait) and portrait.texture!=null,"real portrait")
 check(_inside(view.body),"vital bounds")
 var traits:Button=view.body.find_child("Character_traits",true,false)
 check(traits.size.y>=44.,"touch target")
 traits.pressed.emit();await process_frame
 check(_contains(view.body,"Боевая мощь") and _contains(view.body,"Подвижность") and _contains(view.body,"100%") and _contains(view.body,"66"),"traits and actual measured values")
 check(_contains(view.body,"Сила, ловкость и IQ как отдельные шкалы не измеряются."),"no fictitious IQ")
 check(_inside(view.body),"traits bounds")
 game.jigota_charge.expires_at=0.
 game.inventory.boost=20.
 view.open_dossier("character");await process_frame
 check(_contains(view.body,"110%"),"stacked tonic and spent charge")
 var records:Button=view.body.find_child("Character_records",true,false)
 records.pressed.emit();await process_frame
 check(_contains(view.body,"$123") and _contains(view.body,"9") and _contains(view.body,"1:01:05"),"records UI")
 check(_contains(view.body,"0.56 с"),"exhausted fire interval")
 check(_inside(view.body),"records bounds")
 var vital:Button=view.body.find_child("Character_vital",true,false)
 vital.pressed.emit();await process_frame
 check(_contains(view.body,"Исчерпана"),"exhausted indication")
 game.jigota_charge.refill()
 await create_timer(1.1).timeout
 check(not _contains(view.body,"Исчерпана"),"timer keeps real-time charge live")
 view.body.queue_free();game.player.free();game.player=null;game.work_board.free();game.free()
 await process_frame
 print("Character dossier ",checks-failures,"/",checks)
 quit(0 if failures==0 else 1)

func _contains(c:Control,s:String)->bool:
 for node in c.find_children("*","Label",true,false):
  if node.text==s:return true
 return false
func _inside(c:Control)->bool:
 for node in c.find_children("*","Control",true,false):
  if not c.get_global_rect().grow(1.).encloses(node.get_global_rect()):return false
 return true
