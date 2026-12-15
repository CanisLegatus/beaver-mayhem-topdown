extends Control
signal closed
signal edit_requested

const Catalog = preload("res://scripts/home/catalog.gd")
const FONT = preload("res://assets/ui/front_menu/menu-bold.ttf")
const TEXT_FONT = preload("res://assets/ui/front_menu/menu-text.ttf")
const AMBER = Color("#ffc87c")
const MINT = Color("#b3d4c4")
const CARD = Color("#1b2728")
var game
var state
var selected := ""
var floors := false
var wallet: Label
var detail: Label
var notice: Label
var buy: Button
var grid: GridContainer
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
 _label("ДОМОВОЙ ТЕРМИНАЛ", Rect2(66,53,600,42), 28, AMBER, true)
 _label("МАГАЗИН • ПОКУПКИ ПОПАДАЮТ НА СКЛАД ДОМА", Rect2(67,100,620,20), 12, MINT, true)
 wallet = _label("", Rect2(707,63,131,38), 21, AMBER, true)
 wallet.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
 _button("×", Rect2(852,60,44,40), func(): closed.emit())
 items_tab = _button("Вещи", Rect2(66,130,128,40), func(): show_floors(false))
 floors_tab = _button("Покрытия", Rect2(205,130,146,40), func(): show_floors(true))
 category = OptionButton.new()
 category.position = Vector2(365,130)
 category.size = Vector2(217,40)
 category.add_item("Все категории")
 for title in ["Кухня","Спальня","Мебель","Декор","Мастерская"]:
  category.add_item(title)
 _theme_button(category)
 category.item_selected.connect(func(_index): _populate())
 add_child(category)
 _button("✦  Редактировать дом", Rect2(673,130,224,40), func(): edit_requested.emit())
 var scroll := ScrollContainer.new()
 scroll.position = Vector2(66,184)
 scroll.size = Vector2(832,233)
 scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
 scroll.scroll_deadzone = 12
 add_child(scroll)
 grid = GridContainer.new()
 grid.columns = 4
 grid.add_theme_constant_override("h_separation", 10)
 grid.add_theme_constant_override("v_separation", 9)
 scroll.add_child(grid)
 detail = _label("", Rect2(69,428,550,27), 18, AMBER, true)
 notice = _label("", Rect2(69,460,565,24), 15, MINT)
 buy = _button("Купить", Rect2(681,430,215,51), func(): purchase(selected))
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

func _skin(fill:Color, rim:Color, radius:int) -> StyleBoxFlat:
 var s := StyleBoxFlat.new()
 s.bg_color=fill
 s.border_color=rim
 s.set_corner_radius_all(radius)
 s.set_border_width_all(1)
 return s

func _theme_button(b:Button) -> void:
 b.add_theme_font_override("font",FONT)
 b.add_theme_font_size_override("font_size",16)
 b.add_theme_color_override("font_color",Color("#f5e5ce"))
 b.add_theme_stylebox_override("normal",_skin(Color("#283437"),Color("#74614a"),7))
 b.add_theme_stylebox_override("hover",_skin(Color("#3a4843"),AMBER,7))
 b.add_theme_stylebox_override("pressed",_skin(Color("#664827"),AMBER,7))
 b.add_theme_stylebox_override("disabled",_skin(Color("#222a2a"),Color("#52625e"),7))

func _button(value:String, area:Rect2, change:Callable) -> Button:
 var b:=Button.new()
 b.text=value
 b.position=area.position
 b.size=area.size
 _theme_button(b)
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
 var scroller:=grid.get_parent() as ScrollContainer
 scroller.scroll_vertical=0
 _refresh()
 notice.text="Выбери товар, затем нажми «Купить»."

func _card(id:String, entry:Dictionary) -> void:
 var b:=Button.new()
 b.custom_minimum_size=Vector2(193,110)
 _theme_button(b)
 b.add_theme_stylebox_override("normal",_skin(CARD,Color("#475654"),7))
 grid.add_child(b)
 cards[id]=b
 var art:=TextureRect.new()
 art.position=Vector2(7,6)
 art.size=Vector2(179,62)
 art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
 art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
 art.mouse_filter=MOUSE_FILTER_IGNORE
 b.add_child(art)
 var path:String=entry.get("art","")
 if path!="" and ResourceLoader.exists(path):
  art.texture=load(path) as Texture2D
 elif floors:
  var swatch:=ColorRect.new()
  swatch.position=Vector2(49,12)
  swatch.size=Vector2(95,49)
  swatch.color=entry.get("color",Color("#785d47"))
  swatch.mouse_filter=MOUSE_FILTER_IGNORE
  b.add_child(swatch)
 var desc:=Label.new()
 desc.text=str(entry.title)
 desc.position=Vector2(7,69)
 desc.size=Vector2(179,20)
 desc.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 desc.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
 desc.add_theme_font_override("font",TEXT_FONT)
 desc.add_theme_font_size_override("font_size",14)
 desc.mouse_filter=MOUSE_FILTER_IGNORE
 b.add_child(desc)
 var price:=Label.new()
 price.position=Vector2(7,89)
 price.size=Vector2(179,18)
 price.text="$%d" % int(entry.cost)
 price.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 price.add_theme_color_override("font_color",AMBER)
 price.add_theme_font_size_override("font_size",13)
 price.mouse_filter=MOUSE_FILTER_IGNORE
 b.add_child(price)
 b.pressed.connect(func():select_product(id))

func _entry(id:String) -> Dictionary:
 return Catalog.ITEMS.get(id, Catalog.FLOORS.get(id, {}))

func select_product(id:String) -> void:
 if not cards.has(id):return
 if cards.has(selected):
  cards[selected].add_theme_stylebox_override("normal",_skin(CARD,Color("#475654"),7))
 selected=id
 cards[id].add_theme_stylebox_override("normal",_skin(Color("#443b29"),AMBER,7))
 notice.text="Купленное можно разместить в редакторе."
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
 notice.text="Куплено: %s. Добавлено на склад." % entry.title
 _refresh()
 return true

func _refresh() -> void:
 wallet.text="$%d" % int(game.money)
 var entry:=_entry(selected)
 buy.disabled=entry.is_empty() or int(game.money)<int(entry.get("cost",0))
 buy.text="Купить" if entry.is_empty() else "Купить  ·  $%d" % int(entry.cost)
 detail.text="Оснащение для твоего дома" if entry.is_empty() else "%s  ·  На складе: %d" % [entry.title,int(state.stock.get(selected,0))]

func _unhandled_key_input(event:InputEvent) -> void:
 if event.is_action_pressed("ui_cancel"):
  get_viewport().set_input_as_handled()
  closed.emit()

func _draw() -> void:
 draw_rect(Rect2(Vector2.ZERO,size),Color(0.01,0.015,0.018,0.90))
 draw_style_box(_skin(Color("#46382b"),Color("#d49c62"),28),Rect2(33,22,894,496))
 draw_style_box(_skin(Color("#302820"),Color("#97674a"),20),Rect2(42,32,876,478))
 draw_style_box(_skin(Color("#111c20"),Color("#83704d"),15),Rect2(52,42,856,453))
 draw_rect(Rect2(67,122,828,1),Color("#544c3e"))
 draw_rect(Rect2(67,422,828,1),Color("#544c3e"))
 for x in [45.0,915.0]:
  for y in [46.0,493.0]:
   draw_circle(Vector2(x,y),4.0,Color("#987757"))
 draw_circle(Vector2(895,504),3.0,Color("#9fe1af"))
