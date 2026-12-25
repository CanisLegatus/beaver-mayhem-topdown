extends RefCounted
## One field-book for equipment, the character and factions. No save data owned here.
const TITLES:={"inventory":"Инвентарь","character":"Персонаж","factions":"Фракции"}
const TITLES_LONG:={"inventory":"Снаряжение","character":"Характеристики","factions":"Отношения с фракциями"}
const INK=Color("162023")
const PAPER=Color("efe5ce")
const GOLD=Color("e8bc78")
const TEAL=Color("78c5b0")
const TEXT_FONT=preload("res://assets/ui/front_menu/menu-text.ttf")
const HEAD_FONT=preload("res://assets/ui/front_menu/menu-bold.ttf")

static func rule(parent:Control, at:Vector2, extent:Vector2, color:Color)->void:
 var r=ColorRect.new();r.position=at;r.size=extent;r.color=color;r.mouse_filter=Control.MOUSE_FILTER_IGNORE;parent.add_child(r)

static func box(fill:Color,border:Color)->StyleBoxFlat:
 var s=StyleBoxFlat.new();s.bg_color=fill;s.border_color=border;s.set_border_width_all(1);s.set_corner_radius_all(3)
 s.content_margin_left=8;s.content_margin_right=8
 return s

static func tab(view, parent:Control, key:String, x:int, active:bool)->void:
 var b:Button=view.button(parent,TITLES[key],Vector2(x,55),Vector2(154,46),func():view.open_dossier(key))
 b.name="Tab"+key.capitalize()
 b.add_theme_stylebox_override("normal",box(Color("253633") if active else Color("1a2629"),Color("7d795e") if active else Color("384447")))
 b.add_theme_font_override("font",HEAD_FONT if active else TEXT_FONT);b.add_theme_color_override("font_color",GOLD if active else PAPER)
 b.toggle_mode=true;b.button_pressed=active
 if active:b.add_theme_stylebox_override("pressed",box(Color("2a3731"),Color("b19c71")))
 if active:rule(parent,Vector2(x+2,99),Vector2(150,2),GOLD)

static func build(view,key:String)->Control:
 var root=Control.new();root.name="FieldDossier";root.size=Vector2(960,540);root.mouse_filter=Control.MOUSE_FILTER_PASS;view.panel.add_child(root)
 rule(root,Vector2(28,114),Vector2(904,1),Color("42514c"))
 var title:Label=view.label(root,TITLES_LONG[key],Vector2(28,9),32,PAPER);title.add_theme_font_override("font",HEAD_FONT)
 var label:Label=view.label(root,"ПОЛЕВОЙ БЛОКНОТ",Vector2(704,20),15,TEAL);label.add_theme_font_override("font",HEAD_FONT)
 var index=0
 for t:String in TITLES:tab(view,root,t,28+index*159,key==t);index+=1
 var body=Control.new();body.name="Body";body.position=Vector2(28,121);body.size=Vector2(904,354);body.mouse_filter=Control.MOUSE_FILTER_PASS;body.clip_contents=true;root.add_child(body)
 rule(root,Vector2(28,480),Vector2(904,1),Color("42514c"))
 var close:Button=view.button(root,"В игру" if not view.game.administration_open else "В администрацию",Vector2(742,486),Vector2(190,46),view.game.resume);close.name="DossierClose"
 if key=="factions":
  var map:Button=view.button(root,"Карта районов",Vector2(28,486),Vector2(176,46),func():view.strategy_menu("territory"));map.name="DossierMap"
  var news:Button=view.button(root,"Сводка",Vector2(212,486),Vector2(116,46),func():view.strategy_menu("news"));news.name="DossierNews"
  if view.game.can_issue_civic_orders():
   var orders:Button=view.button(root,"Поручения и вклады",Vector2(336,486),Vector2(223,46),func():view.strategy_menu("orders"));orders.name="DossierOrders"
 return body
