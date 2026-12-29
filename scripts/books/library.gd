extends Control
signal read_requested(id:String)
signal closed
const Books=preload("res://scripts/books/catalog.gd")
const Style=preload("res://scripts/systems/service_menu_style.gd")
var inventory
var at_shelf:=false
var actions:Dictionary={}
var caption:Label
var row:VBoxContainer
var list:ScrollContainer
var details:Control
var selection:=""
var selected_hint:=""
var statuses:Dictionary={}
var frames:Dictionary={}

func setup(bag,from_shelf:bool,selected_book:String="")->void:
 inventory=bag;at_shelf=from_shelf;selected_hint=selected_book

func _ready()->void:
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 mouse_filter=Control.MOUSE_FILTER_STOP
 var curtain:=ColorRect.new();curtain.color=Style.INK
 curtain.mouse_filter=Control.MOUSE_FILTER_IGNORE
 add_child(curtain);curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 Style.label(self,"БИБЛИОТЕКА  /  "+("ДОМ" if at_shelf else "ИНВЕНТАРЬ"),Rect2(32,18,710,24),16,Style.AMBER,true)
 Style.label(self,"Книжная полка" if at_shelf else "Книги с собой",Rect2(32,42,710,40),31,Style.PAPER,true)
 var back:=Button.new();back.name="CloseLibrary";back.text="Назад";back.position=Vector2(790,32);back.size=Vector2(138,48)
 Style.action(back);add_child(back);back.pressed.connect(cancel)
 caption=Style.label(self,"Выберите книгу. Можно взять её с собой." if at_shelf else "Закладки сохраняются после чтения.",Rect2(32,93,898,27),17,Style.MUTED)
 Style.line(self,Rect2(32,126,896,1))
 list=ScrollContainer.new();list.name="AccessibleBookRow";list.position=Vector2(32,144);list.size=Vector2(566,355)
 list.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
 list.follow_focus=true;list.scroll_deadzone=12;add_child(list)
 row=VBoxContainer.new();row.size_flags_horizontal=SIZE_EXPAND_FILL;row.add_theme_constant_override("separation",7);list.add_child(row)
 details=Control.new();details.position=Vector2(619,144);details.size=Vector2(309,355);add_child(details)
 for id:String in Books.ORDER+Books.intellectual_order():
  if (at_shelf and not Books.ITEMS[id].get("purchase_only",false)) or inventory.owns_book(id):_add_volume(id)
 if actions.is_empty():
  Style.label(self,"В рюкзаке ещё нет книг.",Rect2(52,180,520,45),23,Style.MUTED,true)
  return
 selection=selected_hint if actions.has(selected_hint) else str(actions.keys()[0])
 _refresh_detail(selection)
 if selected_hint==selection:_restore_position.call_deferred()

func _restore_position()->void:
 if is_instance_valid(list) and actions.has(selection):
  list.ensure_control_visible(actions[selection]);actions[selection].grab_focus()

func _add_volume(id:String)->void:
 var item:Dictionary=Books.ITEMS[id]
 var frame:=Panel.new();frame.custom_minimum_size=Vector2(0,83);row.add_child(frame);frames[id]=frame
 frame.add_theme_stylebox_override("panel",Style.box(Style.PANEL,Style.EDGE))
 var sigil:=Style.label(frame,str(item.mark),Rect2(22,9,38,61),28,Color(item.accent),true)
 sigil.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 var title:=Style.label(frame,item.title,Rect2(72,10,337,29),18,Style.PAPER,true)
 title.tooltip_text=item.title
 title.size=Vector2(337,29)
 statuses[id]=Style.label(frame,"",Rect2(72,40,325,27),16,Style.MUTED)
 var b:=Button.new();b.name="BookAction_"+id
 b.position=Vector2(401,15);b.size=Vector2(135,53);Style.action(b,true)
 frame.add_child(b);actions[id]=b;b.pressed.connect(_use.bind(id))
 b.focus_entered.connect(_refresh_detail.bind(id));b.mouse_entered.connect(_refresh_detail.bind(id))
 _refresh_button(id)

func _refresh_button(id:String)->void:
 var b:Button=actions[id]
 var own:bool=inventory.owns_book(id)
 var mark:int=inventory.book_page(id)
 b.text=("Продолжить" if mark>0 else "Читать") if own else "Взять"
 statuses[id].text=("Страница %d • с собой"%(mark+1)) if own else "На полке"

func _refresh_detail(id:String)->void:
 if not frames.has(id):return
 selection=id
 for key in frames:
  frames[key].add_theme_stylebox_override("panel",Style.box(Style.PANEL,Style.TEAL if key==id else Style.EDGE,key==id))
 for c in details.get_children():
  details.remove_child(c);c.queue_free()
 var item:Dictionary=Books.ITEMS[id]
 var cover:=Panel.new();cover.position=Vector2(72,0);cover.size=Vector2(165,188);details.add_child(cover)
 cover.add_theme_stylebox_override("panel",Style.box(Color(item.leather),Color(item.accent),true))
 if item.has("cover") and ResourceLoader.exists(item.cover):
  var graphic:=TextureRect.new();graphic.texture=load(item.cover);graphic.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
  graphic.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;graphic.position=Vector2(3,3);graphic.size=Vector2(159,182);cover.add_child(graphic)
 else:
  var medallion:=Style.label(cover,str(item.mark),Rect2(10,30,145,116),72,Color(item.accent),true)
  medallion.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 var title:=Style.label(details,item.title,Rect2(0,202,309,68),21,Style.PAPER,true)
 title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 title.size=Vector2(309,68)
 var bookmark:=Style.label(details,"Закладка: стр. %d"%(inventory.book_page(id)+1) if inventory.owns_book(id) else "Доступно на полке",Rect2(0,282,309,29),17,Style.TEAL)
 bookmark.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 var page_count:int=Books.pages(id).size()
 var pages:=Style.label(details,"Страниц: %d"%page_count,Rect2(0,313,309,28),16,Style.MUTED)
 pages.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER

func _use(id:String)->void:
 if not actions.has(id):return
 selection=id
 if inventory.owns_book(id):read_requested.emit(id)
 elif at_shelf and not Books.ITEMS[id].get("purchase_only",false) and inventory.take_book(id):
  caption.text="В инвентаре: «%s»."%Books.ITEMS[id].title
  _refresh_button(id);_refresh_detail(id)

func cancel()->void:closed.emit()
