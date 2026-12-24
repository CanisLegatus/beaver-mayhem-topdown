extends Control
## Live game controls rendered over a clean, fixed 16:9 art plate.
## The text, slots and button states are UI, not part of the background.
const DIR="res://assets/ui/front_menu/"
const VIEW=Vector2(960,540)
const Save=preload("res://scripts/investigation/save_store.gd")
const Graphics=preload("res://scripts/systems/graphics_settings.gd")
const CREAM=Color("f7ead0")
const LIGHT=Color("f3bb76")
const DIM=Color("aaa89d")
var shell
var game
var heavy:Font
var reading:Font
var plates={}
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
 for key in ["plate_primary","plate_dark","plate_info","plate_hover"]:plates[key]=load(DIR+key+".png")
 picture("backdrop",Rect2(Vector2.ZERO,VIEW))
 add_vignette(Vector2(0,187),Vector2(348,353),Color(.01,.012,.017,.44),Color(.01,.012,.017,0.0))
 var version="v"+str(ProjectSettings.get_setting("application/config/version"))
 picture("plate_info",Rect2(120,176,90,25))
 var chip=label_line(version,Rect2(120,177,90,22),13,heavy,LIGHT)
 chip.name="BuildVersion"
 chip.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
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

func button_panel(key:String,tint:Color=Color.WHITE)->StyleBoxTexture:
 var plate=StyleBoxTexture.new()
 plate.texture=plates[key]
 # Scale the painted bevel as a single piece; slicing creates seams through its chamfers.
 for side in [SIDE_LEFT,SIDE_RIGHT]:plate.set_content_margin(side,52 if side==SIDE_LEFT else 9)
 for side in [SIDE_TOP,SIDE_BOTTOM]:plate.set_content_margin(side,4)
 plate.modulate_color=tint
 return plate

func button(id:String,caption:String,glyph:String,area:Rect2,action:Callable,primary:bool=false,available:bool=true)->Button:
 var b=Button.new();b.name=id;b.text=caption;b.position=area.position;b.size=area.size
 b.alignment=HORIZONTAL_ALIGNMENT_LEFT
 b.add_theme_font_override("font",heavy)
 b.add_theme_font_size_override("font_size",18 if primary else 16)
 b.add_theme_color_override("font_color",Color("fff0ca") if primary else CREAM)
 b.add_theme_color_override("font_hover_color",Color("fff4db"))
 b.add_theme_color_override("font_pressed_color",Color("f1c782"))
 b.add_theme_color_override("font_disabled_color",Color("a7a196"))
 b.add_theme_color_override("font_outline_color",Color("171313"))
 b.add_theme_constant_override("outline_size",4)
 var normal="plate_primary" if primary else "plate_dark"
 b.add_theme_stylebox_override("normal",button_panel(normal))
 b.add_theme_stylebox_override("hover",button_panel("plate_primary" if primary else "plate_hover",Color(1.11,1.09,1)))
 b.add_theme_stylebox_override("pressed",button_panel(normal,Color(.82,.76,.66)))
 b.add_theme_stylebox_override("disabled",button_panel("plate_dark",Color(.67,.66,.62,.85)))
 var focus=StyleBoxFlat.new();focus.draw_center=false;focus.border_color=Color("e9be79")
 focus.set_border_width_all(1);focus.set_corner_radius_all(7)
 b.add_theme_stylebox_override("focus",focus)
 b.disabled=not available
 b.pressed.connect(func():game.sound.play_sfx("ui");action.call())
 add_child(b);actions[id]=b
 var icon=Symbol.new();icon.kind=glyph
 icon.ink=Color("ffda84") if primary else Color("d7b995") if available else Color("8b8478")
 icon.position=Vector2(16,(area.size.y-22)*.5);icon.size=Vector2(22,22)
 icon.mouse_filter=Control.MOUSE_FILTER_IGNORE;b.add_child(icon)
 return b

func landing():
 if preload("res://scripts/jobs/guard_lab_gate.gd").enabled() and game.lab_front:
  label_line("ИСПЫТАТЕЛЬНЫЙ ПОЛИГОН",Rect2(52,208,360,35),22,heavy,LIGHT)
  button("Districts","ТЕСТОВЫЕ ЛОКАЦИИ","compass",Rect2(52,254,286,49),func():shell.open_test_options("menu"),true)
  button("Campaign","ЗАГРУЗИТЬ МИР","play",Rect2(52,317,286,49),game._boot_campaign_routes)
  button("Exit","ВЫХОД","exit",Rect2(52,380,286,49),func():game.show_screen("menu_exit"))
  return
 var save=latest_save()
 var rows=[
  ["NewGame","НОВАЯ ИГРА","play",game.open_family_roulette,true],
  ["Continue","ПРОДОЛЖИТЬ","save",func():load_slot(save),save!=""],
  ["Load","ЗАГРУЗИТЬ","load",func():game.show_screen("menu_load"),true],
  ["Settings","НАСТРОЙКИ","gear",func():game.show_screen("menu_settings"),true],
  ["Graphics","ГРАФИКА","display",func():shell.open_graphics("menu"),true],
  ["Audio","АУДИО","audio",func():shell.open_front_audio("menu"),true],
  ["Exit","ВЫХОД","exit",func():game.show_screen("menu_exit"),true]
 ]
 for i in rows.size():
  var item=rows[i]
  var first=i==0
  var y=213 if first else 257+(i-1)*39
  var b=button(item[0],item[1],item[2],Rect2(52,y,225,41 if first else 35),item[3],first,item[4])
  if item[0]=="Continue" and not item[4]:b.tooltip_text="Пока нет сохранения."
 picture("plate_info",Rect2(298,457,388,53))
 var icon=Symbol.new();icon.kind="info";icon.position=Vector2(311,471);icon.size=Vector2(19,22);icon.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(icon)
 var edition:=str(ProjectSettings.get_setting("beaver_release/title","")).strip_edges()
 var release_title:=label_line(edition if not edition.is_empty() else "Три фракции. Живые улицы. Мир меняется.",Rect2(337,462,340,20),13,reading)
 release_title.name="ReleaseTitle"
 release_title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
 label_line("Найди Трампа. Переживи худшую сделку.",Rect2(337,482,338,20),13,reading,Color("d0c4ae"))
 button("Guide","", "book",Rect2(744,461,54,46),func():game.show_screen("menu_help")).tooltip_text="Справочник"
 button("Districts","", "compass",Rect2(812,461,54,46),func():shell.open_test_options("menu")).tooltip_text="Тестовые локации"
 label_line("СПРАВКА",Rect2(745,511,60,15),10,heavy,DIM)
 label_line("ПИЛОТЫ",Rect2(819,511,60,15),10,heavy,DIM)
 # Explicit focus order makes keyboard/controller access independent of layout.
 var order:Array=rows.map(func(row):return row[0])
 order.append_array(["Guide","Districts"])
 order=order.filter(func(id):return not actions[id].disabled)
 for i in order.size():
  var b:Button=actions[order[i]]
  b.focus_neighbor_top=b.get_path_to(actions[order[posmod(i-1,order.size())]])
  b.focus_neighbor_bottom=b.get_path_to(actions[order[(i+1)%order.size()]])
 # There's no automatic second "hover" highlight on pointer/touch launch.
 # Keyboard Tab enters the menu through its first focusable action.

func detail_page():
 var shadow=ColorRect.new();shadow.position=Vector2(300,88);shadow.size=Vector2(590,344);shadow.color=Color(.037,.045,.054,.94)
 shadow.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(shadow)
 var outline=NinePatchRect.new();outline.texture=plates.plate_info;outline.position=Vector2(298,84);outline.size=Vector2(595,352)
 for side in [SIDE_LEFT,SIDE_RIGHT]:outline.set_patch_margin(side,24)
 for side in [SIDE_TOP,SIDE_BOTTOM]:outline.set_patch_margin(side,11)
 outline.draw_center=false;outline.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(outline)
 var headline:String={"menu_load":"СОХРАНЕНИЯ","menu_settings":"НАСТРОЙКИ","menu_audio":"ЗВУК","menu_help":"СПРАВОЧНИК","menu_exit":"ВЫЙТИ ИЗ ИГРЫ?","graphics":"ГРАФИКА"}.get(page,"МЕНЮ")
 label_line(headline,Rect2(327,104,520,45),29,heavy,LIGHT)
 if page=="menu_load":
  var slots=save_slots()
  for i in slots.size():
   var slot:String=slots[i][0]
   var present=FileAccess.file_exists(slot)
   button("Slot"+str(i),slots[i][1] if present else slots[i][1]+" · ПУСТО","save",Rect2(326,154+51*i,530,48),func():load_slot(slot),false,present)
 elif page=="menu_audio":
  button("Sfx","ЭФФЕКТЫ: "+("ВЫКЛ." if game.sound.muted else "ВКЛ."),"audio",Rect2(326,170,316,44),func():game.sound.muted=not game.sound.muted;game.show_screen("menu_audio"))
  button("Music","МУЗЫКА: "+("ВЫКЛ." if game.sound.music_muted else "ВКЛ."),"audio",Rect2(326,227,316,44),func():game.sound.toggle_music();game.show_screen("menu_audio"))
  button("CarRadio","АВТОРАДИО: %d%%"%game.sound.radio_level,"audio",Rect2(326,284,316,44),func():game.sound.cycle_radio();game.show_screen("menu_audio"))
  label_line(game.sound.MENU_CREDIT,Rect2(326,332,524,27),15,reading,DIM)
 elif page=="graphics":
  var status=label_line("",Rect2(326,377,320,26),14,reading,Color("f7ad8a"))
  var selected=Graphics.RESOLUTIONS.find(game.graphics.resolution)
  graphic_option("Resolution","Разрешение",["Исходное","720p","540p"],selected,170,func(index):return game.set_render_resolution(Graphics.RESOLUTIONS[index]),status)
  graphic_option("Camera","Камера",["Обычная","Ближе","Максимум"],game.graphics.camera_index,224,game.set_camera_preset,status)
  label_line("Эффекты",Rect2(326,277,224,38),18,reading)
  button("Quality","НИЗКИЕ" if game.low_quality else "ВЫСОКИЕ","display",Rect2(562,277,295,38),func():shell.toggle_quality("graphics"))
  if game.low_quality:
   graphic_option("RoadHeadlights","Свет фар на дороге",["ВЫКЛ.","ВКЛ."],int(game.graphics.street_headlights_low),323,game.set_street_headlights_low,status)
 elif page=="menu_settings":
  button("Visual","ГРАФИКА","display",Rect2(326,170,316,44),func():shell.open_graphics("menu_settings"))
  button("Sound","ЗВУК","audio",Rect2(326,226,316,44),func():shell.open_front_audio("menu_settings"))
  button("Tests","ТЕСТОВЫЕ ЛОКАЦИИ","compass",Rect2(326,282,316,44),func():shell.open_test_options("menu_settings"))
  button("Motion3D","ДВИЖЕНИЕ 3D: "+("ВКЛ." if game.graphics.interior_motion else "СНИЖЕНО"),"display",Rect2(326,338,316,44),func():
   game.graphics.set_interior_motion(int(not game.graphics.interior_motion))
   game.show_screen("menu_settings"))

 elif page=="menu_help":
  label_line("Двигайся и целься двумя стиками.",Rect2(326,169,520,30),17,reading)
  label_line("На ПК: WASD, мышь, E для взаимодействия.",Rect2(326,207,520,30),17,reading)
  label_line("M: карта   ·   J: журнал   ·   I: инвентарь",Rect2(326,245,520,30),17,reading)
  label_line("F5: сохранить   ·   F9: загрузить",Rect2(326,283,520,30),17,reading)
 elif page=="menu_exit":
  label_line("Сохранённые игры останутся на устройстве.",Rect2(326,173,520,30),17,reading)
  button("Quit","ВЫЙТИ","exit",Rect2(326,250,231,45),func():get_tree().quit(),true)
 button("Back","НАЗАД","back",Rect2(657,368,201,43),return_from_detail)

func return_from_detail():
 if page=="graphics":shell.close_graphics()
 elif page=="menu_audio":game.show_screen(shell.front_audio_return)
 else:game.show_screen("menu")

func graphic_option(id:String,caption:String,choices:Array,selected:int,y:int,apply:Callable,status:Label):
 label_line(caption,Rect2(326,y,224,38),18,reading)
 var control=OptionButton.new()
 control.name=id;control.position=Vector2(562,y);control.size=Vector2(295,38)
 control.add_theme_font_override("font",heavy)
 control.add_theme_font_size_override("font_size",16)
 control.add_theme_color_override("font_color",CREAM)
 control.add_theme_stylebox_override("normal",button_panel("plate_dark"))
 control.add_theme_stylebox_override("hover",button_panel("plate_hover"))
 control.add_theme_stylebox_override("pressed",button_panel("plate_hover"))
 var popup=control.get_popup()
 popup.add_theme_font_override("font",reading)
 popup.add_theme_font_size_override("font_size",17)
 for choice in choices:control.add_item(choice)
 control.select(selected)
 control.item_selected.connect(func(index):
  game.sound.play_sfx("ui")
  status.text="" if apply.call(index)==OK else "Не удалось сохранить настройки."
 )
 add_child(control)

func save_slots()->Array:
 if is_instance_valid(game.level) and game.level.model.generation==Save.FixedSave.GEN:
  var slot:=Save.fixed_path_for(game.level.model)
  if slot==Save.WORLD_30X_NEIGHBORHOODS_PATH:return [[slot,"МЕГАПОЛИС ×30 · НОВЫЕ КВАРТАЛЫ"]]
  if slot==Save.WORLD_30X_METROPOLIS_V2_PATH:return [[slot,"МЕГАПОЛИС ×30 V2 · СОХРАНЕНИЕ"]]
  if slot==Save.WORLD_30X_METROPOLIS_PATH:return [[slot,"МЕГАПОЛИС ×30 V1 · СОХРАНЕНИЕ"]]
  if slot==Save.WORLD_30X_PATH:return [[slot,"МИР ×30 · СОХРАНЕНИЕ"]]
  return []
 if "--world-30x-metropolis-v1" in OS.get_cmdline_user_args():return [[Save.WORLD_30X_METROPOLIS_PATH,"МЕГАПОЛИС ×30 V1 · СОХРАНЕНИЕ"]]
 if "--world-30x-metropolis-v2" in OS.get_cmdline_user_args():return [[Save.WORLD_30X_METROPOLIS_V2_PATH,"МЕГАПОЛИС ×30 V2 · СОХРАНЕНИЕ"]]
 if game.metropolis_requested():return [[Save.WORLD_30X_NEIGHBORHOODS_PATH,"МЕГАПОЛИС ×30 · НОВЫЕ КВАРТАЛЫ"]]
 if game.fixed_world_requested():return [[Save.WORLD_30X_PATH,"МИР ×30 · СОХРАНЕНИЕ"]]
 if world_10x_menu():return [[Save.WORLD_10X_PATH,"МИР ×10 · ТЕСТОВОЕ СОХРАНЕНИЕ"]]
 return [[Save.DISTRICT_STREETS_PATH,"МИР С НОВЫМИ УЛИЦАМИ"],[Save.DISTRICT_PATH,"ПРОЦЕДУРНЫЙ МИР"],
  [Save.PATH,"КЛАССИЧЕСКАЯ КАМПАНИЯ"],[Save.DISTRICT_LARGE_TEST_PATH,"БОЛЬШОЙ МИР · РАЙОНЫ"]]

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
 if result!=OK:shell.notice("Не удалось открыть сохранение: "+error_string(result))
