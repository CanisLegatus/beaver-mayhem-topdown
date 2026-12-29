extends RefCounted
## Owned objects, not a catalog. Item actions delegate to the existing inventory,
## quick-slot and book systems; the dossier never mutates their state directly.
const Books=preload("res://scripts/books/catalog.gd")
const Registry=preload("res://scripts/intellectual/shared/registry.gd")
const Store=preload("res://scripts/intellectual/shared/store.gd")
const Inv=preload("res://scripts/systems/inventory.gd")
const FONT=preload("res://assets/ui/front_menu/menu-text.ttf")
const BOLD=preload("res://assets/ui/front_menu/menu-bold.ttf")
const INK=Color("#162023")
const PAPER=Color("#efe5ce")
const MUTED=Color("#aebbb3")
const GOLD=Color("#e8bc78")
const TEAL=Color("#78c5b0")
const EDGE=Color("#394c4b")
const TABS={"weapons":"Оружие","supplies":"Припасы","books":"Книги","games":"Игры"}
const SUPPLIES={
 "heal":["Аптечка","Полностью восстанавливает здоровье. Используйте после ранения."],
 "speed":["Беговой тоник","На 20 секунд увеличивает скорость бега на 45%."],
 "resurrection":["Оберег возрождения","Срабатывает сам при гибели. Через 5 секунд герой встаёт с половиной здоровья."],
 "armor":["Усиленная броня","Каждое усиление даёт 25 единиц к максимуму здоровья. Действует постоянно."],
 "damage":["Усиление поленомёта","Повышает урон стандартного поленомёта. Действует постоянно."],
 "rate":["Доработка спуска","Ускоряет стрельбу стандартного поленомёта. Действует постоянно."],
}
const WEAPON_NOTES=[
 "Выпускает веер из пяти коротких снарядов.",
 "Проводит дугой импульс, задевающий несколько целей перед героем.",
 "Звуковая волна отбрасывает противников перед вами.",
 "Стреляет по прямой. При захвате точки притягивает героя к ней.",
 "Бьёт по ближайшей цели и посылает снаряд дальше.",
 "Разряд может перескочить на вторую цель поблизости.",
 "Посылает три полосы удара, последовательно накрывая участок впереди.",
 "Оставляет отражение цели. Повторный удар по отметке поражает её владельца.",
 "Катящаяся банка срабатывает с задержкой. Её можно перенаправить ударом.",
 "Бьёт огнём на короткой дистанции. При перегреве нужно дать остыть.",
]

static func build(view,body:Control)->void:
 var g=view.game
 var state:Dictionary=view.dossier_state
 var category:String=str(state.get("inventory.category","weapons"))
 if not TABS.has(category):category="weapons"
 var data:=owned(g)
 var rows:Array=data[category]
 body.name="InventoryDossier"
 _plate(body,Rect2(0,0,904,354),Color("#121b1e"),EDGE,4)
 for i in TABS.size():
  var key:String=TABS.keys()[i]
  var count:int=data[key].size()
  var b:=_button(body,TABS[key]+"   %02d"%count,Rect2(12+i*145,6,138,44),key==category)
  b.name="InventoryTab_"+key
  b.pressed.connect(func():
   state["inventory.category"]=key
   view.open_dossier("inventory"))
 _label(body,"НАЛИЧНЫЕ",Rect2(618,9,97,37),14,MUTED)
 var cash:=_label(body,"$ %d"%g.money,Rect2(720,6,171,44),20,GOLD,true)
 cash.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
 _plate(body,Rect2(12,56,315,285),INK,EDGE,3)
 _plate(body,Rect2(339,56,553,285),INK,EDGE,3)
 if rows.is_empty():
  _label(body,"Пока пусто",Rect2(27,65,278,44),19,MUTED)
  var empty_title:String={"games":"В сумке нет игр","books":"В сумке нет книг","supplies":"В сумке нет припасов","weapons":"В сумке нет оружия"}[category]
  var empty_note:String={"games":"Возьмите футляр со шкафа интеллектуальных игр в сторожке.","books":"Возьмите книги на полке дома. Здесь можно продолжить чтение с закладки.","supplies":"Припасы и улучшения продаются в тавернах, мастерских и оружейных.","weapons":"Найденное и купленное оружие появится здесь."}[category]
  _label(body,empty_title,Rect2(358,88,510,48),22,PAPER,true)
  _label(body,empty_note,Rect2(360,144,504,100),17,MUTED,false,true)
  return

 var pick:String=str(state.get("inventory.item."+category,rows[0].id))
 var item:Dictionary=rows[0]
 for entry:Dictionary in rows:
  if entry.id==pick:item=entry;break
 state["inventory.item."+category]=item.id
 var scroll:=ScrollContainer.new()
 scroll.name="InventoryList"
 scroll.position=Vector2(18,62);scroll.size=Vector2(302,273)
 scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
 scroll.follow_focus=true
 body.add_child(scroll)
 var list:=VBoxContainer.new()
 list.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 list.add_theme_constant_override("separation",2);scroll.add_child(list)
 for row:Dictionary in rows:
  var caption:String=row.title
  var suffix:String=row.get("tag","")
  var b:=_button(list,"",Rect2(0,0,0,44),row.id==item.id)
  b.name="InventoryItem_"+row.id.validate_node_name()
  b.custom_minimum_size.y=44
  b.tooltip_text=caption
  var line:=HBoxContainer.new()
  line.mouse_filter=Control.MOUSE_FILTER_IGNORE
  b.add_child(line);line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
  line.offset_left=12;line.offset_right=-10
  var label:=_label(line,caption,Rect2(),17,PAPER)
  label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
  label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
  if not suffix.is_empty():
   var tag:=_label(line,suffix,Rect2(),14,TEAL,true)
   tag.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
  b.pressed.connect(func():
   state["inventory.scroll."+category]=scroll.scroll_vertical
   state["inventory.item."+category]=row.id
   view.open_dossier("inventory"))
 scroll.set_deferred("scroll_vertical",int(state.get("inventory.scroll."+category,0)))

 var preview_rect:=Rect2(350,67,145,143)
 _preview(body,preview_rect,item)
 var detail:=Rect2(510,69,363,65)
 var title_label:=_label(body,item.title,detail,21,PAPER,true,true)
 title_label.name="InventoryDetailTitle"
 var kind:String=item.get("kind",TABS[category])
 _label(body,kind,Rect2(510,135,365,24),14,GOLD,true)
 var note_label:=_label(body,item.note,Rect2(510,160,368,65),16,MUTED,false,true)
 note_label.name="InventoryDetailNote"
 if category=="weapons":
  _slots(view,body,item)
 elif category=="games":
  var selected:bool=g.inventory.intellectual_selected==item.id
  _label(body,"Выбрано для размещения" if selected else "Сохранённый экземпляр",Rect2(352,255,262,60),17,TEAL)
  var choose:=_button(body,"Выбрать предмет",Rect2(624,263,253,56),true)
  choose.pressed.connect(func():
   g.inventory.intellectual_selected=item.id
   view.open_dossier("inventory"))
 elif category=="books":
  var page:int=g.inventory.book_page(item.id)
  _label(body,"Закладка: стр. %d"%(page+1) if page>0 else "Не начата",Rect2(352,255,262,60),17,TEAL)
  var read:=_button(body,"Продолжить чтение" if page>0 else "Открыть книгу",Rect2(624,263,253,56),true)
  read.name="InventoryReadBook"
  read.pressed.connect(func():g._open_book(item.id))
 else:
  var quantity:int=g.inventory.quantity(item.id)
  var text:String="Уровень %d / %d"%[quantity,Inv.ITEMS[item.id].limit] if item.id in ["armor","damage","rate"] else "В сумке: %d / %d"%[quantity,Inv.ITEMS[item.id].limit]
  if item.id=="speed" and g.inventory.boost>0:text+="   •   действует %.0f с"%ceilf(g.inventory.boost)
  _label(body,text,Rect2(352,263,260,56),17,TEAL,false,true)
  if item.id in ["heal","speed"]:
   var use:=_button(body,"Использовать",Rect2(624,263,253,56),true)
   use.name="InventoryUse"
   var why:=_use_blocked(g,item.id)
   if not why.is_empty():
    use.disabled=true;use.text=why
   # Preserve resume-then-use behaviour, including the field room route.
   use.pressed.connect(func():
    g.resume()
    g.inventory.use(item.id))
  else:
   _label(body,"Срабатывает автоматически" if item.id=="resurrection" else "Уже действует",Rect2(622,263,254,56),16,MUTED)

static func _use_blocked(g,id:String)->String:
 if not is_instance_valid(g.player) or g.player.dead or g.inventory.reviving>0:return "Сейчас недоступно"
 # The return room is paused while the dossier is open, but still carries
 # the same authoritative HP as the field HUD.
 var field:Control=null
 match g.get("previous_room"):
  "station":field=g.get("separated")
  "home":
   var home=g.get("home_room")
   if is_instance_valid(home):field=home.get("cellar")
 if is_instance_valid(field):
  if id=="speed":return "Здесь недоступно"
  if field.has_method("field_health"):
   var hp:Vector2=field.field_health()
   return "Здоровье полное" if hp.x>=hp.y else ""
 if id=="heal" and g.player.hp>=g.player.max_hp:return "Здоровье полное"
 return ""

static func owned(g)->Dictionary:
 var items:={"weapons":[],"supplies":[],"books":[],"games":[]}
 var k=g.equipment
 var order:Array=[k.quick[k.active_slot]]
 for i in range(-1,k.ITEMS.size()):
  if i not in order:order.append(i)
 # Keep display order stable after assigning a new active slot.
 order.sort()
 for i:int in order:
  if not g.inventory.owns_weapon(i):continue
  var slot:int=k.quick.find(i)
  var tag:String=""
  if slot>=0:tag="• %d"%(slot+1) if slot==k.active_slot else str(slot+1)
  var atlas:=AtlasTexture.new()
  atlas.atlas=k.CLASSIC_TEXTURE if i<0 else k._item_texture(i)
  atlas.region=k.CLASSIC_REGION if i<0 else Rect2(k._item_region(i)[0])
  atlas.filter_clip=true
  items.weapons.append({"id":g.inventory.weapon_id(i),"index":i,"title":k.CLASSIC_NAME if i<0 else k.ITEMS[i],
   "note":"Стандартное оружие. Улучшения урона и темпа стрельбы действуют на поленомёт." if i<0 else WEAPON_NOTES[i],
   "kind":"Штатное оружие" if i<0 else "Оружие","art":atlas,"tag":tag})
 for id:String in SUPPLIES:
  var n:int=g.inventory.quantity(id)
  if n<=0:continue
  var path:String="res://assets/ui/medkit.png" if id=="heal" else "res://assets/ui/tonic.png" if id=="speed" else "res://assets/item_"+id+".png"
  items.supplies.append({"id":id,"title":SUPPLIES[id][0],"note":SUPPLIES[id][1],"kind":"Постоянное улучшение" if id in ["armor","damage","rate"] else "Предмет","tag":"× %d"%n,"art":load(path) if ResourceLoader.exists(path) else null})
 for id:String in Books.ORDER+Books.intellectual_order():
  if not g.inventory.owns_book(id):continue
  var data:Dictionary=Books.ITEMS[id]
  var first_page:int=g.inventory.book_page(id)
  items.books.append({"id":id,"title":data.title,"note":"Читать можно с сохранённой страницы." if first_page>0 else "Откройте книгу, чтобы начать чтение. Страница сохранится при выходе.",
   "kind":"Книга","tag":"стр. %d"%(first_page+1) if first_page>0 else "","cover":data})
 for record:Dictionary in Store.held(g.inventory.intellectual_games):
  var game:=Registry.row(record.game)
  if game.is_empty():continue
  var cover_path:="res://assets/books/intellectual/covers/%s.svg"%record.game
  items.games.append({"id":record.id,"title":game.title,"note":"Состояние и результат сохраняются за этим экземпляром. Разместите на подходящей рабочей поверхности.","kind":"Физическая игра","tag":"✓" if g.inventory.intellectual_selected==record.id else "","art":load(cover_path) if ResourceLoader.exists(cover_path) else null})
 return items

static func _slots(view,body:Control,item:Dictionary)->void:
 var g=view.game
 var k=g.equipment
 _label(body,"БЫСТРЫЕ СЛОТЫ   /   выберите место для оружия",Rect2(351,230,526,25),14,MUTED)
 for s in 4:
  var index:int=k.quick[s]
  var label:String=k.CLASSIC_NAME if index<0 else k.ITEMS[index]
  var rect:=Rect2(351+s*133,256,126,69)
  var button:=_button(body,"",rect,index==item.index)
  button.name="InventorySlot_%d"%(s+1)
  button.tooltip_text="В слоте: %s\nНазначить «%s» сюда"%[label,item.title]
  _label(button,"%02d"%[s+1]+("   АКТИВНЫЙ" if s==k.active_slot else ""),Rect2(9,4,109,20),12,TEAL if s==k.active_slot else GOLD,true)
  var name_label:=_label(button,label,Rect2(9,25,108,38),14,PAPER,false,true)
  name_label.name="InventorySlotName"
  name_label.max_lines_visible=2
  name_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
  button.pressed.connect(func():
   if g.inventory.equip_weapon(item.index,s):view.open_dossier("inventory"))

static func _preview(body:Control,r:Rect2,item:Dictionary)->void:
 var canvas:=Control.new()
 canvas.mouse_filter=Control.MOUSE_FILTER_IGNORE
 canvas.position=r.position;canvas.size=r.size
 body.add_child(canvas)
 canvas.draw.connect(func():
  canvas.draw_rect(Rect2(Vector2.ZERO,r.size),Color("#10191b"))
  var center:=r.size*.5
  for i in [31.,48.,62.]:
   canvas.draw_arc(center,i,0,TAU,48,Color("#263b3b"),1.,true)
  for point in [Vector2(7,7),Vector2(r.size.x-7,7),Vector2(7,r.size.y-7),r.size-Vector2(7,7)]:
   canvas.draw_line(point-Vector2(3,0),point+Vector2(3,0),EDGE,1.)
   canvas.draw_line(point-Vector2(0,3),point+Vector2(0,3),EDGE,1.))
 if item.has("cover"):
  var book:Dictionary=item.cover
  var leather:=Color(book.leather)
  var accent:=Color(book.accent)
  _plate(canvas,Rect2(37,23,76,101),Color("#080d0f"),Color("#0d171a"),3)
  _plate(canvas,Rect2(34,20,76,101),leather,accent,3)
  _plate(canvas,Rect2(41,25,63,90),leather.darkened(.11),accent.darkened(.33),1)
  var stamp:=_label(canvas,str(book.mark),Rect2(41,43,63,52),31,accent,true)
  stamp.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 elif item.get("art")!=null:
  var sprite:=TextureRect.new()
  sprite.texture=item.art;sprite.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
  sprite.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
  sprite.position=Vector2(13,15);sprite.size=r.size-Vector2(26,30)
  sprite.mouse_filter=Control.MOUSE_FILTER_IGNORE
  canvas.add_child(sprite)

static func _skin(bg:Color,line:Color,radius:int=4)->StyleBoxFlat:
 var s:=StyleBoxFlat.new()
 s.bg_color=bg;s.border_color=line;s.set_border_width_all(1);s.set_corner_radius_all(radius)
 return s

static func _plate(parent:Control,r:Rect2,bg:Color,line:Color,radius:int)->void:
 var panel:=Panel.new()
 panel.position=r.position;panel.size=r.size;panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
 panel.add_theme_stylebox_override("panel",_skin(bg,line,radius))
 parent.add_child(panel)

static func _label(parent:Control,value:String,r:Rect2,px:int,tint:Color,bold:=false,wrap:=false)->Label:
 var l:=Label.new()
 l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
 if wrap:l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 if r.size.x>0:l.clip_text=true
 l.mouse_filter=Control.MOUSE_FILTER_IGNORE
 l.add_theme_font_override("font",BOLD if bold else FONT)
 l.add_theme_font_size_override("font_size",px)
 l.add_theme_color_override("font_color",tint)
 l.text=value
 parent.add_child(l)
 l.position=r.position;l.size=r.size
 return l

static func _button(parent:Control,value:String,r:Rect2,on:=false)->Button:
 var b:=Button.new()
 b.text=value;b.position=r.position;b.size=r.size
 b.add_theme_font_override("font",BOLD)
 b.add_theme_font_size_override("font_size",17)
 b.add_theme_color_override("font_color",GOLD if on else PAPER)
 b.add_theme_color_override("font_hover_color",PAPER)
 b.add_theme_color_override("font_pressed_color",PAPER)
 b.add_theme_color_override("font_disabled_color",MUTED)
 b.add_theme_stylebox_override("disabled",_skin(Color("#192326"),EDGE))
 b.add_theme_stylebox_override("normal",_skin(Color("#31403d") if on else Color("#1b282b"),GOLD.darkened(.25) if on else EDGE))
 b.add_theme_stylebox_override("hover",_skin(Color("#354844"),TEAL.darkened(.32)))
 b.add_theme_stylebox_override("pressed",_skin(Color("#435951"),TEAL))
 b.add_theme_stylebox_override("focus",_skin(Color.TRANSPARENT,TEAL))
 parent.add_child(b)
 return b
