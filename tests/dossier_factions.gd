extends SceneTree
const UI=preload("res://scripts/dossier/factions.gd")
const State=preload("res://scripts/strategy/world_state.gd")
class FakeGame:
 var strategy:Dictionary={"state":State.new()}
 var money:=300
 var admin:=false
 func can_issue_civic_orders()->bool:return admin
class Fixture:
 var game=FakeGame.new()
 var dossier_state:Dictionary={}
 var body:Control
 func open_dossier(key:String)->void:
  assert(key=="factions")
  for n in body.get_children():
   body.remove_child(n);n.queue_free()
  UI.build(self,body)
var fixture:=Fixture.new()
var count:=0
var failed:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
 count+=1
 if not ok:failed+=1;printerr("FAIL: ",label)
func button(value:String)->Button:
 for n in fixture.body.find_children("*","Button",true,false):
  if n.name==value or n.text==value:return n
 return null
func labels(needle:String)->bool:
 for n in fixture.body.find_children("*","Label",true,false):
  if needle in n.text:return true
 return false
func run()->void:
 fixture.body=Control.new();fixture.body.size=Vector2(904,354);root.add_child(fixture.body)
 var s=fixture.game.strategy.state
 for f in s.FACTIONS:
  s.factions[f]={"cash":650.}
  if not s.reputation.has(f):s.reputation[f]=0;s.trust[f]=0;s.fear[f]=0
 s.territories={"zone-1-2":{"id":"zone-1-2","owner":"beaver","garrison":11,"status":"Secure","buildings":{}},"frontier":{"id":"frontier","owner":"beaver","garrison":90,"status":"Secure","buildings":{}}}
 s.operations={"test-march":{"faction":"beaver","purpose":"reinforce","target":"zone-1-2","status":"Traveling","soldiers":[1,2,3]},"test-old":{"faction":"beaver","purpose":"reinforce","target":"zone-1-2","status":"Completed","soldiers":[1]}}
 s.treaties[s.pair("beaver","outcast")]={"kind":"Ceasefire","until":60}
 s.treaties[s.pair("beaver","spacex")]={"kind":"Alliance","until":60}
 fixture.open_dossier("factions")
 await process_frame
 check(button("Faction_beaver")!=null and button("Faction_outcast")!=null,"all four selectable factions")
 check(labels("Районы 1") and labels("Гарнизоны 11"),"real ownership counts omit frontier")
 check(labels("В пути бойцов: 3"),"only active reinforcement counted")
 check(labels("Союз") and labels("Перемирие") and labels("Война"),"actual inter-faction war, truce and alliance")
 check(labels("Заключить договор можно") and button("Переговоры")==null,"read-only outside administration")
 button("Faction_spacex").pressed.emit()
 check(fixture.dossier_state.faction_selected=="spacex" and labels("враждебность"),"select updates actual player standing")
 s.civic_enabled=true;s.civic_dispatch_ready=true;fixture.open_dossier("factions")
 check(labels("нейтралитет") and not labels("враждебность"),"civic standing does not masquerade as war")
 fixture.game.admin=true;button("Faction_beaver").pressed.emit()
 button("Переговоры").pressed.emit()
 check(button("Offer_0")!=null and button("SignTreaty")==null,"can inspect options without signing")
 button("Offer_3").pressed.emit()
 check(button("SignTreaty").disabled and labels("Репутация ≥ 45"),"unqualified alliance blocked by simulation")
 button("Offer_2").pressed.emit()
 check(not button("SignTreaty").disabled and fixture.game.money==300,"proposal doesn't charge")
 fixture.game.money=5;fixture.open_dossier("factions")
 check(button("SignTreaty").disabled and labels("Не хватает денег"),"insufficient funds clearly blocked")
 fixture.game.money=300;s.time=301;fixture.open_dossier("factions")
 check(button("SignTreaty").disabled and labels("Предложение истекло"),"expired proposal visibly blocked")
 button("Offer_2").pressed.emit();button("SignTreaty").pressed.emit()
 check(s.has_agreement("beaver","Military Access") and s.access("player","beaver"),"signed actual treaty and terrain access")
 check(fixture.game.money==230 and is_equal_approx(s.factions.beaver.cash,720.),"simulated fee charged exactly once")
 check(labels("Договор подписан") and labels("Право прохода"),"success returns to current dossier with active agreement")
 s.time=3000;fixture.open_dossier("factions")
 check(labels("Нет действующих соглашений"),"expired treaty not presented as active")
 for n in fixture.body.find_children("*","Button",true,false):
  check(n.size.y>=44.,"touch target "+n.name)
 print("Faction dossier ",count-failed,"/",count)
 quit(1 if failed>0 else 0)
