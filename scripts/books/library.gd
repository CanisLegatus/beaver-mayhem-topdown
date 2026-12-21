extends Control
signal read_requested(id:String)
signal closed
const Books=preload("res://scripts/books/catalog.gd")
const TitleFont=preload("res://assets/ui/front_menu/menu-bold.ttf")
const TextFont=preload("res://assets/ui/front_menu/menu-text.ttf")
var inventory
var at_shelf:=false
var actions:Dictionary={}
var caption:Label
var row:HBoxContainer

func setup(bag,from_shelf:bool)->void:
 inventory=bag
 at_shelf=from_shelf

func _ready()->void:
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 mouse_filter=Control.MOUSE_FILTER_STOP
 var curtain:=ColorRect.new()
 curtain.color=Color("#151819")
 curtain.mouse_filter=Control.MOUSE_FILTER_IGNORE
 add_child(curtain)
 curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 var outer:=MarginContainer.new()
 add_child(outer)
 outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 for side:String in ["left","right","top","bottom"]:outer.add_theme_constant_override("margin_"+side,28)
 var stack:=VBoxContainer.new()
 stack.add_theme_constant_override("separation",19)
 outer.add_child(stack)
 var header:=HBoxContainer.new()
 stack.add_child(header)
 var title:=_label(header,"Книжная полка" if at_shelf else "Книги с собой",31)
 title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 var close:=_button(header,"Назад")
 close.pressed.connect(cancel)
 caption=_label(stack,"Выбери том, который хочешь взять или открыть." if at_shelf else "Закладки остаются на месте.",17)
 row=HBoxContainer.new()
 row.add_theme_constant_override("separation",18)
 row.size_flags_vertical=Control.SIZE_EXPAND_FILL
 if Books.ORDER.size()>3:
  var rail:=ScrollContainer.new();rail.name="AccessibleBookRow";rail.size_flags_vertical=Control.SIZE_EXPAND_FILL;rail.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_AUTO;rail.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
  rail.follow_focus=true;stack.add_child(rail);rail.add_child(row)
 else:stack.add_child(row)
 for id:String in Books.ORDER:
  if at_shelf or inventory.owns_book(id):_add_volume(id)
 if row.get_child_count()==0:_label(row,"В рюкзаке ещё нет книг.",22)

func _label(parent:Node,value:String,font_size:int)->Label:
 var l:=Label.new()
 l.text=value
 l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 l.add_theme_font_override("font",TitleFont if font_size>=22 else TextFont)
 l.add_theme_font_size_override("font_size",font_size)
 l.add_theme_color_override("font_color",Color("#f6e8cd"))
 parent.add_child(l)
 return l

func _button(parent:Node,value:String)->Button:
 var b:=Button.new()
 b.text=value
 b.focus_mode=Control.FOCUS_ALL
 b.custom_minimum_size=Vector2(105,44)
 b.add_theme_font_override("font",TextFont)
 b.add_theme_font_size_override("font_size",18)
 parent.add_child(b)
 return b

func _add_volume(id:String)->void:
 var item:Dictionary=Books.ITEMS[id]
 var frame:=PanelContainer.new()
 frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 var binding:=StyleBoxFlat.new()
 binding.bg_color=Color(item.leather).darkened(.39)
 binding.border_color=Color(item.accent)
 binding.set_border_width_all(1);binding.border_width_left=7
 binding.set_corner_radius_all(8)
 binding.content_margin_top=20;binding.content_margin_bottom=16
 binding.content_margin_left=15;binding.content_margin_right=15
 frame.add_theme_stylebox_override("panel",binding)
 if Books.ORDER.size()>3:frame.custom_minimum_size.x=204.
 row.add_child(frame)
 var box:=VBoxContainer.new()
 box.add_theme_constant_override("separation",9)
 frame.add_child(box)
 var sigil:=_label(box,item.mark,44)
 sigil.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 sigil.add_theme_color_override("font_color",Color(item.accent))
 var title:=_label(box,item.title,22)
 title.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
 title.size_flags_vertical=Control.SIZE_EXPAND_FILL
 var b:=_button(box,"")
 b.pressed.connect(_use.bind(id))
 actions[id]=b
 _refresh_button(id)

func _refresh_button(id:String)->void:
 var b:Button=actions[id]
 b.text=("Продолжить" if inventory.book_page(id)>0 else "Читать") if inventory.owns_book(id) else "Взять"

func _use(id:String)->void:
 if not actions.has(id):return
 if inventory.owns_book(id):
  read_requested.emit(id)
 elif at_shelf and inventory.take_book(id):
  caption.text="В инвентаре: «%s»."%Books.ITEMS[id].title
  _refresh_button(id)

func cancel()->void:closed.emit()
