extends RefCounted
const Book=preload("res://scripts/dossier/shell.gd")

static func heading(view, section:String,title:String,note:String)->void:
 view.label(view.panel,section,Vector2(28,19),15,Book.TEAL).add_theme_font_override("font",Book.HEAD_FONT)
 view.label(view.panel,title,Vector2(28,42),35,Book.PAPER).add_theme_font_override("font",Book.HEAD_FONT)
 view.paragraph(view.panel,note,Vector2(28,97),904,17)
 Book.rule(view.panel,Vector2(28,132),Vector2(904,1),Color("465452"))

static func action(view,key:String,text:String,rect:Rect2,callback:Callable)->Button:
 var b:Button=view.button(view.panel,text,rect.position,rect.size,callback);b.name=key
 return b

static func pause(view)->void:
 var g=view.game
 heading(view,"BEAVER MAYHEM","Пауза","Смена, бой и движение мира приостановлены.")
 var resume=action(view,"Resume","Продолжить игру",Rect2(28,154,484,62),g.resume)
 resume.add_theme_stylebox_override("normal",Book.box(Color("34473d"),Book.GOLD));resume.add_theme_font_override("font",Book.HEAD_FONT)
 resume.add_theme_font_size_override("font_size",24);resume.grab_focus()
 action(view,"PauseInventory","Полевой блокнот",Rect2(28,236,484,56),view.inventory_panel)
 view.label(view.panel,"Снаряжение, характеристики и отношения с фракциями.",Vector2(34,296),16,Book.TEAL)
 action(view,"PauseJobs","Работа и смены",Rect2(28,344,235,48),g.work_board.open)
 action(view,"PauseJournal","Журнал",Rect2(277,344,235,48),view.journal)
 Book.rule(view.panel,Vector2(536,154),Vector2(1,240),Color("465452"))
 view.label(view.panel,"КАМПАНИЯ",Vector2(565,155),16,Book.TEAL)
 action(view,"Save","Сохранить",Rect2(563,199,176,48),g.save_game)
 action(view,"Load","Загрузить",Rect2(748,199,184,48),g.load_game)
 action(view,"Settings","Настройки",Rect2(563,265,369,48),view.open_graphics.bind("paused"))
 if not is_instance_valid(g.preserved_panel):action(view,"Title","Главное меню",Rect2(563,332,369,48),g.show_screen.bind("return_to_title"))
 Book.rule(view.panel,Vector2(28,425),Vector2(904,1),Color("465452"))
 view.label(view.panel,"Esc · Вернуться в игру",Vector2(28,458),16,Book.TEAL) if not OS.has_feature("mobile") else null
 action(view,"Lab","Полигон и тесты",Rect2(708,449,224,46),view.open_test_options.bind("paused"))

static func confirm_title(view)->void:
 heading(view,"КАМПАНИЯ","Выйти в главное меню?","Изменения после последнего сохранения не сохранятся автоматически.")
 var cancel=action(view,"CancelTitle","Остаться в игре",Rect2(28,242,400,58),view.game.show_screen.bind("paused"))
 action(view,"ConfirmTitle","В главное меню",Rect2(446,242,400,58),view.game.show_screen.bind("menu"))
 cancel.grab_focus()

static func outcome(view,dead:bool)->void:
 var g=view.game
 var text="Половина наличных потеряна. Мир продолжает жить."
 if dead and not str(g.recovery_notice).is_empty():text=g.recovery_notice
 elif dead and g.civic_administration_required():text="Вы вернётесь в доступную больницу вне боя. Половина наличных потеряна."
 elif not dead:text="Он вышел на орбиту. Ваша история на этом не заканчивается."
 heading(view,"ИТОГ","Вы выбыли" if dead else "Сделка состоялась",text)
 view.art(view.panel,view.player_art_path(),Vector2(92,162),Vector2(247,261))
 view.label(view.panel,"Кампания",Vector2(443,191),26,Book.PAPER)
 view.paragraph(view.panel,"При себе: $%d\nИсследовано районов: %d"%[g.money,g.level.explored.size()],Vector2(443,240),463,20)
 var resume=action(view,"Respawn" if dead else "Continue","Возродиться" if dead else "Продолжить",Rect2(443,373,398,60),g.restart);resume.grab_focus()

static func lab(view)->void:
 var g=view.game
 heading(view,"ПРОВЕРКА ИГРЫ","Техническое меню","Быстрый вход на смену и настройки тестирования.")
 action(view,"OpenTestJobs","Перейти на рабочую смену",Rect2(28,150,501,51),g.show_screen.bind("job_test_options"))
 view.label(view.panel,"Тестовая кампания",Vector2(550,154),20,Book.TEAL)
 action(view,"Immortal","Бессмертие: "+("вкл." if g.immortal else "выкл."),Rect2(550,196,382,47),func():g.set_immortal(not g.immortal);view.screen("test_options"))
 action(view,"Money","Установить баланс $1 000 000",Rect2(550,250,382,47),func():g.grant_test_money();view.screen("test_options"))
 view.paragraph(view.panel,"Сейчас: $%d. Деньги и бессмертие сохраняются вместе с миром."%g.money,Vector2(550,316),373,17)
 if view.test_return in ["menu","menu_settings"]:
  var scroll=view.scroll_column(Rect2(28,215,501,246),5)
  for entry in [["Пайн-Крик",g.open_district_preview],["Кампус SpaceX",g.open_spacex_preview],["Бобры · плотина",g.open_frontier_preview.bind("beaver")],["Нейтралы · старый посёлок",g.open_frontier_preview.bind("neutral")],["Изгои · после налёта",g.open_frontier_preview.bind("outcast")],["Новый процедурный мир",g.open_campaign_districts],["Загрузить процедурный мир",g.load_campaign_districts]]:
   var b=view.button(scroll,entry[0],Vector2.ZERO,Vector2(460,48),entry[1]);b.custom_minimum_size.y=48
 action(view,"Back","Назад",Rect2(742,475,190,46),g.show_screen.bind(view.test_return))
