extends SceneTree
## Actual home terminal and performed shop actions, not a catalog data fixture.
const Game=preload("res://scripts/game.gd")
const Catalog=preload("res://scripts/home/catalog.gd")
const Layout=preload("res://scripts/home/state.gd")
var passed:=0
var failed:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,what:String)->void:
 if ok:passed+=1
 else:failed+=1;printerr("FAIL service menu: ",what)
func step(n:=4)->void:
 for i in n:await process_frame
func tap(control:Control)->void:
 for pressed in [true,false]:
  var event:=InputEventScreenTouch.new()
  event.position=control.get_global_rect().get_center();event.index=4;event.pressed=pressed
  root.push_input(event,true);await process_frame
 await step()
func run()->void:
 Input.emulate_mouse_from_touch=true
 root.size=Vector2i(960,540)
 var g=Game.new();root.add_child(g)
 var end:=Time.get_ticks_msec()+90000
 while (g.level==null or g.mode=="loading") and Time.get_ticks_msec()<end:await process_frame
 if g.level==null:quit(1);return
 g.mode="residence";g._confirm_residence("beaver-bank-127")
 var house:Control=g.home_room
 check(is_instance_valid(house) and g.mode=="home","chosen home mounted")
 if not is_instance_valid(house):quit(1);return
 g.sound.muted=true;g.money=250
 house.avatar=house.cell_center(Layout.TERMINAL)+Vector2(0,40)
 house.interact()
 await step()
 var shop=g.home_shop
 check(is_instance_valid(shop) and house.suspended,"physical terminal opens catalogue")
 if not is_instance_valid(shop):quit(1);return
 check(shop.cards.has("fridge_cream") and not shop.cards.has("chess_table"),"catalogue includes available furniture, not unique fixtures")
 check(shop.hero.texture!=null and shop.selected=="fridge_cream","initial selection uses real art")
 await tap(shop.cards.fridge_cream)
 await tap(shop.buy)
 check(g.money==110 and house.state.stock.get("fridge_cream",0)==1,"touch purchase uses exact cash and grants stock")
 check(shop.buy.disabled,"wallet limit blocks a repeat purchase")
 await tap(shop.floors_tab)
 check(shop.floors and shop.cards.has("pine"),"floor tab populates actual textures")
 await tap(shop.cards.pine)
 await tap(shop.buy)
 check(g.money==110-Catalog.FLOORS.pine.cost and house.state.stock.get("pine",0)==1,"floor purchase uses same real service")
 for b:Node in shop.get_children():
  if b is Button and b.text=="Редактировать дом":await tap(b);break
 check(house.editing and not is_instance_valid(g.home_shop),"editor opens with stock available")
 print("SERVICE MENU ",passed,"/",passed+failed)
 quit(0 if failed==0 else 1)
