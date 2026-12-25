extends CanvasLayer
const FrontMenu=preload("res://scripts/systems/front_menu.gd")
const GraphicsSettings=preload("res://scripts/systems/graphics_settings.gd")
const PANEL_SIZE=Vector2(960,540)
var game
var strategy_view
var hud:Control
var panel:Control
var hp:Label
var cash:Label
var progress:Label
var objective:Label
var interact:Button
var map_open=false
var _atlas_owns_back:=false
var _atlas_previous_quit_on_back:=true
var shop_message="Warm soup, sharp logs, honest prices."
func setup(g):
 game=g
 hud=preload("res://scripts/systems/field_hud.gd").new();add_child(hud);hud.setup(self);hud.z_index=1
 hp=hud.hp;cash=hud.cash;progress=hud.progress;objective=hud.objective;interact=hud.interact
 panel=Control.new();panel.theme=hud.menu_theme();panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT);panel.size=PANEL_SIZE;add_child(panel);move_child(hud,-1)
func label(parent,text,pos,size,color=Color("d1d9cd"))->Label:
 var l=Label.new();l.text=text;l.position=pos;l.add_theme_font_size_override("font_size",size);l.add_theme_color_override("font_color",color);l.mouse_filter=Control.MOUSE_FILTER_IGNORE;parent.add_child(l);return l
func paragraph(parent,text,pos,width,font_size=18)->Label:
 var l=label(parent,"",pos,font_size);l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;l.custom_minimum_size=Vector2(width,0);l.size=Vector2(width,10);l.text=text;return l
func button(parent,text,pos,size,action)->Button:
 var b=Button.new();b.text=text;b.position=pos;b.size=size;b.add_theme_font_size_override("font_size",18)
 b.pressed.connect(func():game.sound.play_sfx("ui");action.call())
 parent.add_child(b);return b
func _release_panel_contents()->void:
 for child in panel.get_children():panel.remove_child(child);child.queue_free()
 if _atlas_owns_back:_restore_back_after_atlas.call_deferred()

func begin_live_atlas()->void:
 map_open=true
 if _atlas_owns_back:return
 _atlas_previous_quit_on_back=get_tree().quit_on_go_back
 _atlas_owns_back=true
 get_tree().quit_on_go_back=false

func _restore_back_after_atlas()->void:
 # Restore after the Android Back notification finishes propagating.
 # If a replacement atlas opened in the same frame, it still owns Back.
 if _atlas_owns_back and not map_open:
  get_tree().quit_on_go_back=_atlas_previous_quit_on_back
  _atlas_owns_back=false

func _exit_tree()->void:
 if _atlas_owns_back:get_tree().quit_on_go_back=_atlas_previous_quit_on_back

func close_live_atlas()->void:
 # The next visit creates a fresh canvas; the route pin is stored on the
 # level, not in this graph or its input callbacks.
 map_open=false
 panel.hide()
 _release_panel_contents()

func clear_panel():
 _release_panel_contents()
 panel.show()
 var bg=ColorRect.new();bg.color=Color(.02,.045,.055,.97);bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);panel.add_child(bg)
 refresh_values()
func art(parent,path:String,pos:Vector2,size:Vector2,mod=Color.WHITE):
 if not ResourceLoader.exists(path):return
 var t=TextureRect.new();t.texture=load(path);t.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;t.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;t.position=pos;t.size=size;t.modulate=mod;t.mouse_filter=Control.MOUSE_FILTER_IGNORE;parent.add_child(t)
func player_art_path()->String:
 if game.player_look_id!=game.CLASSIC_LOOK:
  var path="res://assets/family/portraits/%02d.png"%game.player_look_id
  if ResourceLoader.exists(path):return path
 return "res://assets/player.png"

func item_texture(item)->String:
 if item=="heal":return "res://assets/ui/medkit.png"
 if item=="speed":return "res://assets/ui/tonic.png"
 return "res://assets/item_"+item+".png"
func scroll_column(rect:Rect2,gap=12)->VBoxContainer:
 var scroll=ScrollContainer.new()
 scroll.position=rect.position;scroll.size=rect.size
 scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
 panel.add_child(scroll)
 var list=VBoxContainer.new()
 list.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 list.add_theme_constant_override("separation",gap)
 scroll.add_child(list)
 return list
func scroll_text(list:VBoxContainer,text:String,font_size=18)->Label:
 var l=label(list,text,Vector2.ZERO,font_size)
 l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 return l
func card(rect:Rect2)->Panel:
 var frame=Panel.new()
 frame.position=rect.position;frame.size=rect.size
 panel.add_child(frame)
 return frame
func title(text:String):
 label(panel,text,Vector2(28,20),30,Color("efca88"))
func return_button(text="RETURN"):
 button(panel,text,Vector2(672,470),Vector2(260,50),game.resume)
var graphics_return="menu"
var test_return="menu"
var guard_lab:Node
var test_courier:=false
var courier_exit:Button
var courier_sandbox:SubViewportContainer
var courier_guest:Node
var courier_previous_processing:=Node.PROCESS_MODE_INHERIT
const TestJobCatalog=preload("res://scripts/jobs/catalog.gd")
var front_audio_return="menu"

func open_front_audio(origin:String):
 front_audio_return=origin
 game.show_screen("menu_audio")

func open_graphics(origin:String):
 graphics_return=origin
 game.show_screen("graphics")

func close_graphics():
 game.show_screen(graphics_return)

func graphics_choice(text:String,options:Array,selected:int,y:int,apply:Callable,status:Label):
 label(panel,text,Vector2(80,y+12),23,Color("efca88"))
 var choice=OptionButton.new()
 choice.position=Vector2(480,y)
 choice.size=Vector2(400,56)
 choice.add_theme_font_size_override("font_size",22)
 for option in options:choice.add_item(option)
 choice.select(selected)
 choice.item_selected.connect(func(index):
  game.sound.play_sfx("ui")
  var result=apply.call(index)
  status.text="" if result==OK else "Could not save graphics settings."
 )
 panel.add_child(choice)

func graphics_screen():
 title("ГРАФИКА")
 var status=label(panel,"",Vector2(80,415),18,Color("efca88"))
 graphics_choice("Разрешение",GraphicsSettings.RESOLUTION_LABELS,
  GraphicsSettings.RESOLUTIONS.find(game.graphics.resolution),108,
  func(index):return game.set_render_resolution(GraphicsSettings.RESOLUTIONS[index]),status)
 graphics_choice("Масштаб камеры",GraphicsSettings.CAMERA_LABELS,game.graphics.camera_index,195,
  game.set_camera_preset,status)
 button(panel,"ЭФФЕКТЫ: "+("НИЗКИЕ" if game.low_quality else "ВЫСОКИЕ"),Vector2(480,282),Vector2(400,56),
  func():toggle_quality("graphics"))
 if game.low_quality:
  graphics_choice("Свет фар на дороге",["ВЫКЛ.","ВКЛ."],int(game.graphics.street_headlights_low),350,game.set_street_headlights_low,status)
 button(panel,"ДВИЖЕНИЕ КАМЕРЫ 3D: "+("ВКЛ." if game.graphics.interior_motion else "ВЫКЛ."),Vector2(28,282),Vector2(435,56),func():
  game.graphics.interior_motion=not game.graphics.interior_motion;game.graphics.save_settings();clear_panel();graphics_screen())
 button(panel,"НАЗАД",Vector2(672,470),Vector2(260,50),close_graphics)

func _in_test_job_picker()->bool:
 return game.mode=="job_test_options" or (game.mode=="test_options" and game.lab_front)

func _test_jobs_return()->void:
 game.show_screen("test_options" if game.lab_front else "job_test_options")

func _open_guard_lab(job:="guard")->void:
 if is_instance_valid(guard_lab) or not _in_test_job_picker() or job not in TestJobCatalog.HIRING:return
 if job=="courier":_open_courier_lab();return
 game.mode="jobs";game.controls.reset();clear_panel()
 # No mesh or character is loaded when entering the regular main menu.
 var lab_script=load("res://scripts/jobs/guard_shift_lab.gd")
 guard_lab=lab_script.new();panel.add_child(guard_lab)
 guard_lab.closed.connect(_close_guard_lab,CONNECT_ONE_SHOT)
 guard_lab.begin(game,panel,job)

func _close_guard_lab()->void:
 guard_lab=null
 _test_jobs_return()

func _open_courier_lab()->void:
 if test_courier or game.disposable_job_world:return
 test_courier=true
 if game.lab_front:
  if not _start_courier_assignment():
   test_courier=false;_test_jobs_return();notice("Не загрузилась тестовая смена курьера.");return
  _courier_close_button()
  return
 # A real second game world, not a teleport or a change to the live campaign.
 # The original Game and audio processing are suspended until the guest closes.
 courier_previous_processing=game.process_mode
 game.process_mode=Node.PROCESS_MODE_DISABLED
 game.sound.music_player.stream_paused=true
 courier_sandbox=SubViewportContainer.new()
 courier_sandbox.name="DisposableCourierSandbox";courier_sandbox.stretch=true
 courier_sandbox.process_mode=Node.PROCESS_MODE_ALWAYS;courier_sandbox.z_index=35
 courier_sandbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);add_child(courier_sandbox)
 var sandbox:=SubViewport.new()
 sandbox.size=Vector2i(game.get_viewport_rect().size)
 sandbox.world_2d=World2D.new();sandbox.own_world_3d=true
 courier_sandbox.add_child(sandbox)
 courier_guest=game.get_script().new()
 courier_guest.disposable_job_world=true
 sandbox.add_child(courier_guest)
 courier_guest.sound.muted=game.sound.muted
 courier_guest.sound.music_muted=game.sound.music_muted
 if not courier_guest.view._start_courier_assignment():
  _close_courier_lab();notice("Не загрузилась тестовая смена курьера.");return
 _courier_close_button()

func _courier_close_button()->void:
 # Added to the host focus plane, also active while that Game is suspended.
 var at:Vector2=game.get_viewport_rect().end-Vector2(142.,62.)
 courier_exit=button(self,"К ТЕСТАМ",at,Vector2(124,42),_close_courier_lab)
 courier_exit.name="ExitTestCourier";courier_exit.z_index=40
 courier_exit.process_mode=Node.PROCESS_MODE_ALWAYS

func _start_courier_assignment()->bool:
 game.start_level(42,8)
 if game.mode!="playing":return false
 var board:Node=game.work_board
 var origin:Vector2=game.player.position
 var tried:Array=[]
 for attempt in 8:
  var post:Dictionary=board.nearest("courier",origin,tried)
  if post.is_empty():break
  tried.append(post.id)
  game.player.position=post.approach
  game.level.stream_at(post.approach,true)
  game.camera.reset_smoothing();game.camera.force_update_scroll()
  if not board.at_site(post):continue
  if game.mode!="jobs":board.open()
  board.sign_up("courier",post.id)
  if board.contract.get("id","")=="courier":return true
 board.clear_view()
 return false

func _close_courier_lab()->void:
 if not test_courier:return
 test_courier=false
 if is_instance_valid(courier_exit):courier_exit.queue_free()
 courier_exit=null
 if is_instance_valid(courier_sandbox):
  remove_child(courier_sandbox);courier_sandbox.queue_free()
  courier_sandbox=null;courier_guest=null
  game.process_mode=courier_previous_processing
  game.sound.music_player.stream_paused=game.sound.music_muted
 else:
  game.work_board.reset_state()
  game.money=0
 _test_jobs_return()

func _test_job_buttons()->void:
 title("ТЕСТОВЫЕ СМЕНЫ")
 paragraph(panel,"Сразу к работе. Закрытие теста не выдаёт награду в кампании и не меняет сохранения.",Vector2(28,82),884,18)
 var descriptions={"guard":"Ночная смена, карты и двор","clerk":"Касса и приёмка","courier":"Два адреса на тестовой карте","loader":"Первая задача склада","baker":"Полная смена пекарни"}
 for i in TestJobCatalog.HIRING.size():
  var job:String=TestJobCatalog.HIRING[i]
  var x:=28.0+463.0*float(i%2)
  var y:=145.0+104.0*float(floori(float(i)*.5))
  var shortcut:=button(panel,TestJobCatalog.title(job),Vector2(x,y),Vector2(433,65),_open_guard_lab.bind(job))
  shortcut.name="GuardShiftLab" if job=="guard" else "JobTest_"+job
  label(panel,descriptions[job],Vector2(x+10.,y+65.),15,Color("#91c9c2"))
 var back:Callable=func():game.show_screen(test_return if game.lab_front else "test_options")
 button(panel,"НАЗАД",Vector2(672,470),Vector2(260,50),back)

func open_test_options(origin):
 test_return=origin;game.show_screen("test_options")
func sound_buttons(mode,y):
 button(panel,"SFX "+("OFF" if game.sound.muted else "ON"),Vector2(566,y),Vector2(172,48),func():game.sound.muted=not game.sound.muted;screen(mode))
 button(panel,"MUSIC "+("OFF" if game.sound.music_muted else "ON"),Vector2(752,y),Vector2(172,48),func():game.sound.toggle_music();screen(mode))
func screen(mode):
 map_open=false;clear_panel()
 if mode in ["family_roulette","residence","home","building","station","transit"]:return
 if mode=="graphics" and not graphics_return.begins_with("menu"):
  graphics_screen()
  return
 if game.disposable_job_world and mode=="paused":
  title("ТЕСТОВАЯ СМЕНА · КУРЬЕР");return_button("ПРОДОЛЖИТЬ");return
 if mode=="job_test_options" or (mode=="test_options" and game.lab_front):
  _test_job_buttons()
  return
 if mode=="test_options":
  title("TEST OPTIONS")
  button(panel,"ТЕСТОВЫЕ СМЕНЫ",Vector2(28,470),Vector2(432,50),func():game.show_screen("job_test_options")).name="OpenTestJobs"
  paragraph(panel,"Balance: $%d
Immortality and cash are saved with the game."%game.money,Vector2(28,126),442,22)
  button(panel,"IMMORTALITY: "+("ON" if game.immortal else "OFF"),Vector2(500,122),Vector2(432,60),func():game.set_immortal(not game.immortal);screen("test_options"))
  button(panel,"SET BALANCE TO $1,000,000",Vector2(500,198),Vector2(432,60),func():game.grant_test_money();screen("test_options"))
  if test_return=="menu" or test_return=="menu_settings":
   button(panel,"PINE CREEK · DISTRICT PREVIEW",Vector2(500,274),Vector2(432,60),game.open_district_preview)
   button(panel,"SPACEX · CAMPUS PREVIEW",Vector2(500,342),Vector2(432,54),game.open_spacex_preview)
   button(panel,"BEAVER · DAM VILLAGE",Vector2(28,220),Vector2(432,50),func():game.open_frontier_preview("beaver"))
   button(panel,"NEUTRAL · OLD HAMLET",Vector2(28,280),Vector2(432,50),func():game.open_frontier_preview("neutral"))
   button(panel,"OUTCAST · AFTER THE RAID",Vector2(28,340),Vector2(432,50),func():game.open_frontier_preview("outcast"))
   button(panel,"PROCEDURAL WORLD · NEW SEED",Vector2(28,400),Vector2(432,50),func():game.open_campaign_districts())
   button(panel,"LOAD PROCEDURAL WORLD",Vector2(500,402),Vector2(432,50),game.load_campaign_districts)
  button(panel,"BACK",Vector2(672,470),Vector2(260,50),func():game.show_screen(test_return))
  return
 var version=ProjectSettings.get_setting("application/config/version")
 if mode=="menu" or mode.begins_with("menu_") or mode=="graphics":
  var lobby=FrontMenu.new()
  panel.add_child(lobby);lobby.setup(self,mode)
  return
 var titles={"paused":"PAUSED","dead":"TIMBER. THE WORLD CONTINUES.","victory":"THE DEAL HAS LEFT THE PLANET."}
 label(panel,"BEAVER MAYHEM",Vector2(28,36),48,Color("efca88"))
 label(panel,"LIVING WORLD INTELLIGENCE · v"+version,Vector2(30,103),18,Color("91c9c2"))
 label(panel,titles.get(mode,""),Vector2(30,160),23,Color("efca88"))
 var desc=""
 if mode=="dead":
  if not game.recovery_notice.is_empty():desc=game.recovery_notice
  elif game.civic_administration_required():desc="Возрождение в ближайшей доступной больнице вне боя. Половина наличных теряется."
  else:desc="Lose half your carried cash.\nYour world, evidence and upgrades remain."
 if mode=="paused":desc="SEED %d
%d areas explored · %d enemies defeated"%[game.world_seed,game.level.explored.size(),game.kills]
 if mode=="victory":desc="You survived the paperwork. He went orbital.
$%d collected · %d areas explored."%[game.money,game.level.explored.size()]
 paragraph(panel,desc,Vector2(30,205),488,20)
 if mode=="paused":
  button(panel,"РАБОТА  /  СМЕНА",Vector2(30,312),Vector2(332,58),game.work_board.open)
  button(panel,"SAVE GAME",Vector2(566,105),Vector2(172,48),game.save_game)
  button(panel,"LOAD GAME",Vector2(752,105),Vector2(172,48),game.load_game)
  button(panel,"TEST OPTIONS",Vector2(566,165),Vector2(358,48),func():open_test_options(mode))
  button(panel,"AUDIO CREDITS",Vector2(566,433),Vector2(358,38),audio_credits)
 else:art(panel,player_art_path(),Vector2(30,280),Vector2(180,185))
 button(panel,"RESUME" if mode=="paused" else "RESPAWN" if mode=="dead" else "CONTINUE",Vector2(566,240),Vector2(358,60),game.resume if mode=="paused" else game.restart)
 sound_buttons(mode,314)
 button(panel,"GRAPHICS",Vector2(566,375),Vector2(358,48),func():open_graphics(mode))
 paragraph(panel,"WASD + mouse / two thumbs · E: interact / talk
M: map · J: journal · ESC: pause / save · F5 / F9: save / load",Vector2(30,475),535,14)
func audio_credits():
 clear_panel()
 title("AUDIO CREDITS")
 paragraph(panel,"Menu song: /jp/ Themesong 2 · Anonymous · CC BY 3.0\nFoley by Kenney · kenney.nl · CC0\nLog-launch recordings by Vincent Sevedge (Tabasco), © 2009, CC BY 3.0 Unported · creativecommons.org/licenses/by/3.0/\nThe recordings were trimmed, filtered and mixed for this game. Source file details are in assets/audio/CREDITS.md.",Vector2(28,95),900,20)
 button(panel,"BACK",Vector2(672,470),Vector2(260,50),func():screen("paused"))
func shop(message=""):
 if message!="":shop_message=message
 clear_panel()
 var p=game.level.model.investigation.people.get(game.merchant.case_id,{})
 var service=p.get("service","tavern")
 title(service.to_upper())
 paragraph(panel,p.get("name","Seller")+" · "+p.get("task","absent")+"
"+shop_message,Vector2(28,75),904,18)
 var catalog=preload("res://scripts/systems/inventory.gd").ITEMS
 var trade=preload("res://scripts/systems/trade.gd")
 var index=0
 for item in catalog:
  if catalog[item].shop!=service:continue
  var frame=card(Rect2(28+index*462,158,442,240));index+=1
  art(frame,item_texture(item),Vector2(16,20),Vector2(76,76))
  paragraph(frame,catalog[item].name+"
"+catalog[item].description,Vector2(108,22),310,18)
  var reason=trade.unavailable(game,item)
  var b=button(frame,"$%d · %d / %d  —  BUY"%[trade.price(game,item),game.inventory.quantity(item),catalog[item].limit],Vector2(16,123),Vector2(410,52),func():game.purchase(item))
  b.disabled=reason!=""
  if reason!="":paragraph(frame,reason,Vector2(16,184),410,15)
 if service=="tavern":button(panel,"ASK ABOUT WITNESSES",Vector2(28,470),Vector2(306,50),func():
  var text="Ask "+game.level.model.investigation.address("witness-0")+"."
  game.level.model.investigation.record("witness-0",text);shop(text))
 label(panel,"YOUR CASH  $%d"%game.money,Vector2(28,420),23,Color("efca88"))
 return_button()
 if is_instance_valid(game.merchant):game.social_field.offer(game,game.merchant.case_id,"street")
func inventory_panel():
 game.mode="inventory";game.controls.reset();clear_panel()
 title("INVENTORY")
 var items=preload("res://scripts/systems/inventory.gd").ITEMS
 var index=0
 for item in ["heal","speed","resurrection"]:
  var frame=card(Rect2(28+index*306,88,292,300));index+=1
  art(frame,item_texture(item),Vector2(98,14),Vector2(96,96))
  paragraph(frame,items[item].name+" · %d / %d
"%[game.inventory.quantity(item),items[item].limit]+items[item].description,Vector2(16,124),260,18)
  if item!="resurrection":button(frame,"USE",Vector2(16,230),Vector2(260,52),func():game.resume();game.inventory.use(item))
 paragraph(panel,"Maximum HP: %d · armor %d / 4
Running tonic remaining: %.1fs"%[game.player.max_hp,game.inventory.armor,game.inventory.boost],Vector2(28,425),520,18)
 if not game.inventory.book_marks.is_empty():
  button(panel,"Книги · %d"%game.inventory.book_marks.size(),Vector2(552,410),Vector2(380,49),func():game._open_book_library())
 button(panel,"ОРУЖИЕ · БЫСТРЫЕ СЛОТЫ",Vector2(28,470),Vector2(350,50),weapon_inventory)
 return_button()
func weapon_inventory():
 game.mode="inventory";game.controls.reset();clear_panel()
 title("ОРУЖИЕ · ИНВЕНТАРЬ")
 var k=game.equipment
 var slot_names:Array[String]=[]
 for slot in 4:
  var id:int=k.quick[slot]
  slot_names.append("%d · %s"%[slot+1,k.CLASSIC_NAME if id<0 else k.ITEMS[id]])
 paragraph(panel,"Выберите предмет и слот. Оружие остаётся в сумке.",Vector2(28,78),900,19)
 for index in range(-1,k.ITEMS.size()):
  var col:int=(index+1)%2;var row:int=int((index+1)/2)
  var x:=28.+col*455.;var y:=120.+row*51.
  var name0:String=k.CLASSIC_NAME if index<0 else k.ITEMS[index]
  var item_icon:=TextureRect.new();var atlas:=AtlasTexture.new()
  atlas.atlas=k.CLASSIC_TEXTURE if index<0 else k._item_texture(index)
  atlas.region=k.CLASSIC_REGION if index<0 else Rect2(k._item_region(index)[0])
  item_icon.texture=atlas;item_icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
  item_icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
  item_icon.position=Vector2(x,y+2);item_icon.size=Vector2(42,40);item_icon.mouse_filter=Control.MOUSE_FILTER_IGNORE;panel.add_child(item_icon)
  label(panel,name0,Vector2(x+48,y+12),14)
  for slot in 4:
   var b=button(panel,str(slot+1),Vector2(x+250+slot*46,y),Vector2(42,44),func():
    if game.inventory.equip_weapon(index,slot):weapon_inventory())
   b.disabled=not game.inventory.owns_weapon(index)
   if k.quick[slot]==index:b.modulate=Color("82ddc6")
 button(panel,"НАЗАД В СУМКУ",Vector2(28,455),Vector2(280,48),inventory_panel)
 return_button("ВЕРНУТЬСЯ В ИГРУ")
func greet(npc):
 clear_panel();title("A MOMENT IN THE VILLAGE")
 var picture=TextureRect.new();picture.texture=npc.frames[0] if not npc.frames.is_empty() else null
 picture.position=Vector2(48,90);picture.size=Vector2(326,338);picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;panel.add_child(picture)
 scroll_text(scroll_column(Rect2(426,90,506,350)),npc.dialogue(),22)
 return_button("BACK TO THE FOREST")
 if is_instance_valid(game.merchant):game.social_field.offer(game,game.merchant.case_id,"street")
func comic(speaker:String,text:String,page:int,count:int,next):
 clear_panel()
 title("THE GREAT WOOD DEAL");label(panel,"COMIC  %d / %d"%[page+1,count],Vector2(520,32),16,Color("91c9c2"))
 var frame=card(Rect2(28,83,458,383))
 art(frame,player_art_path(),Vector2(6,65),Vector2(219,290),Color.WHITE if speaker=="BEAVER" else Color(.65,.72,.75))
 art(frame,"res://assets/trump_%d.png"%((page+1)%3),Vector2(229,20),Vector2(220,335),Color.WHITE if speaker=="TRUMP" else Color(.65,.72,.75))
 var bubble=card(Rect2(520,83,412,286))
 bubble.add_theme_stylebox_override("panel",game.style(Color("eee4c9"),22))
 label(bubble,speaker,Vector2(22,22),19,Color("31535b"))
 var words=paragraph(bubble,text,Vector2(22,70),368,25);words.add_theme_color_override("font_color",Color("243a3b"))
 var step=412.0/maxi(count,1)
 for i in range(count):
  var marker=Panel.new();marker.position=Vector2(520+i*step,408);marker.size=Vector2(step-8,5);marker.add_theme_stylebox_override("panel",game.style(Color("edc17a") if i<=page else Color("31515a"),2));panel.add_child(marker)
 button(panel,"NEXT PANEL →" if page<count-1 else "WATCH HIM FLY →",Vector2(520,444),Vector2(412,64),next)
func _process(dt):
 refresh_values()
 if hud.visible:hud.refresh(dt)
 if strategy_view!=null:strategy_view.refresh(dt)
func refresh_values():
 hud.visible=not game.social_field.opened() and ((game.mode=="playing" and not game.driving_personal_car()) or game.uses_shared_hud())
 var viewport:Rect2=game.get_viewport_rect()
 var area=viewport
 if OS.has_feature("android"):
  var safe=Rect2(DisplayServer.get_display_safe_area())
  var usable=viewport.intersection(game.get_viewport().get_screen_transform().affine_inverse()*safe)
  if usable.has_area():area=usable
 hud.layout(area)
 if is_instance_valid(courier_exit):
  courier_exit.position=area.end-Vector2(142.,62.)
  courier_exit.visible=test_courier and game.mode in ["playing","jobs","paused"]
 _layout_panel(viewport,area)
func _layout_panel(viewport:Rect2,area:Rect2)->void:
 # Full-frame scenes and the shared HUD have separate coordinate spaces.
 var full_frame:bool=(game.mode=="station" and game.transit_stop.get("mode","")=="metro") or game.mode in ["chess","go","twenty_one","billiards","kitchen","jigota","reading","building"]
 if game.mode=="home" and is_instance_valid(game.home_room) and not is_instance_valid(game.home_shop):full_frame=not game.home_room.editing
 var panel_scale:=1.0 if full_frame else minf(area.size.x/PANEL_SIZE.x,area.size.y/PANEL_SIZE.y)
 panel.scale=Vector2.ONE*panel_scale
 panel.size=viewport.size if full_frame else PANEL_SIZE
 panel.position=viewport.position if full_frame else area.get_center()-PANEL_SIZE*panel_scale/2
 if panel.get_child_count()>0:
  var background=panel.get_child(0)
  if background is ColorRect:
   background.set_anchors_preset(Control.PRESET_TOP_LEFT)
   background.position=(viewport.position-panel.position)/panel_scale
   background.size=viewport.size/panel_scale
 # Guard shift keeps its fixed 2D buttons in the safe panel but expands its
 # actual 3D view beyond the legacy design, not the entire job menu.
 if game.mode=="jobs":
  for board in [guard_lab,game.work_board]:
   if not is_instance_valid(board) or not is_instance_valid(board.screen):continue
   var table=board.screen.content
   if is_instance_valid(table) and table.has_method("fit_full_frame"):
    table.fit_full_frame(table.get_global_transform_with_canvas().affine_inverse()*viewport)
func blocks_gameplay(pos:Vector2)->bool:
 return hud.visible and hud.blocks(pos)

func toggle_quality(mode):
 game.low_quality=not game.low_quality
 game.sync_street_headlights()
 if not is_instance_valid(game.atmosphere) or not is_instance_valid(game.level):screen(mode);return
 game.atmosphere.refresh=0
 for chunk in game.level.loaded.values():chunk.queue_redraw()
 screen(mode)

func toggle_map():
 if game.mode=="map":game.resume();return
 if game.mode!="playing":return
 game.controls.reset();game.mode="map";map_open=true;atlas()
func atlas():
 strategy_menu("territory")
func journal():
 if game.mode not in ["playing","journal"]:return
 game.mode="journal";game.controls.reset();clear_panel()
 title("INVESTIGATION JOURNAL")
 var entries=scroll_column(Rect2(28,82,904,366),16)
 var data=game.level.model.investigation
 var has_leads:=false
 for id:String in data.journal:
  # Older saves retain their journal records, but retired ground papers
  # must not bring back their obsolete hints or inspect interaction.
  if id.begins_with("paper-"):continue
  var entry:Dictionary=data.journal[id]
  has_leads=true
  scroll_text(entries,"%s · %s
%s"%[entry.get("category","Leads"),entry.status,entry.text],19)
 if not has_leads:
  scroll_text(entries,"No leads yet. Ask residents about Trump and use the map to find them.")
 return_button()
func conversation(npc,message=""):
 clear_panel()
 var p=game.level.model.investigation.people[npc.case_id]
 title(p.name)
 var dialogue=scroll_column(Rect2(28,78,422,372))
 scroll_text(dialogue,p.occupation+" · "+p.district)
 scroll_text(dialogue,message if message!="" else "Good evening. What do you want to know?",22)
 var topics=["Who are you?","What is this place?","Where is another witness?","What do you know about Trump?","Anything unusual?"]
 if p.trust==0:topics.erase("Where is another witness?")
 if p.state=="BETRAYAL_FAILED":topics.append("Tell me what you were hiding.")
 for i in range(topics.size()):
  var topic=topics[i]
  button(panel,topic,Vector2(482,79+i*61),Vector2(450,50),func():conversation(npc,game.level.model.investigation.talk(npc.case_id,topic)))
 return_button()
 if is_instance_valid(game.merchant):game.social_field.offer(game,game.merchant.case_id,"street")
func notice(text):
 game.mode="notice";game.controls.reset();clear_panel()
 title("EVIDENCE")
 scroll_text(scroll_column(Rect2(28,82,904,366)),text,23)
 return_button()

func strategy_menu(tab="overview"):
 if strategy_view==null:
  strategy_view=preload("res://scripts/strategy/interface.gd").new();strategy_view.setup(self)
 strategy_view.open(tab)
