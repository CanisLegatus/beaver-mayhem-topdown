extends CanvasLayer
const FrontMenu=preload("res://scripts/systems/front_menu.gd")
const Pages=preload("res://scripts/dossier/system_pages.gd")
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
var _shell_claims_back:=false
var _atlas_previous_quit_on_back:=true
var notice_origin:="playing"
func setup(g):
 game=g
 hud=preload("res://scripts/systems/field_hud.gd").new();add_child(hud);hud.setup(self);hud.z_index=1
 hp=hud.hp;cash=hud.cash;progress=hud.progress;objective=hud.objective;interact=hud.interact
 panel=Control.new();panel.theme=hud.menu_theme();panel.theme.default_font=DossierShell.TEXT_FONT;panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT);panel.size=PANEL_SIZE;add_child(panel);move_child(hud,-1)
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
 _hold_os_back()

func _hold_os_back()->void:
 if _atlas_owns_back:return
 _atlas_previous_quit_on_back=get_tree().quit_on_go_back
 _atlas_owns_back=true
 get_tree().quit_on_go_back=false

func _restore_back_after_atlas()->void:
 # Restore after the Android Back notification finishes propagating.
 # If a replacement atlas opened in the same frame, it still owns Back.
 if _atlas_owns_back and not map_open and not _shell_claims_back:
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
 _shell_claims_back=game.mode in ["paused","inventory","journal","strategy","trade","dialogue","greet","notice","graphics","menu_help","menu_settings","menu_load","menu_audio","menu_exit","test_options","job_test_options","sound_credits","return_to_title"]
 if _shell_claims_back:_hold_os_back()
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
 label(panel,text,Vector2(28,20),30,DossierShell.PAPER).add_theme_font_override("font",DossierShell.HEAD_FONT)
func return_button(text="В игру"):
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

func _in_test_job_picker()->bool:
 return game.mode=="job_test_options" or (game.mode=="test_options" and game.lab_front)

func _test_jobs_return()->void:
 game.show_screen("test_options" if game.lab_front else "job_test_options")

func _open_guard_lab(job:="guard")->void:
 if is_instance_valid(guard_lab) or not _in_test_job_picker() or (job not in TestJobCatalog.HIRING and job not in ["digger","fashion"]):return
 if job=="courier":_open_courier_lab();return
 game.mode="jobs";game.controls.reset();clear_panel()
 # No mesh or character is loaded when entering the regular main menu.
 var lab_path:="res://scripts/jobs/guard_shift_lab.gd"
 if job=="digger":lab_path="res://scripts/jobs/mining/lab.gd"
 elif job=="fashion":lab_path="res://scripts/jobs/fashion/lab.gd"
 var lab_script=load(lab_path)
 guard_lab=lab_script.new();panel.add_child(guard_lab)
 guard_lab.closed.connect(_close_guard_lab,CONNECT_ONE_SHOT)
 # The quarry has its own 3D viewport and clock, exactly like the guard shift.
 # Keep the existing city resident but stop its hidden draw and physics work,
 # including during site construction and shader warm-up. Exit restores it.
 if job=="digger":game.begin_guard_world_isolation(guard_lab)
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
 paragraph(panel,"Учебные смены не меняют сохранение. У карьера из кампании реальная аренда и выручка.",Vector2(28,82),884,18)
 var descriptions={"guard":"Ночная смена, карты и двор","clerk":"Касса и приёмка","courier":"Два адреса на тестовой карте","loader":"Первая задача склада","baker":"Полная смена пекарни"}
 for i in TestJobCatalog.HIRING.size():
  var job:String=TestJobCatalog.HIRING[i]
  var x:=28.0+463.0*float(i%2)
  var y:=145.0+104.0*float(floori(float(i)*.5))
  var shortcut:=button(panel,TestJobCatalog.title(job),Vector2(x,y),Vector2(433,65),_open_guard_lab.bind(job))
  shortcut.name="GuardShiftLab" if job=="guard" else "JobTest_"+job
  label(panel,descriptions[job],Vector2(x+10.,y+65.),15,Color("#91c9c2"))
 var digger:=button(panel,"Копатель 2000",Vector2(491,353),Vector2(433,65),_open_guard_lab.bind("digger"))
 digger.name="JobTest_digger"
 label(panel,"Аренда участка · лопата · дизельная копалка",Vector2(501,418),15,Color("#91c9c2"))
 var fashion:=button(panel,"Модный показ",Vector2(28,462),Vector2(433,65),_open_guard_lab.bind("fashion"))
 fashion.name="JobTest_fashion"
 var back:Callable=func():game.show_screen(test_return if game.lab_front else "test_options")
 button(panel,"НАЗАД",Vector2(672,470),Vector2(260,50),back)

func open_test_options(origin):
 test_return=origin;game.show_screen("test_options")
func screen(mode):
 map_open=false;clear_panel()
 if mode in ["family_roulette","residence","home","building","station","transit"]:return
 if game.disposable_job_world and mode=="paused":
  title("ТЕСТОВАЯ СМЕНА · КУРЬЕР");return_button("ПРОДОЛЖИТЬ");return
 if mode=="job_test_options" or (mode=="test_options" and game.lab_front):
  _test_job_buttons()
  return
 if mode=="test_options":
  Pages.lab(self);return
 if mode=="menu" or mode.begins_with("menu_") or mode=="graphics":
  var lobby=FrontMenu.new()
  panel.add_child(lobby);lobby.setup(self,mode)
  return
 if mode=="return_to_title":Pages.confirm_title(self)
 elif mode=="paused":Pages.pause(self)
 elif mode in ["dead","victory"]:Pages.outcome(self,mode=="dead")
var _credits_return:="paused"
func audio_credits(origin:String="paused"):
 _credits_return=game.mode if origin=="settings" else origin
 game.mode="sound_credits";clear_panel()
 title("Авторы звука")
 paragraph(panel,"Menu song: /jp/ Themesong 2 · Anonymous · CC BY 3.0\nFoley by Kenney · kenney.nl · CC0\nLog-launch recordings by Vincent Sevedge (Tabasco), © 2009, CC BY 3.0 Unported · creativecommons.org/licenses/by/3.0/\nThe recordings were trimmed, filtered and mixed for this game. Source file details are in assets/audio/CREDITS.md.",Vector2(28,95),900,20)
 button(panel,"Назад",Vector2(672,470),Vector2(260,50),close_credits)
func close_credits()->void:
 game.show_screen(_credits_return)
 var lobby=panel.get_node_or_null("FrontMenu")
 if is_instance_valid(lobby):lobby.settings_switch("audio")

func shop(message=""):
 preload("res://scripts/systems/merchant_menu.gd").open(self,message)

# This dictionary remembers UI selection only, never inventory or political data.
var dossier_state:Dictionary={}
const DossierShell=preload("res://scripts/dossier/shell.gd")

func is_dossier_open()->bool:
 return is_instance_valid(panel) and panel.is_visible_in_tree() and panel.has_node("FieldDossier")

func dismiss_dossier()->void:
 if is_dossier_open():_release_panel_contents()

func open_dossier(page:String)->void:
 if not DossierShell.TITLES.has(page):return
 if map_open:close_live_atlas()
 game._cancel_hud_gestures()
 game.mode="strategy" if page=="factions" else "inventory"
 game.controls.reset();clear_panel()
 if strategy_view!=null:
  strategy_view.live_label=null;strategy_view.feed_label=null
 var body=DossierShell.build(self,page)
 var module=load("res://scripts/dossier/%s.gd"%page)
 module.build(self,body)

func inventory_panel():
 open_dossier("inventory")

func weapon_inventory():
 dossier_state["inventory.category"]="weapons"
 open_dossier("inventory")

func greet(npc):
 clear_panel();title("Встреча")
 var picture=TextureRect.new();picture.texture=npc.frames[0] if not npc.frames.is_empty() else null
 picture.position=Vector2(48,90);picture.size=Vector2(326,338);picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;panel.add_child(picture)
 scroll_text(scroll_column(Rect2(426,90,506,350)),npc.dialogue(),22)
 return_button("В игру")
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
 _position_toast()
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
 # The harbor keeps its touch targets on the safe canvas; only the 3D
 # image and gesture background extend to the full phone aspect ratio.
 if game.mode=="station" and game.transit_stop.get("mode","")=="port" and is_instance_valid(game.separated) and game.separated.has_method("fit_full_frame"):
  var port=game.separated
  port.fit_full_frame(port.get_global_transform_with_canvas().affine_inverse()*viewport)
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
 if game.mode not in ["playing","journal","paused"]:return
 game.mode="journal";game.controls.reset();clear_panel()
 preload("res://scripts/dossier/journal.gd").build(self)

func conversation(npc,message=""):
 clear_panel()
 var p=game.level.model.investigation.people[npc.case_id]
 title(p.name)
 var dialogue=scroll_column(Rect2(28,78,422,372))
 scroll_text(dialogue,p.occupation+" · "+p.district)
 scroll_text(dialogue,message if message!="" else "Здравствуй. О чём хочешь спросить?",22)
 var topics=["Who are you?","What is this place?","Where is another witness?","What do you know about Trump?","Anything unusual?"]
 if p.trust==0:topics.erase("Where is another witness?")
 if p.state=="BETRAYAL_FAILED":topics.append("Tell me what you were hiding.")
 for i in range(topics.size()):
  var topic=topics[i]
  button(panel,{"Who are you?":"Расскажи о себе","What is this place?":"Что это за место?","Where is another witness?":"Кто ещё был свидетелем?","What do you know about Trump?":"Что слышно о Трампе?","Anything unusual?":"Есть новости?","Tell me what you were hiding.":"Что ты скрывал?"}.get(topic,topic),Vector2(482,79+i*61),Vector2(450,50),func():conversation(npc,game.level.model.investigation.talk(npc.case_id,topic)))
 return_button()
 if is_instance_valid(game.merchant):game.social_field.offer(game,game.merchant.case_id,"street")
# Non-blocking, idempotent acknowledgement for routine saves and loads.
var _toast:PanelContainer
var _toast_timer:Timer
func toast(text:String)->void:
 if is_instance_valid(_toast):
  remove_child(_toast);_toast.queue_free()
 _toast=PanelContainer.new();_toast.name="FieldToast";_toast.z_index=50
 _toast.add_theme_stylebox_override("panel",DossierShell.box(Color("203430"),DossierShell.TEAL))
 _toast.mouse_filter=Control.MOUSE_FILTER_IGNORE
 var note=Label.new();note.text=text;note.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;note.add_theme_font_override("font",DossierShell.TEXT_FONT)
 note.add_theme_font_size_override("font_size",18);note.add_theme_color_override("font_color",DossierShell.PAPER)
 _toast.add_child(note);add_child(_toast);_position_toast()
 _toast_timer=Timer.new();_toast_timer.one_shot=true;_toast.add_child(_toast_timer)
 var shown:=_toast
 _toast_timer.timeout.connect(func():if is_instance_valid(shown):shown.queue_free())
 _toast_timer.start(2.4)

func _position_toast()->void:
 if not is_instance_valid(_toast):return
 var viewport:=get_viewport().get_visible_rect();var k=minf(viewport.size.x/960.,viewport.size.y/540.)
 _toast.scale=Vector2.ONE*k;_toast.size=Vector2(340.,45.);_toast.position=Vector2(viewport.get_center().x-170.*k,viewport.position.y+12.*k)
func close_notice()->void:
 if notice_origin.begins_with("menu") or notice_origin in ["paused","graphics","test_options","job_test_options"]:game.show_screen(notice_origin)
 elif notice_origin=="loading":game.show_screen("menu")
 else:game.resume()

func notice(text):
 if game.mode!="notice":notice_origin=game.mode
 game.mode="notice";game.controls.reset();clear_panel()
 title("Сообщение")
 scroll_text(scroll_column(Rect2(28,82,904,366)),text,23)
 button(panel,"Понятно",Vector2(672,470),Vector2(260,50),close_notice)

func strategy_menu(tab="overview"):
 if strategy_view==null:
  strategy_view=preload("res://scripts/strategy/interface.gd").new();strategy_view.setup(self)
 if tab in ["overview","diplomacy"]:
  open_dossier("factions");return
 strategy_view.open(tab)
