extends SceneTree
# Real map and menu nodes with the administration authorization set by a fixture.
# The separate civic_services_playthrough covers physical entrance/counter routing.
const Game=preload("res://scripts/game.gd")
var g
var count:=0
var failed:=0
func _initialize():run.call_deferred()
func check(ok:bool,label:String):
 count+=1
 if not ok:failed+=1;printerr("FAIL strategy dossier: ",label)
func button(needle:String)->Button:
 for n in g.view.panel.find_children("*","Button",true,false):
  if needle in n.text or n.name==needle:return n
 return null
func frames(n:=3):
 for i in n:await process_frame
func run():
 root.size=Vector2i(960,540)
 g=Game.new();root.add_child(g);await frames()
 g.start_level(42,8);g.resume();g.sound.muted=true
 g.world.process_mode=Node.PROCESS_MODE_DISABLED;g.set_process(false);g.set_physics_process(false)
 var s=g.strategy.state
 var area={}
 for sector in g.level.model.civic_sites.values():
  if sector.has("civil_admin"):area=sector;break
 check(not area.is_empty(),"campaign has administration")
 if area.is_empty():quit(1);return
 var id:String=area.civil_admin.province
 g.view.toggle_map();await frames()
 var ui=g.view.strategy_view
 ui.select_map_province(id);await frames()
 check("Гарнизон" in ui.live_label.text and "Подкрепления" in ui.live_label.text and not "Технологии" in ui.live_label.text,"concise map maintains ownership and reinforcements")
 button("ProvinceDetails").pressed.emit()
 check("Технологии" in ui.live_label.text,"detailed mode exposes budget and research")
 button("ProvinceDetails").pressed.emit()
 check(not "Технологии" in ui.live_label.text,"detail closes without changing selected district")
 button("ЛЕГЕНДА").pressed.emit()
 check(ui.legend_scroll.visible and not ui.details_scroll.visible and not ui.map_details_button.visible,"legend separate from detail controls")
 button("ЛЕГЕНДА").pressed.emit()
 check(not ui.legend_scroll.visible and ui.details_scroll.visible and ui.selected==id,"return to district preserves selection")
 check(ui.map_commands.disabled,"commands not allowed on the street")
 g.resume();g.administration_open=true;g.active_portal=area.civil_admin.duplicate();g.active_portal.kind="civil_admin"
 g.view.strategy_menu();g.view.strategy_view.computer(id);await frames()
 check(g.can_issue_civic_orders(),"fixture authorized administration")
 check(button("бойцов ·")!=null and button("Отправить снабжение")==null,"military order list isolated")
 button("Admin_supply").pressed.emit();await frames()
 check(button("Отправить снабжение")!=null and button("бойцов ·")==null,"supply list isolated")
 button("Admin_build").pressed.emit();await frames()
 check(button("Ремонт укрепления")!=null and button("бойцов ·")==null,"construction list isolated")
 ui.open("orders");await frames()
 check(button("Внести $40")!=null,"real faction funding controls")
 ui.open("overview");await frames()
 check(button("DossierOrders")!=null and button("Faction_beaver")!=null,"dossier links to administration orders")
 check(ui.news_text("beaver captured Hollow · province 1/2 from spacex").contains("Бобры захватили Hollow · район 1/2 у SpaceX"),"news localizes real event template")
 print("Dossier strategy ",count-failed,"/",count)
 quit(1 if failed>0 else 0)
