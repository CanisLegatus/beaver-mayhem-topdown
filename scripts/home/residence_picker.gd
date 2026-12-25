extends Control
signal selected(id:String)
signal cancelled
const Style=preload("res://scripts/systems/service_menu_style.gd")
const Homes=preload("res://scripts/home/residence_atlas.gd")
const BOLD=preload("res://assets/ui/front_menu/menu-bold.ttf")
const TEXT=preload("res://assets/ui/front_menu/menu-text.ttf")
var chosen:=""
var cards:Dictionary={}
var confirm:Button

func _ready()->void:
 name="ResidencePicker"
 position=Vector2.ZERO;size=Vector2(960,540)
 mouse_filter=Control.MOUSE_FILTER_STOP
 var base:=ColorRect.new();base.color=Style.INK;base.size=size;base.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(base)
 Style.line(self,Rect2(32,16,896,2),Style.AMBER)
 var title:=_label("Выбрать дом",Rect2(32,25,896,46),31,BOLD,Style.PAPER)
 title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 var sub:=_label("Дом станет точкой старта. Отношения с фракциями не изменятся.",Rect2(32,76,896,28),16,TEXT,Color("aebac0"))
 sub.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 var i:=0
 for id:String in Homes.SITES:
  var row:Dictionary=Homes.property(id)
  var x:=32.+i*304.
  var button:=Button.new()
  button.name="Faction_"+row.faction;button.set_meta("residence_id",id)
  button.position=Vector2(x,119);button.size=Vector2(288,317)
  button.toggle_mode=true;button.tooltip_text=row.address
  button.pressed.connect(_selection.bind(id));add_child(button)
  cards[id]=button
  _image("res://assets/ui/"+row.faction+".png",Rect2(x+113,130,62,54))
  _label(row.name,Rect2(x+13,181,262,34),25,BOLD,Color(row.accent),true)
  _image(Homes.artwork(id),Rect2(x+27,215,234,150))
  _label(row.address,Rect2(x+14,365,260,32),19,BOLD,Color("f0e5d6"),true)
  _label(row.theme,Rect2(x+14,400,260,24),14,TEXT,Color("a7b3b7"),true)
  i+=1
 var back:=Button.new();back.name="Back";back.text="НАЗАД";back.position=Vector2(32,466);back.size=Vector2(176,51)
 Style.action(back);add_child(back);back.pressed.connect(func():cancelled.emit())
 confirm=Button.new();confirm.name="Settle";confirm.text="ПОСЕЛИТЬСЯ";confirm.position=Vector2(699,466);confirm.size=Vector2(229,51)
 Style.action(confirm,true);add_child(confirm);confirm.pressed.connect(_commit)
 _selection("")
 cards.values()[0].grab_focus()

func _image(path:String,r:Rect2)->void:
 if not ResourceLoader.exists(path):return
 var p:=TextureRect.new();p.texture=load(path)
 p.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;p.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
 p.position=r.position;p.size=r.size;p.mouse_filter=Control.MOUSE_FILTER_IGNORE
 add_child(p)

func _label(words:String,r:Rect2,point:int,font:Font,tint:Color,center:=false)->Label:
 var l:=Label.new();l.text=words;l.position=r.position;l.size=r.size
 l.add_theme_color_override("font_color",tint)
 l.add_theme_font_override("font",font);l.add_theme_font_size_override("font_size",point)
 l.mouse_filter=Control.MOUSE_FILTER_IGNORE
 if center:l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 add_child(l);return l

func _plate(tone:Color,selected:bool)->StyleBoxFlat:
 var s:=StyleBoxFlat.new()
 s.bg_color=Style.PANEL.lerp(tone,.14 if selected else .055)
 s.border_color=tone if selected else Color("50616c")
 s.set_border_width_all(3 if selected else 1);s.set_corner_radius_all(13)
 return s

func _selection(id:String)->void:
 chosen=id;confirm.disabled=id.is_empty()
 for key:String in cards:
  var card:Button=cards[key]
  var tone:=Color(Homes.SITES[key].accent)
  card.set_pressed_no_signal(key==id)
  card.add_theme_stylebox_override("normal",_plate(tone,false))
  card.add_theme_stylebox_override("hover",_plate(tone.lightened(.18),true))
  card.add_theme_stylebox_override("pressed",_plate(tone,true))

func _commit()->void:
 if Homes.SITES.has(chosen):selected.emit(chosen)

func _unhandled_key_input(event:InputEvent)->void:
 if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE:
  get_viewport().set_input_as_handled()
  cancelled.emit()
