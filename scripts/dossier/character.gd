extends RefCounted
## Character dossier. Numbers come from active game systems, not a second RPG model.
const Balance=preload("res://scripts/balance.gd")
const Looks=preload("res://scripts/systems/family_looks.gd")
const Bold=preload("res://assets/ui/front_menu/menu-bold.ttf")
const Text=preload("res://assets/ui/front_menu/menu-text.ttf")
const INK=Color("162023")
const LIGHT=Color("efe5ce")
const MUTED=Color("afbab4")
const AMBER=Color("e8bc78")
const TEAL=Color("78c5b0")
const RED=Color("e89683")
const LINE=Color("40504c")
const SECTIONS=[
 ["vital","Состояние","Здоровье, броня и заряд"],
 ["traits","Характеристики","Параметры и эффекты"],
 ["records","Статистика","Показатели прохождения"],
]

static func build(view,body:Control)->void:
 var g=view.game
 var selected:=str(view.dossier_state.get("character_section","vital"))
 if not selected in ["vital","traits","records"]:selected="vital"
 var rail:=_panel(body,Rect2(0,0,278,354),Color("1c2929"))
 var page:=_panel(body,Rect2(292,0,612,354),INK)
 var photo:=TextureRect.new()
 photo.name="CharacterPortrait";photo.position=Vector2(12,13);photo.size=Vector2(91,105)
 photo.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
 photo.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
 photo.mouse_filter=Control.MOUSE_FILTER_IGNORE
 var look_id:=int(g.player_look_id)
 if not Looks.valid_id(look_id):look_id=Looks.CLASSIC
 photo.texture=load("res://assets/family/portraits/%02d.png"%look_id)
 rail.add_child(photo)
 _label(rail,"ЛИЧНОЕ ДЕЛО",Rect2(111,19,152,23),15,AMBER,true)
 _label(rail,"Бобр",Rect2(111,45,152,33),28,LIGHT,true)
 _label(rail,Looks.NAMES[look_id-1],Rect2(111,80,155,25),16,MUTED)
 _line(rail,Rect2(12,126,254,1),LINE)
 for i in SECTIONS.size():
  var row:Array=SECTIONS[i]
  var key:String=row[0]
  _section_button(rail,key,row[1],row[2],i,key==selected,func():
   view.dossier_state["character_section"]=key
   view.open_dossier("character"))
 _label(rail,"МЕТРОПОЛИС  /  ДОСЬЕ",Rect2(14,319,254,21),14,MUTED,true)
 match selected:
  "traits":_traits(page,g)
  "records":_records(page,g)
  _:_vital(page,g)

static func read(g)->Dictionary:
 var has_player:bool=is_instance_valid(g.player)
 var speed:float=g.player_walk_speed()
 var charge:float=clampf(g.jigota_charge.remaining(),0.,g.jigota_charge.DURATION)
 var damage_level:=int(g.damage_level)
 var rate_level:=int(g.rate_level)
 return {
  "hp":float(g.player.hp) if has_player else -1.,
  "max_hp":float(g.player.max_hp) if has_player else -1.,
  "armor":int(g.inventory.armor),
  "speed":roundi(100.*speed/Balance.PLAYER_SPEED),
  "charge":charge,
  "charge_fraction":charge/g.jigota_charge.DURATION,
  "damage":roundi(Balance.LOG_DAMAGE*(1.+.25*damage_level)),
  "rate":Balance.FIRE_INTERVAL/(1.+float(rate_level)*Balance.RATE_STEP)*(g.jigota_charge.SPENT_FIRE_CYCLE if charge<=0. else 1.),
  "damage_level":damage_level,
  "rate_level":rate_level,
  "kills":int(g.kills),
  "cash":int(g.money),
  "elapsed":maxf(0.,float(g.elapsed)),
  "weapon":str(g.equipment.held_name()),
 }

static func _vital(page:Control,g)->void:
 _heading(page,"СОСТОЯНИЕ","Здоровье и джиготность")
 var data:=read(g)
 var hp_value:=_label(page,"",Rect2(350,82,238,28),24,LIGHT,true,HORIZONTAL_ALIGNMENT_RIGHT)
 _label(page,"Здоровье",Rect2(22,82,310,28),20,LIGHT,true)
 var hp_progress:=_meter(page,Rect2(22,116,566,7),TEAL)
 var armor_value:=_row(page,143,"Защита","Постоянные улучшения брони","%d / 4"%data.armor)
 var charge_value:=_label(page,"",Rect2(338,199,250,27),23,AMBER,true,HORIZONTAL_ALIGNMENT_RIGHT)
 _label(page,"Джиготность",Rect2(22,199,300,27),20,LIGHT,true)
 var progress:=_meter(page,Rect2(22,233,566,7),AMBER)
 var note:=_label(page,"",Rect2(22,251,565,53),17,MUTED)
 note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 _line(page,Rect2(22,309,566,1),LINE)
 _label(page,"Полный заряд действует 2 часа реального времени.",Rect2(22,316,565,24),16,MUTED)
 var update:=func():
  var d:=read(g)
  hp_value.text="%d / %d"%[ceili(d.hp),ceili(d.max_hp)] if d.max_hp>0 else "—"
  hp_progress.value=clampf(d.hp/maxf(d.max_hp,1.),0.,1.)
  hp_value.modulate=RED if d.max_hp>0 and d.hp/d.max_hp<.3 else LIGHT
  armor_value.text="%d / 4"%d.armor
  charge_value.text="%d%%  ·  %s"%[ceili(d.charge_fraction*100.),_clock(ceili(d.charge))] if d.charge>0. else "Исчерпана"
  progress.value=d.charge_fraction
  note.text="Обычный рывок требует заряда." if d.charge>0. else "Ходьба на 24% медленнее; обычный рывок недоступен. Поленомёт стреляет реже."
 update.call()
 var timer:=Timer.new();timer.wait_time=1.;timer.autostart=true;timer.process_mode=Node.PROCESS_MODE_ALWAYS
 page.add_child(timer);timer.timeout.connect(update)

static func _traits(page:Control,g)->void:
 _heading(page,"ХАРАКТЕРИСТИКИ","Возможности героя")
 var data:=read(g)
 _row(page,77,"Боевая мощь","Урон стандартного поленомёта с улучшениями.","%d"%data.damage)
 _row(page,131,"Подвижность","Скорость ходьбы сейчас; 100% — без эффектов.","%d%%"%data.speed)
 _row(page,185,"Запас здоровья","Максимальный запас здоровья с бронёй.","%d"%int(data.max_hp))
 _row(page,239,"Темп стрельбы","Интервал выстрелов стандартного поленомёта.","%.2f с"%data.rate)
 _label(page,"Сила, ловкость и IQ как отдельные шкалы не измеряются.",Rect2(22,313,565,27),16,MUTED)

static func _records(page:Control,g)->void:
 _heading(page,"ПРОХОЖДЕНИЕ","Статистика героя")
 var data:=read(g)
 _row(page,77,"Наличные","Текущий кошелёк.","$%d"%data.cash)
 _row(page,131,"Побеждённые противники","Игровой счётчик за это прохождение.","%d"%data.kills)
 _row(page,185,"Время прохождения","Учтённое игрой время, не время по часам.","%s"%_clock(int(data.elapsed)))
 _row(page,239,"Скорость стрельбы","Поленомёт: базовый интервал с улучшениями и зарядом.","%.2f с"%data.rate)
 var held:=_label(page,"Выбрано: "+str(data.weapon),Rect2(22,314,565,26),16,MUTED)
 held.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS

static func _clock(seconds:int)->String:
 var h:=floori(seconds/3600.);var m:=floori(seconds/60.)%60
 return "%d:%02d:%02d"%[h,m,seconds%60] if h>0 else "%02d:%02d"%[m,seconds%60]

static func _heading(page:Control,eyebrow:String,heading:String)->void:
 _label(page,eyebrow,Rect2(22,9,565,20),14,AMBER,true)
 _label(page,heading,Rect2(22,28,565,34),28,LIGHT,true)
 _line(page,Rect2(22,68,566,1),LINE)

static func _row(page:Control,y:int,title:String,description:String,value:String)->Label:
 _label(page,title,Rect2(22,y,415,24),19,LIGHT,true)
 _label(page,description,Rect2(22,y+24,540,20),16,MUTED)
 _line(page,Rect2(22,y+48,566,1),LINE)
 return _label(page,value,Rect2(426,y-1,162,28),23,TEAL,true,HORIZONTAL_ALIGNMENT_RIGHT)

static func _section_button(rail:Control,key:String,title:String,subtitle:String,index:int,active:bool,action:Callable)->void:
 var button:=Button.new()
 button.name="Character_"+key
 button.position=Vector2(12,138+index*55)
 button.size=Vector2(254,50)
 button.tooltip_text=title
 button.add_theme_stylebox_override("normal",_box(Color("253b38") if active else Color("1c2929"),TEAL if active else LINE))
 button.add_theme_stylebox_override("hover",_box(Color("304641"),TEAL))
 button.add_theme_stylebox_override("pressed",_box(Color("253b38"),AMBER))
 var focus:=_box(Color(0,0,0,0),AMBER);button.add_theme_stylebox_override("focus",focus)
 rail.add_child(button);button.pressed.connect(action)
 _label(button,title,Rect2(12,3,226,23),18,LIGHT,true)
 _label(button,subtitle,Rect2(12,26,226,20),15,MUTED)

static func _label(parent:Control,value:String,rect:Rect2,font_size:int,tint:Color,strong:=false,align:=HORIZONTAL_ALIGNMENT_LEFT)->Label:
 var l:=Label.new();l.position=rect.position
 l.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
 l.horizontal_alignment=align;l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
 l.mouse_filter=Control.MOUSE_FILTER_IGNORE
 l.add_theme_color_override("font_color",tint)
 l.add_theme_font_override("font",Bold if strong else Text)
 l.add_theme_font_size_override("font_size",font_size)
 l.text=value
 parent.add_child(l);l.size=rect.size;return l

static func _line(parent:Control,rect:Rect2,color:Color)->void:
 var line:=ColorRect.new();line.position=rect.position;line.size=rect.size;line.color=color
 line.mouse_filter=Control.MOUSE_FILTER_IGNORE;parent.add_child(line)

static func _panel(parent:Control,rect:Rect2,color:Color)->Panel:
 var p:=Panel.new();p.position=rect.position;p.size=rect.size;p.mouse_filter=Control.MOUSE_FILTER_IGNORE
 p.add_theme_stylebox_override("panel",_box(color,LINE));parent.add_child(p);return p

static func _meter(parent:Control,rect:Rect2,color:Color)->ProgressBar:
 var bar:=ProgressBar.new();bar.max_value=1.;bar.step=0.;bar.show_percentage=false
 bar.position=rect.position;bar.size=rect.size;bar.mouse_filter=Control.MOUSE_FILTER_IGNORE
 bar.add_theme_stylebox_override("background",_box(Color("31413e"),Color("31413e"),0))
 bar.add_theme_stylebox_override("fill",_box(color,color,0))
 parent.add_child(bar);return bar

static func _box(fill:Color,edge:Color,width:=1)->StyleBoxFlat:
 var s:=StyleBoxFlat.new();s.bg_color=fill;s.border_color=edge;s.set_border_width_all(width)
 s.set_corner_radius_all(3);return s
