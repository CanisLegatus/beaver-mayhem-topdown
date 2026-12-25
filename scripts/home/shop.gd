extends Control
signal closed
signal edit_requested

const Style=preload("res://scripts/systems/service_menu_style.gd")
const Catalog = preload("res://scripts/home/catalog.gd")
const FONT = preload("res://assets/ui/front_menu/menu-bold.ttf")
const TEXT_FONT = preload("res://assets/ui/front_menu/menu-text.ttf")
const AMBER = Style.AMBER
const MINT = Style.TEAL
var game
var state
var selected := ""
var floors := false
var wallet: Label
var detail: Label
var notice: Label
var buy: Button
var grid: VBoxContainer
var hero:TextureRect
var stock_label:Label
var scroll:ScrollContainer
var items_tab: Button
var floors_tab: Button
var cards := {}
var category: OptionButton

func setup(g, inventory) -> void:
 game = g
 state = inventory

func _ready() -> void:
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 mouse_filter = Control.MOUSE_FILTER_STOP
 clip_contents = true
 _label("ДОМ  /  КАТАЛОГ",Rect2(34,21,620,26),16,MINT,true)
 _label("Мебель и покрытия",Rect2(34,48,622,47),33,Style.PAPER,true)
 wallet = _label("",Rect2(690,45,138,46),21,AMBER,true)
 wallet.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
 _button("Закрыть",Rect2(837,45,89,48),func():closed.emit())
 items_tab = _button("Мебель",Rect2(34,106,108,48),func():show_floors(false))
 floors_tab = _button("Покрытия",Rect2(150,106,136,48),func():show_floors(true))
 category=OptionButton.new()
 category.position=Vector2(298,106);category.size=Vector2(210,48)
 category.add_item("Все категории")
 for title in ["Кухня","Спальня","Мебель","Декор","Мастерская"]:
  category.add_item(title)
 _theme_button(category)
 category.get_popup().add_theme_constant_override("v_separation",24)
 category.item_selected.connect(func(_index):_populate())
 add_child(category)
 _button("Редактировать дом",Rect2(736,106,190,48),func():edit_requested.emit())
 scroll=ScrollContainer.new()
 scroll.position=Vector2(34,174);scroll.size=Vector2(500,328)
 scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
 scroll.scroll_deadzone=12;scroll.follow_focus=true;add_child(scroll)
 grid=VBoxContainer.new()
 grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 grid.add_theme_constant_override("separation",4)
 scroll.add_child(grid)
 hero=TextureRect.new()
 hero.position=Vector2(582,183);hero.size=Vector2(324,150)
 hero.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
 hero.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
 hero.mouse_filter=MOUSE_FILTER_IGNORE;add_child(hero)
 detail=_label("",Rect2(575,341,345,40),23,Style.PAPER,true)
 stock_label=_label("",Rect2(575,388,345,29),16,MINT)
 notice=_label("",Rect2(575,424,345,35),16,Style.MUTED)
 notice.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 buy=_button("Купить",Rect2(575,465,351,49),func():purchase(selected))
 show_floors(false)

func _label(value:String, area:Rect2, px:int, ink:Color, heavy := false) -> Label:
 var l := Label.new()
 l.text = value
 l.position = area.position
 l.size = area.size
 l.mouse_filter = MOUSE_FILTER_IGNORE
 l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
 l.add_theme_color_override("font_color",ink)
 l.add_theme_font_override("font", FONT if heavy else TEXT_FONT)
 l.add_theme_font_size_override("font_size",px)
 add_child(l)
 return l

func _theme_button(b:Button) -> void:
 Style.action(b)

func _button(value:String, area:Rect2, change:Callable) -> Button:
 var b:=Button.new()
 b.text=value
 b.position=area.position
 b.size=area.size
 _theme_button(b)
 if value=="Купить":Style.action(b,true)
 b.pressed.connect(change)
 add_child(b)
 return b

func show_floors(enabled:bool) -> void:
 floors=enabled
 selected=""
 items_tab.button_pressed=not floors
 floors_tab.button_pressed=floors
 items_tab.disabled=not floors
 floors_tab.disabled=floors
 for tab in [items_tab,floors_tab]:
  tab.add_theme_stylebox_override("disabled",Style.box(Color("294039"),Style.TEAL,true))
  tab.add_theme_color_override("font_disabled_color",Style.PAPER)
 category.disabled=floors
 category.select(0)
 _populate()

func _populate() -> void:
 selected=""
 for c:Node in grid.get_children():
  grid.remove_child(c)
  c.queue_free()
 cards.clear()
 var data:Dictionary=Catalog.FLOORS if floors else Catalog.ITEMS
 var ids:Array=data.keys()
 if not floors:
  ids = ["fridge_cream","table","armchair","rug_rust"] + ids.filter(func(key):return key not in ["fridge_cream","table","armchair","rug_rust"])
 var filter:=category.get_item_text(category.selected) if category.selected>0 and not floors else ""
 for id:String in ids:
  if id=="computer" or not data.has(id) or data[id].get("starter_only",false):continue
  if filter!="" and str(data[id].get("category",""))!=filter:continue
  _card(id,data[id])
 scroll.scroll_vertical=0
 _refresh()
 if cards.is_empty():notice.text="В этой категории пока пусто."
 else:select_product(str(cards.keys()[0]))

func _card(id:String, entry:Dictionary) -> void:
 var row:=Button.new()
 row.name="Product_"+id
 row.custom_minimum_size=Vector2(0,57)
 row.set_meta("product_id",id);row.toggle_mode=true
 row.accessibility_name=str(entry.title);row.tooltip_text=str(entry.title)
 _theme_button(row)
 grid.add_child(row);cards[id]=row
 var art:=TextureRect.new()
 art.position=Vector2(10,6);art.size=Vector2(65,45)
 art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
 art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
 art.mouse_filter=MOUSE_FILTER_IGNORE;row.add_child(art)
 var path:String=entry.get("art","")
 if path!="" and ResourceLoader.exists(path):art.texture=load(path)
 Style.label(row,str(entry.title),Rect2(87,8,294,43),18,Style.PAPER,true)
 var cost:=Style.label(row,"$%d"%int(entry.cost),Rect2(386,8,85,43),17,AMBER,true)
 cost.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
 row.pressed.connect(func():select_product(id))

func _entry(id:String) -> Dictionary:
 return Catalog.ITEMS.get(id, Catalog.FLOORS.get(id, {}))

func select_product(id:String) -> void:
 if not cards.has(id):return
 if cards.has(selected):cards[selected].set_pressed_no_signal(false)
 selected=id
 cards[id].set_pressed_no_signal(true)
 notice.text="Покупка попадёт на склад дома."
 _refresh()

func purchase(id:String) -> bool:
 var entry:=_entry(id)
 if entry.is_empty() or id=="computer" or entry.get("starter_only",false) or game==null or state==null:return false
 var amount:=int(entry.cost)
 if amount<0 or int(game.money)<amount:
  notice.text="Недостаточно денег."
  return false
 state.add_stock(id,1)
 game.money-=amount
 notice.text="Куплено. Проверь склад дома."
 _refresh()
 return true

func _refresh() -> void:
 wallet.text="$%d" % int(game.money)
 var entry:=_entry(selected)
 buy.disabled=entry.is_empty() or int(game.money)<int(entry.get("cost",0))
 buy.text="Купить" if entry.is_empty() else "Купить  ·  $%d" % int(entry.cost)
 detail.text="Выбери товар" if entry.is_empty() else str(entry.title)
 var art_path:String=entry.get("art","")
 hero.texture=load(art_path) if art_path!="" and ResourceLoader.exists(art_path) else null
 var spec:Vector2i=entry.get("size",Vector2i.ONE)
 stock_label.text="" if entry.is_empty() else ("На складе: %d"%int(state.stock.get(selected,0)))+("   ·   Место: %d × %d"%[spec.x,spec.y] if not floors else "")
 if not entry.is_empty() and buy.disabled:notice.text="Недостаточно денег."

func _unhandled_key_input(event:InputEvent) -> void:
 if event.is_action_pressed("ui_cancel"):
  get_viewport().set_input_as_handled()
  closed.emit()

func _draw() -> void:
 draw_rect(Rect2(Vector2.ZERO,size),Style.INK)
 draw_rect(Rect2(34,16,892,2),AMBER)
 draw_rect(Rect2(34,163,892,1),Style.EDGE)
 draw_rect(Rect2(551,175,1,338),Style.EDGE)
 draw_style_box(Style.box(Style.PANEL,Style.EDGE),Rect2(575,174,351,160))
