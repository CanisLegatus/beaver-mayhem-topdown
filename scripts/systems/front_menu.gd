extends Control
## Illustrated title screen and the shared settings folio.
## Navigation, focus and preferences are live controls over existing game art.
const DIR="res://assets/ui/front_menu/"
const VIEW=Vector2(960,540)
const Save=preload("res://scripts/investigation/save_store.gd")
const Graphics=preload("res://scripts/systems/graphics_settings.gd")
const FurSettings=preload("res://scripts/systems/guard_fur_settings.gd")
const SkySettings=preload("res://scripts/systems/guard_sky_settings.gd")
const CREAM=Color("efe5ce")
const LIGHT=Color("e8bc78")
const DIM=Color("bdc7be")
var shell
var game
var heavy:Font
var reading:Font
const INK=Color("162023")
const TEAL=Color("78c5b0")
var setting_page=""
var actions={}
var page="menu"

class Symbol extends Control:
 var kind:String
 var ink=Color("d9b786")
 func _draw():
  var c=Vector2(size.x*.5,size.y*.5)
  match kind:
   "play":
    draw_colored_polygon(PackedVector2Array([c+Vector2(-6,-9),c+Vector2(8,0),c+Vector2(-6,9)]),ink)
   "save":
    draw_rect(Rect2(c-Vector2(7,8),Vector2(14,16)),ink,false,2)
    draw_rect(Rect2(c-Vector2(4,7),Vector2(8,5)),ink)
    draw_line(c+Vector2(-3,4),c+Vector2(3,4),ink,2,true)
   "load":
    draw_polyline(PackedVector2Array([c+Vector2(-9,6),c+Vector2(-9,-5),c+Vector2(-3,-5),c+Vector2(0,-2),c+Vector2(9,-2),c+Vector2(9,6),c+Vector2(-9,6)]),ink,1.8,true)
    draw_line(c+Vector2(3,-9),c+Vector2(3,-4),ink,1.7,true)
   "gear":
    draw_arc(c,6,0,TAU,24,ink,2,true)
    for i in range(8):
     var p=Vector2.from_angle(i*TAU/8)
     draw_line(c+p*6,c+p*9,ink,2.4,true)
   "display":
    draw_rect(Rect2(c-Vector2(9,7),Vector2(18,12)),ink,false,1.8)
    draw_line(c+Vector2(0,5),c+Vector2(0,9),ink,1.8,true)
    draw_line(c+Vector2(-5,9),c+Vector2(5,9),ink,1.8,true)
   "audio":
    draw_colored_polygon(PackedVector2Array([c+Vector2(-9,-4),c+Vector2(-5,-4),c+Vector2(0,-8),c+Vector2(0,8),c+Vector2(-5,4),c+Vector2(-9,4)]),ink)
    for r in [5,8]:draw_arc(c+Vector2(0,0),r,-.74,.74,12,ink,1.6,true)
   "exit":
    draw_arc(c,8,-.98,4.23,26,ink,1.8,true)
    draw_line(c+Vector2(0,-10),c+Vector2(0,-2),ink,1.9,true)
   "book":
    for sign_value in [-1,1]:
     var v=float(sign_value)
     draw_polyline(PackedVector2Array([c+Vector2(0,7),c+Vector2(v*9,4),c+Vector2(v*9,-7),c+Vector2(0,-4),c+Vector2(0,7)]),ink,1.5,true)
     draw_line(c+Vector2(v*3,-1),c+Vector2(v*7,-2),ink,1.2,true)
   "compass":
    draw_arc(c,8,0,TAU,22,ink,1.3,true)
    draw_colored_polygon(PackedVector2Array([c+Vector2(-3,3),c+Vector2(6,-6),c+Vector2(3,1),c+Vector2(-6,6)]),ink)
   "back":
    draw_polyline(PackedVector2Array([c+Vector2(2,-7),c+Vector2(-5,0),c+Vector2(2,7)]),ink,2,true)
    draw_line(c+Vector2(-4,0),c+Vector2(8,0),ink,1.8,true)
   _:
    draw_arc(c,8,0,TAU,24,ink,1.5,true)
    draw_line(c,c+Vector2(0,4),ink,1.9,true)
    draw_circle(c+Vector2(0,-4),1.2,ink)

func setup(owner,screen_name:String):
 shell=owner;game=shell.game;page=screen_name
 name="FrontMenu"
 size=VIEW;clip_contents=true
 mouse_filter=Control.MOUSE_FILTER_PASS
 heavy=load(DIR+"menu-bold.ttf")
 reading=load(DIR+"menu-text.ttf")
 picture("backdrop",Rect2(Vector2.ZERO,VIEW))
 add_vignette(Vector2(0,177),Vector2(490,363),Color(.014,.026,.031,.94),Color(.014,.026,.031,0.0))
 if page=="menu":landing()
 else:detail_page()

func picture(key:String,area:Rect2)->TextureRect:
 var image=TextureRect.new()
 image.name=key
 image.texture=load(DIR+key+(".webp" if key=="backdrop" else ".png"))
 image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
 image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED if key=="backdrop" else TextureRect.STRETCH_SCALE
 image.position=area.position;image.size=area.size
 image.mouse_filter=Control.MOUSE_FILTER_IGNORE
 add_child(image)
 return image

func add_vignette(at:Vector2,extent:Vector2,left:Color,right:Color):
 var image=TextureRect.new()
 var gradient=Gradient.new()
 gradient.set_color(0,left);gradient.set_color(1,right)
 var tex=GradientTexture2D.new();tex.gradient=gradient;tex.width=256;tex.height=8
 tex.fill_from=Vector2.ZERO;tex.fill_to=Vector2.RIGHT
 image.texture=tex;image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
 image.position=at;image.size=extent;image.mouse_filter=Control.MOUSE_FILTER_IGNORE
 add_child(image)

func label_line(value:String,area:Rect2,px:int,font:Font,color:Color=CREAM)->Label:
 var label=Label.new()
 label.text=value;label.position=area.position;label.size=area.size
 label.add_theme_font_override("font",font)
 label.add_theme_font_size_override("font_size",px)
 label.add_theme_color_override("font_color",color)
 label.add_theme_color_override("font_outline_color",Color(.06,.046,.039,.8))
 label.add_theme_constant_override("outline_size",3)
 label.mouse_filter=Control.MOUSE_FILTER_IGNORE
 label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
 add_child(label)
 return label

func fill(area:Rect2,tint:Color)->ColorRect:
 var panel=ColorRect.new();panel.color=tint;panel.position=area.position;panel.size=area.size
 panel.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(panel)
 return panel

func surface(tint:Color,edge:Color,margin:=16)->StyleBoxFlat:
 var sty=StyleBoxFlat.new();sty.bg_color=tint;sty.border_color=edge
 sty.set_border_width_all(1);sty.set_corner_radius_all(3)
 sty.content_margin_left=margin;sty.content_margin_right=12
 return sty

func button(id:String,caption:String,glyph:String,area:Rect2,action:Callable,primary:bool=false,available:bool=true)->Button:
 var b=Button.new();b.name=id;b.text=caption;b.position=area.position;b.size=area.size
 b.alignment=HORIZONTAL_ALIGNMENT_LEFT
 b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
 b.add_theme_font_override("font",heavy)
 b.add_theme_font_size_override("font_size",19 if primary else 17)
 b.add_theme_color_override("font_color",INK if primary else CREAM)
 b.add_theme_color_override("font_hover_color",INK if primary else Color.WHITE)
 b.add_theme_color_override("font_pressed_color",INK if primary else CREAM)
 b.add_theme_color_override("font_hover_pressed_color",INK if primary else CREAM)
 b.add_theme_color_override("font_focus_color",INK if primary else CREAM)
 b.add_theme_color_override("font_disabled_color",Color("aab0a6"))
 var pad=16 if glyph.is_empty() else 44
 b.add_theme_stylebox_override("normal",surface(LIGHT if primary else Color("#142024ee"),Color("#e8bc78" if primary else "#465753"),pad))
 b.add_theme_stylebox_override("hover",surface(Color("#ffe0a6") if primary else Color("#314846"),TEAL,pad))
 b.add_theme_stylebox_override("pressed",surface(Color("#d4a865") if primary else Color("#375354"),TEAL,pad))
 b.add_theme_stylebox_override("disabled",surface(Color("#152021cf"),Color("#405050"),pad))
 var focus=surface(Color.TRANSPARENT,LIGHT);focus.draw_center=false;focus.set_border_width_all(2)
 b.add_theme_stylebox_override("focus",focus)
 b.disabled=not available
 b.pressed.connect(func():game.sound.play_sfx("ui");action.call())
 add_child(b);actions[id]=b
 if not glyph.is_empty():
  var icon=Symbol.new();icon.kind=glyph
  icon.ink=INK if primary else TEAL if available else DIM.darkened(.22)
  icon.position=Vector2(12,(area.size.y-22)*.5);icon.size=Vector2(22,22)
  icon.mouse_filter=Control.MOUSE_FILTER_IGNORE;b.add_child(icon)
 return b

func landing():
 if preload("res://scripts/jobs/guard_lab_gate.gd").enabled() and game.lab_front:
  label_line("Испытательный полигон",Rect2(44,211,345,30),22,heavy,LIGHT)
  button("Districts","Тестовые локации","compass",Rect2(44,254,286,48),func():shell.open_test_options("menu"),true)
  button("Campaign","Загрузить мир","play",Rect2(44,313,286,48),game._boot_campaign_routes)
  button("Exit","Выйти из игры","exit",Rect2(44,372,286,48),func():game.show_screen("menu_exit"))
 else:
  var save=latest_save()
  var rows=[
   ["NewGame","Новая игра","play",game.open_new_game,true],
   ["Continue","Продолжить","save",func():load_slot(save),save!=""],
   ["Load","Сохранения","load",func():game.show_screen("menu_load"),true],
   ["Settings","Настройки","gear",func():shell.open_graphics("menu"),true],
   ["Exit","Выход","exit",func():game.show_screen("menu_exit"),true],
  ]
  if not save.is_empty():
   var first=rows.pop_front();rows.insert(1,first)
  for i in rows.size():
   var item=rows[i]
   var b=button(item[0],item[1],item[2],Rect2(44,213+i*51,238,45),item[3],i==0,item[4])
   if item[0]=="Continue" and not item[4]:b.tooltip_text="Пока нет сохранения."
  button("Guide","Как играть","book",Rect2(44,475,154,44),func():game.show_screen("menu_help"))
  button("Districts","Полигон","compass",Rect2(206,475,148,44),func():shell.open_test_options("menu"))
 var edition:=str(ProjectSettings.get_setting("beaver_release/title","")).strip_edges()
 fill(Rect2(617,476,323,43),Color("#121d22ed"))
 fill(Rect2(617,476,2,43),TEAL)
 var release_title=label_line(edition,Rect2(632,477,220,40),16,reading)
 release_title.name="ReleaseTitle"
 release_title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
 var chip=label_line("v"+str(ProjectSettings.get_setting("application/config/version")),Rect2(853,477,73,40),16,heavy,LIGHT)
 chip.name="BuildVersion";chip.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
 var focused:Array=actions.values().filter(func(b):return not b.disabled)
 for i in focused.size():
  var b:Button=focused[i]
  b.focus_neighbor_top=b.get_path_to(focused[posmod(i-1,focused.size())])
  b.focus_neighbor_bottom=b.get_path_to(focused[(i+1)%focused.size()])

func detail_page():
 var headline:String={"menu_load":"Сохранения","menu_settings":"Настройки","menu_help":"Как играть","menu_exit":"Выйти из игры?","menu_audio":"Настройки","graphics":"Настройки"}.get(page,"Меню")
 fill(Rect2(285,38,643,464),Color("#122024f7"))
 fill(Rect2(285,38,643,1),Color("#6f7966"))
 fill(Rect2(285,39,2,462),LIGHT)
 label_line(headline,Rect2(313,54,582,52),34,heavy,CREAM)
 fill(Rect2(313,111,582,1),Color("#52625b"))
 if page=="menu_load":
  label_line("Выбери мир, который хочешь продолжить.",Rect2(313,118,582,32),17,reading,DIM)
  var slots=save_slots()
  for i in slots.size():
   var slot:String=slots[i][0]
   var present=FileAccess.file_exists(slot)
   var stamp_text=_save_stamp(slot) if present else "Нет сохранения"
   var row=button("Slot"+str(i),slots[i][1],"save",Rect2(313,157+65*i,582,52),func():load_slot(slot),false,present)
   row.tooltip_text=stamp_text
   for state in ["normal","hover","pressed","disabled"]:row.get_theme_stylebox(state).content_margin_right=190
   var stamp=label_line(stamp_text,Rect2(702,157+65*i,175,52),14,reading,DIM)
   stamp.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
  if slots.size()==1 and slots[0][0]==Save.WORLD_30X_NORTH_COAST_PATH and FileAccess.file_exists(Save.WORLD_30X_DISTRICT_IDENTITY_PATH):
   label_line("Сохранение прежней карты осталось на устройстве.",Rect2(313,224,582,28),16,reading,DIM)
   label_line("Северная гавань использует отдельное сохранение.",Rect2(313,254,582,28),16,reading,DIM)
  if slots.size()==1 and slots[0][0]==Save.WORLD_30X_DISTRICT_IDENTITY_PATH and FileAccess.file_exists(Save.WORLD_30X_NEIGHBORHOODS_PATH):
   label_line("Сохранение прежней карты осталось на устройстве.",Rect2(313,224,582,28),16,reading,DIM)
   label_line("Мегаполис V7 использует отдельное сохранение.",Rect2(313,254,582,28),16,reading,DIM)
 elif page in ["graphics","menu_audio","menu_settings"]:
  settings_content("audio" if page=="menu_audio" else "graphics")
  return
 elif page=="menu_help":
  controls_text(false)
 elif page=="menu_exit":
  label_line("Сохранённые игры останутся на устройстве.",Rect2(313,147,582,44),18,reading,DIM)
  button("Quit","Выйти","exit",Rect2(313,229,205,48),func():get_tree().quit(),true)
 button("Back","Назад","back",Rect2(715,438,180,44),return_from_detail)

func settings_switch(tab:String):
 var focused=get_viewport().gui_get_focus_owner()
 var focus_id:StringName=focused.name if is_instance_valid(focused) and focused.get_parent()==self else &""
 for child in get_children():
  remove_child(child);child.queue_free()
 actions.clear()
 picture("backdrop",Rect2(Vector2.ZERO,VIEW))
 add_vignette(Vector2(0,177),Vector2(490,363),Color(.014,.026,.031,.94),Color(.014,.026,.031,0.0))
 fill(Rect2(285,38,643,464),Color("#122024f7"))
 fill(Rect2(285,38,643,1),Color("#6f7966"));fill(Rect2(285,39,2,462),LIGHT)
 label_line("Настройки",Rect2(313,54,582,52),34,heavy,CREAM)
 fill(Rect2(313,111,582,1),Color("#52625b"))
 settings_content(tab)
 if not focus_id.is_empty():
  var replacement=get_node_or_null(NodePath(focus_id)) as Control
  if replacement:replacement.grab_focus.call_deferred()

func settings_content(tab:String):
 setting_page=tab
 var tabs:Array[Button]=[]
 for i in 3:
  var id:String=["graphics","audio","controls"][i]
  tabs.append(button("Tab_"+id,["Графика","Звук","Управление"][i],["display","audio","compass"][i],Rect2(313+i*197,121,188,44),func():settings_switch(id),id==tab))
 for i in tabs.size():
  if i>0:tabs[i].focus_neighbor_left=tabs[i].get_path_to(tabs[i-1])
  if i<tabs.size()-1:tabs[i].focus_neighbor_right=tabs[i].get_path_to(tabs[i+1])
 var status=label_line("",Rect2(313,445,386,36),15,reading,Color("#ffac89"))
 if tab=="graphics":
  var compact:bool=game.low_quality
  graphic_option("Resolution","Разрешение",["Исходное","720p","540p"],Graphics.RESOLUTIONS.find(game.graphics.resolution),169 if compact else 177,func(index):return game.set_render_resolution(Graphics.RESOLUTIONS[index]),status)
  if not compact:label_line("Исходное — пиксель в пиксель. 720p и 540p снижают нагрузку.",Rect2(313,220,582,22),16,reading,DIM)
  graphic_option("Camera","Масштаб камеры",["Обычный","Ближе","Крупный"],game.graphics.camera_index,214 if compact else 244,game.set_camera_preset,status)
  toggle_row("Quality","Эффекты",["Высокие","Низкие"][int(game.low_quality)],259 if compact else 291,func():shell.toggle_quality(game.mode);return OK,status)
  if compact:
   graphic_option("RoadHeadlights","Свет фар на дороге",["Выключен","Включён"],int(game.graphics.street_headlights_low),304,game.set_street_headlights_low,status)
  graphic_option("DogFur","Детализация шерсти Жучки",FurSettings.NAMES,FurSettings.read(),349 if compact else 338,func(index):return FurSettings.write(index),status)
  graphic_option("GuardSky","Небо сторожки",SkySettings.NAMES,SkySettings.read(),394 if compact else 385,func(index):return SkySettings.write(index),status)
 elif tab=="audio":
  toggle_row("Sfx","Игровые звуки",_on(not game.sound.muted),177,func():game.sound.muted=not game.sound.muted;return OK,status)
  toggle_row("Music","Музыка",_on(not game.sound.music_muted),230,func():game.sound.toggle_music();return OK,status)
  graphic_option("CarRadio","Авторадио",["0%","25%","50%","75%","100%"],int(game.sound.radio_level/25),283,func(index):game.sound.radio_level=index*25;return OK,status)
  label_line("Авторадио регулируется отдельно от музыки.",Rect2(313,334,582,30),16,reading,DIM)
  button("AudioCredits","Авторы и лицензии","book",Rect2(641,372,254,44),func():shell.audio_credits("settings"))
 elif tab=="controls":
  controls_text(true)
  toggle_row("Motion3D","Движение камеры 3D",_on(game.graphics.interior_motion),378,func():return game.graphics.set_interior_motion(int(not game.graphics.interior_motion)),status)
 button("Back","Назад","back",Rect2(715,438,180,44),return_from_detail)

func controls_text(tabs:bool):
 var y=177 if tabs else 131
 label_line("Телефон",Rect2(313,y,582,24),16,heavy,TEAL)
 label_line("Левый стик — движение · Правый — прицел и атака",Rect2(313,y+23,582,26),17,reading)
 label_line("В 3D удерживай выстрел и веди пальцем для поворота",Rect2(313,y+48,582,26),17,reading)
 label_line("ПК",Rect2(313,y+78,582,24),16,heavy,TEAL)
 label_line("WASD — движение · Мышь — прицел · E — действие",Rect2(313,y+101,582,26),17,reading)
 label_line("M — карта · I — инвентарь · J — журнал · Esc — пауза",Rect2(313,y+125,582,26),17,reading)
 label_line("F5 — сохранить · F9 — загрузить",Rect2(313,y+149,582,26),17,reading)

func _on(enabled:bool)->String:return "Включено" if enabled else "Выключено"

func toggle_row(id:String,title0:String,value:String,y:int,apply:Callable,status:Label):
 label_line(title0,Rect2(313,y,315,44),18,reading)
 button(id,value,"",Rect2(641,y,254,44),func():
  var rc:int=apply.call()
  if not is_inside_tree():return
  settings_switch(setting_page)
  if rc!=OK:
   var replacement=get_node_or_null("SettingsStatus")
   if replacement:replacement.text="Не удалось сохранить настройки."
 )
 status.name="SettingsStatus"

func return_from_detail():
 if page=="graphics":shell.close_graphics()
 elif page=="menu_audio":game.show_screen(shell.front_audio_return)
 else:game.show_screen("menu")

func graphic_option(id:String,caption:String,choices:Array,selected:int,y:int,apply:Callable,status:Label):
 label_line(caption,Rect2(313,y,315,44),18,reading)
 var control=OptionButton.new()
 control.name=id;control.position=Vector2(641,y);control.size=Vector2(254,44)
 control.add_theme_font_override("font",heavy)
 control.add_theme_font_size_override("font_size",16)
 control.add_theme_color_override("font_color",CREAM)
 control.add_theme_stylebox_override("normal",surface(INK,Color("#465753")))
 control.add_theme_stylebox_override("hover",surface(Color("#314846"),TEAL))
 control.add_theme_stylebox_override("pressed",surface(Color("#375354"),TEAL))
 var popup=control.get_popup()
 popup.add_theme_font_override("font",reading)
 popup.add_theme_font_size_override("font_size",17)
 popup.add_theme_constant_override("v_separation",24)
 popup.add_theme_stylebox_override("panel",surface(INK,TEAL))
 for choice in choices:control.add_item(choice)
 control.select(selected)
 control.item_selected.connect(func(index):
  game.sound.play_sfx("ui")
  status.text="" if apply.call(index)==OK else "Не удалось сохранить настройки."
 )
 add_child(control)

func _save_stamp(path:String)->String:
 var tz=Time.get_time_zone_from_system()
 var stamp=Time.get_datetime_dict_from_unix_time(FileAccess.get_modified_time(path)+int(tz.bias)*60)
 return "%02d.%02d.%04d  %02d:%02d"%[stamp.day,stamp.month,stamp.year,stamp.hour,stamp.minute]

func save_slots()->Array:
 if is_instance_valid(game.level) and game.level.model.generation==Save.FixedSave.GEN:
  var slot:=Save.fixed_path_for(game.level.model)
  if slot==Save.WORLD_30X_NORTH_COAST_PATH:return [[slot,"Мегаполис ×30 · Северная гавань"]]
  if slot==Save.WORLD_30X_DISTRICT_IDENTITY_PATH:return [[slot,"Мегаполис ×30 · Характер районов"]]
  if slot==Save.WORLD_30X_INNER_REPLAN_PATH:return [[slot,"Мегаполис ×30 · Внутренняя перепланировка"]]
  if slot==Save.WORLD_30X_INNER_THROUGH_STREETS_PATH:return [[slot,"Мегаполис ×30 · Сквозные улицы"]]
  if slot==Save.WORLD_30X_INNER_DISTRICTS_PATH:return [[slot,"Мегаполис ×30 · Внутренние улицы"]]
  if slot==Save.WORLD_30X_NEIGHBORHOODS_PATH:return [[slot,"Мегаполис ×30 · Новые кварталы"]]
  if slot==Save.WORLD_30X_METROPOLIS_V2_PATH:return [[slot,"Мегаполис ×30 · Версия 2"]]
  if slot==Save.WORLD_30X_METROPOLIS_PATH:return [[slot,"Мегаполис ×30 · Версия 1"]]
  if slot==Save.WORLD_30X_PATH:return [[slot,"Большой мир ×30"]]
  return []
 if "--world-30x-metropolis-v1" in OS.get_cmdline_user_args():return [[Save.WORLD_30X_METROPOLIS_PATH,"Мегаполис ×30 · Версия 1"]]
 if "--world-30x-metropolis-v2" in OS.get_cmdline_user_args():return [[Save.WORLD_30X_METROPOLIS_V2_PATH,"Мегаполис ×30 · Версия 2"]]
 if "--district-identity-v7" in OS.get_cmdline_user_args():return [[Save.WORLD_30X_DISTRICT_IDENTITY_PATH,"Мегаполис ×30 · Характер районов"]]
 if "--inner-districts-v6" in OS.get_cmdline_user_args():return [[Save.WORLD_30X_INNER_REPLAN_PATH,"Мегаполис ×30 · Внутренняя перепланировка"]]
 if "--inner-districts-v5" in OS.get_cmdline_user_args():return [[Save.WORLD_30X_INNER_THROUGH_STREETS_PATH,"Мегаполис ×30 · Сквозные улицы"]]
 if "--inner-districts-v4" in OS.get_cmdline_user_args():return [[Save.WORLD_30X_INNER_DISTRICTS_PATH,"Мегаполис ×30 · Внутренние улицы"]]
 if "--world-30x-metropolis-v3" in OS.get_cmdline_user_args():return [[Save.WORLD_30X_NEIGHBORHOODS_PATH,"Мегаполис ×30 · Новые кварталы"]]
 if preload("res://scripts/world/north_coast.gd").requested():return [[Save.WORLD_30X_NORTH_COAST_PATH,"Мегаполис ×30 · Северная гавань"]]
 if game.metropolis_requested():return [[Save.WORLD_30X_DISTRICT_IDENTITY_PATH,"Мегаполис ×30 · Характер районов"]]
 if game.fixed_world_requested():return [[Save.WORLD_30X_PATH,"Большой мир ×30"]]
 if world_10x_menu():return [[Save.WORLD_10X_PATH,"Тестовый мир ×10"]]
 return [[Save.DISTRICT_STREETS_PATH,"Мир с новыми улицами"],[Save.DISTRICT_PATH,"Процедурный мир"],
  [Save.PATH,"Классическая кампания"],[Save.DISTRICT_LARGE_TEST_PATH,"Большой мир · Районы"]]

func world_10x_menu()->bool:
 return OS.has_feature("world_10x_experiment") or "--world-10x-experiment" in OS.get_cmdline_user_args()

func latest_save()->String:
 var slots:=save_slots()
 var newest=""
 var time=-1
 if slots.size()==4:slots=[slots[3],slots[0],slots[1],slots[2]]
 for row in slots:
  var slot:String=row[0]
  if not FileAccess.file_exists(slot):continue
  var stamp=FileAccess.get_modified_time(slot)
  if stamp>time:time=stamp;newest=slot
 return newest

func load_slot(slot:String):
 if slot.is_empty():return
 var result=Save.new().load_game(game,slot)
 if result==OK:return
 if not is_inside_tree():return
 var message=get_node_or_null("LoadFailure") as Label
 if message==null:
  var area:=Rect2(313,440,388,42) if page=="menu_load" else Rect2(367,475,235,45)
  fill(area,Color("#1c292bf2"))
  message=label_line("",area.grow(-6),16,reading,Color("#ffb498"))
  message.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
  message.name="LoadFailure"
 message.text="Не удалось открыть сохранение."
 message.tooltip_text=error_string(result)
