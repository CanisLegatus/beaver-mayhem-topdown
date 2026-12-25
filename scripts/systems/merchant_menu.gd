extends RefCounted
const Style=preload("res://scripts/systems/service_menu_style.gd")
const Catalog=preload("res://scripts/systems/inventory.gd")
const Trade=preload("res://scripts/systems/trade.gd")
const STORES={"tavern":"Таверна","workshop":"Мастерская","armory":"Оружейная"}
const STOCK={
 "heal":["Аптечка","Полностью восстанавливает здоровье."],
 "speed":["Беговой тоник","Скорость бега +45% на 20 секунд."],
 "resurrection":["Оберег возрождения","Срабатывает сам: возвращает к жизни через 5 секунд с половиной здоровья."],
 "armor":["Усиленная броня","Постоянно повышает запас здоровья на 25."],
 "damage":["Усиление поленомёта","Повышают урон поленомёта на 25% за уровень."],
 "rate":["Доработка спуска","Повышает темп стрельбы поленомёта на 10% за уровень."],
}
static func _why(game,id:String)->String:
 var reason:=Trade.unavailable(game,id)
 if reason=="":return ""
 if reason.begins_with("Maximum"):return "Достигнут предел"
 if reason.begins_with("Collect"):return "Не хватает денег"
 return "Продавец недоступен"

static func open(view,message:String="")->void:
 var g=view.game
 view.clear_panel()
 var panel:Control=view.panel
 var p:Dictionary=g.level.model.investigation.people.get(g.merchant.case_id,{}) if is_instance_valid(g.merchant) else {}
 var service:String=p.get("service","tavern")
 Style.label(panel,"ТОРГОВЛЯ  /  "+str(p.get("name","Прилавок")),Rect2(28,18,680,27),16,Style.TEAL,true)
 Style.label(panel,STORES.get(service,"Магазин"),Rect2(28,46,680,49),32,Style.PAPER,true)
 var wallet:=Style.label(panel,"В кошельке   $%d"%g.money,Rect2(703,47,226,45),20,Style.AMBER,true)
 wallet.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
 Style.line(panel,Rect2(28,101,904,1))
 var y:=129.
 for id:String in Catalog.ITEMS:
  var item:Dictionary=Catalog.ITEMS[id]
  if item.shop!=service:continue
  var row:=Panel.new();row.position=Vector2(28,y);row.size=Vector2(904,125)
  row.add_theme_stylebox_override("panel",Style.box(Style.PANEL,Style.EDGE))
  panel.add_child(row)
  view.art(row,view.item_texture(id),Vector2(11,18),Vector2(88,88))
  Style.label(row,STOCK[id][0],Rect2(119,15,497,32),23,Style.PAPER,true)
  var summary:=Style.label(row,STOCK[id][1],Rect2(119,50,490,62),17,Style.MUTED)
  summary.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
  Style.label(row,("Уровень" if id in ["armor","damage","rate"] else "В сумке")+"  %d из %d"%[g.inventory.quantity(id),item.limit],Rect2(637,14,251,29),16,Style.TEAL,true)
  var reason:=_why(g,id)
  var b:Button=view.button(row,"Купить   ·   $%d"%Trade.price(g,id) if reason=="" else reason,Vector2(636,52),Vector2(248,52),g.purchase.bind(id))
  b.set_meta("trade_item",id);b.disabled=reason!="";Style.action(b,true)
  y+=137.
 if not message.is_empty():
  var status:=message
  if message.begins_with("Purchased"):status="Покупка оплачена."
  elif message.begins_with("Maximum"):status="Уже достигнут предел."
  elif message.begins_with("Collect"):status="Не хватает денег."
  elif message.begins_with("The seller") or message.begins_with("Seller is"):status="Продавец сейчас недоступен."
  elif message.begins_with("This item"):status="Этот товар продают в другом заведении."
  elif message.begins_with("Shop is"):status="Магазин закрыт."
  elif message.begins_with("Unknown item"):status="Этого товара нет в продаже."
  Style.label(panel,status,Rect2(28,411,900,44),17,Style.TEAL)
 # Only legacy worlds have the old investigation route.
 if service=="tavern" and int(g.level.model.generation)!=12:
  var question:Button=view.button(panel,"Спросить о свидетелях",Vector2(28,470),Vector2(304,50),func():
   var location:String=g.level.model.investigation.address("witness-0")
   g.level.model.investigation.record("witness-0","Ask "+location+".")
   open(view,"Спросить стоит здесь: "+location))
  Style.action(question)
 view.return_button("Закрыть магазин")
 if is_instance_valid(g.merchant):g.social_field.offer(g,g.merchant.case_id,"street")
