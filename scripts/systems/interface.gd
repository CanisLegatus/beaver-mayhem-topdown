extends CanvasLayer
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
var atlas_page=0
var shop_message="Warm soup, sharp logs, honest prices."
func setup(g):
 game=g
 hud=Control.new();hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);hud.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(hud);hud.draw.connect(draw_hud)
 var top=Panel.new();top.position=Vector2(14,16);top.size=Vector2(512,70);top.add_theme_stylebox_override("panel",game.style(Color(.025,.065,.075,.95),12));top.mouse_filter=Control.MOUSE_FILTER_IGNORE;hud.add_child(top)
 hp=label(hud,"",Vector2(29,25),20,Color("f1ce88"));cash=label(hud,"",Vector2(200,29),20,Color("f1ce88"));progress=label(hud,"",Vector2(29,70),14,Color("a6c1bc"));objective=label(hud,"",Vector2(25,181),15,Color("d1c79d"))
 button(hud,"FACTIONS",Vector2(25,130),Vector2(150,42),strategy_menu)
 button(hud,"JOURNAL",Vector2(195,130),Vector2(150,42),journal)
 button(hud,"BAG",Vector2(365,130),Vector2(135,42),inventory_panel)
 button(hud,"MAP",Vector2(375,30),Vector2(68,49),toggle_map)
 button(hud,"Ⅱ",Vector2(459,30),Vector2(48,49),func():game.show_screen("paused"))
 objective.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;objective.size=Vector2(490,65)
 interact=button(hud,"E / TALK",Vector2(325,665),Vector2(174,52),game.interact);interact.hide()
 panel=Control.new();panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT);panel.size=Vector2(540,960);add_child(panel)
func label(parent,text,pos,size,color=Color("d1d9cd"))->Label:
 var l=Label.new();l.text=text;l.position=pos;l.add_theme_font_size_override("font_size",size);l.add_theme_color_override("font_color",color);l.mouse_filter=Control.MOUSE_FILTER_IGNORE;parent.add_child(l);return l
func paragraph(parent,text,pos,width,font_size=18)->Label:
 var l=label(parent,"",pos,font_size);l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;l.custom_minimum_size=Vector2(width,0);l.size=Vector2(width,10);l.text=text;return l
func button(parent,text,pos,size,action)->Button:
 var b=Button.new();b.text=text;b.position=pos;b.size=size;b.add_theme_font_size_override("font_size",18);b.add_theme_color_override("font_color",Color("152b2d"))
 for state in ["normal","hover","pressed"]:b.add_theme_stylebox_override(state,game.style(Color("edc17a") if state=="normal" else Color("ffe0a1") if state=="hover" else Color("a6c9b3"),8))
 b.pressed.connect(action);parent.add_child(b);return b
func clear_panel():
 for child in panel.get_children():panel.remove_child(child);child.queue_free()
 panel.show()
 var bg=ColorRect.new();bg.color=Color(.02,.045,.055,.97);bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);panel.add_child(bg)
func art(parent,path:String,pos:Vector2,size:Vector2,mod=Color.WHITE):
 if not ResourceLoader.exists(path):return
 var t=TextureRect.new();t.texture=load(path);t.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;t.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;t.position=pos;t.size=size;t.modulate=mod;t.mouse_filter=Control.MOUSE_FILTER_IGNORE;parent.add_child(t)
var test_return="menu"
func open_test_options(origin):
 test_return=origin;game.show_screen("test_options")
func screen(mode):
 map_open=false;clear_panel()
 if mode=="test_options":
  label(panel,"TEST OPTIONS",Vector2(38,180),36,Color("efca88"))
  paragraph(panel,"For testing the world and combat.",Vector2(38,250),464)
  button(panel,"IMMORTALITY: "+("ON" if game.immortal else "OFF"),Vector2(38,340),Vector2(464,60),func():game.set_immortal(not game.immortal);screen("test_options"))
  button(panel,"SET BALANCE TO $1,000,000",Vector2(38,430),Vector2(464,60),func():game.grant_test_money();screen("test_options"))
  paragraph(panel,"Balance: $%d\nImmortality and cash are saved with the game."%game.money,Vector2(38,530),464)
  button(panel,"BACK",Vector2(38,690),Vector2(464,60),func():game.show_screen(test_return))
  return
 if mode=="menu":
  art(panel,"res://assets/menu_v09.png",Vector2(10,35),Vector2(520,440))
  label(panel,"BEAVER MAYHEM",Vector2(38,490),43,Color("efca88"))
  label(panel,"LIVING WORLD INTELLIGENCE · v0.9.1",Vector2(38,552),18,Color("91c9c2"))
  paragraph(panel,"Three factions. Living streets. Unforgettable warnings.\nFind Trump. Survive the world's worst deal.",Vector2(38,594),464,17)
  button(panel,"START EXPLORING",Vector2(38,680),Vector2(464,55),game.resume)
  button(panel,"LOAD SAVED GAME",Vector2(38,746),Vector2(464,46),game.load_game)
  button(panel,"TEST OPTIONS",Vector2(38,802),Vector2(464,36),func():open_test_options(mode))
  button(panel,"SFX "+("OFF" if game.sound.muted else "ON"),Vector2(38,840),Vector2(220,45),func():game.sound.muted=not game.sound.muted;screen(mode))
  button(panel,"MUSIC "+("OFF" if game.sound.music_muted else "ON"),Vector2(282,840),Vector2(220,45),func():game.sound.toggle_music();screen(mode))
  paragraph(panel,"WASD / twin sticks · E: talk · I: inventory\n1 / 2: healing / running tonic · M: live map",Vector2(38,905),464,14)
  return
 label(panel,"PROCEDURAL WOODLAND REVENGE",Vector2(42,69),15,Color("7ea89e"))
 label(panel,"BEAVER\nMAYHEM",Vector2(38,108),62,Color("efca88"))
 label(panel,"LIVING WORLD INTELLIGENCE  /  v0.9.1",Vector2(42,274),18,Color("91c9c2"))
 if mode=="paused":
  button(panel,"TEST OPTIONS",Vector2(42,420),Vector2(456,54),func():open_test_options(mode))
  button(panel,"SAVE GAME",Vector2(42,340),Vector2(217,54),game.save_game)
  button(panel,"LOAD GAME",Vector2(281,340),Vector2(217,54),game.load_game)
 else:
  art(panel,"res://assets/player.png",Vector2(181,329),Vector2(178,178))
  if mode=="menu":button(panel,"LOAD SAVED GAME",Vector2(100,470),Vector2(340,50),game.load_game)
 var titles={"menu":"A NEW FOREST. A WORSE DEAL.","paused":"TAKE A BREATHER.","dead":"TIMBER. THE WORLD CONTINUES.","victory":"THE DEAL HAS LEFT THE PLANET."}
 paragraph(panel,titles.get(mode,""),Vector2(42,534),455,22)
 var desc="Witnesses talk. Documents endure. Engines follow.\nFind the tavern. Find Trump. Survive the deal."
 if mode=="dead":desc="Lose half your carried cash.\nYour world, evidence and upgrades remain."
 if mode=="paused":desc="SEED %d\n%d areas explored · %d enemies defeated"%[game.world_seed,game.level.explored.size(),game.kills]
 if mode=="victory":desc="You survived the paperwork. He went orbital.\n$%d collected · %d areas explored."%[game.money,game.level.explored.size()]
 paragraph(panel,desc,Vector2(42,602),455,17)
 button(panel,"START EXPLORING" if mode=="menu" else "RESUME" if mode=="paused" else "RESPAWN" if mode=="dead" else "CONTINUE",Vector2(42,689),Vector2(456,61),game.resume if mode in ["paused","menu"] else game.restart)
 button(panel,"SFX "+("OFF" if game.sound.muted else "ON"),Vector2(42,767),Vector2(217,45),func():game.sound.muted=not game.sound.muted;screen(mode))
 button(panel,"MUSIC "+("OFF" if game.sound.music_muted else "ON"),Vector2(281,767),Vector2(217,45),func():game.sound.toggle_music();screen(mode))
 button(panel,"VISUALS: "+("LOW" if game.low_quality else "HIGH"),Vector2(150,823),Vector2(240,34),func():toggle_quality(mode))
 paragraph(panel,"WASD + mouse / two thumbs\nE: inspect / talk · M: atlas · J: journal\nESC: pause / save · F5 / F9: save / load",Vector2(42,870),455,14)
func shop(message=""):
 if message!="":shop_message=message
 clear_panel()
 var p=game.level.model.investigation.people.get(game.merchant.case_id,{})
 var service=p.get("service","tavern")
 label(panel,service.to_upper(),Vector2(30,45),34,Color("efca88"))
 paragraph(panel,p.get("name","Seller")+" · "+p.get("task","absent")+"\n"+shop_message,Vector2(30,100),480,18)
 var catalog=preload("res://scripts/systems/inventory.gd").ITEMS
 var trade=preload("res://scripts/systems/trade.gd")
 var index=0
 for item in catalog:
  if catalog[item].shop!=service:continue
  var y=230+index*190;index+=1
  art(panel,"res://assets/item_"+item+".png",Vector2(30,y),Vector2(80,80))
  paragraph(panel,catalog[item].name+"\n"+catalog[item].description,Vector2(125,y),380,18)
  var reason=trade.unavailable(game,item)
  var b=button(panel,"$%d · %d / %d  —  BUY"%[trade.price(game,item),game.inventory.quantity(item),catalog[item].limit],Vector2(30,y+90),Vector2(480,48),func():game.purchase(item))
  b.disabled=reason!=""
  if reason!="":paragraph(panel,reason,Vector2(30,y+143),480,14)
 if service=="tavern":button(panel,"ASK ABOUT WITNESSES",Vector2(30,690),Vector2(480,45),func():
  var text="Ask "+game.level.model.investigation.address("witness-0")+"."
  game.level.model.investigation.record("witness-0",text);shop(text))
 label(panel,"YOUR CASH  $%d"%game.money,Vector2(30,770),23,Color("efca88"))
 button(panel,"RETURN",Vector2(30,865),Vector2(480,54),game.resume)
func inventory_panel():
 game.mode="inventory";game.controls.reset();clear_panel()
 label(panel,"INVENTORY",Vector2(30,65),32,Color("efca88"))
 var items=preload("res://scripts/systems/inventory.gd").ITEMS
 var index=0
 for item in ["heal","speed","resurrection"]:
  var y=160+index*190;index+=1
  art(panel,"res://assets/item_"+item+".png",Vector2(30,y),Vector2(80,80))
  paragraph(panel,items[item].name+" · %d / %d\n"%[game.inventory.quantity(item),items[item].limit]+items[item].description,Vector2(125,y),380,18)
  if item!="resurrection":button(panel,"USE",Vector2(125,y+90),Vector2(280,48),func():game.resume();game.inventory.use(item))
 paragraph(panel,"Maximum HP: %d · armor %d / 4\nRunning tonic remaining: %.1fs"%[game.player.max_hp,game.inventory.armor,game.inventory.boost],Vector2(30,760),480,18)
 button(panel,"RETURN",Vector2(30,865),Vector2(480,54),game.resume)
func greet(npc):
 clear_panel();label(panel,"A MOMENT IN THE VILLAGE",Vector2(36,100),28,Color("efca88"))
 var picture=TextureRect.new();picture.texture=npc.frames[0] if not npc.frames.is_empty() else null
 picture.position=Vector2(165,200);picture.size=Vector2(210,250);picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;panel.add_child(picture)
 paragraph(panel,npc.dialogue(),Vector2(38,500),464,22)
 button(panel,"BACK TO THE FOREST",Vector2(38,800),Vector2(464,53),game.resume)
func comic(speaker:String,text:String,page:int,count:int,next):
 clear_panel()
 label(panel,"THE GREAT WOOD DEAL",Vector2(30,35),28,Color("efca88"));label(panel,"COMIC  %d / %d"%[page+1,count],Vector2(32,81),16,Color("91c9c2"))
 var frame=Panel.new();frame.position=Vector2(24,133);frame.size=Vector2(492,423);frame.add_theme_stylebox_override("panel",game.style(Color("244349"),6));panel.add_child(frame)
 art(frame,"res://assets/player.png",Vector2(8,80),Vector2(240,320),Color.WHITE if speaker=="BEAVER" else Color(.65,.72,.75))
 art(frame,"res://assets/trump_%d.png"%((page+1)%3),Vector2(248,38),Vector2(237,360),Color.WHITE if speaker=="TRUMP" else Color(.65,.72,.75))
 var tail=Control.new();tail.mouse_filter=Control.MOUSE_FILTER_IGNORE;panel.add_child(tail)
 var anchor=110 if speaker=="BEAVER" else 408
 tail.draw.connect(func():tail.draw_colored_polygon(PackedVector2Array([Vector2(anchor-16,593),Vector2(anchor+16,593),Vector2(anchor,550)]),Color("eee4c9")))
 var bubble=Panel.new();bubble.position=Vector2(34,579);bubble.size=Vector2(472,197);bubble.add_theme_stylebox_override("panel",game.style(Color("eee4c9"),22));panel.add_child(bubble)
 label(bubble,speaker,Vector2(20,15),18,Color("31535b"))
 var words=paragraph(bubble,text,Vector2(20,49),432,23);words.add_theme_color_override("font_color",Color("243a3b"))
 for i in range(count):
  var p=Panel.new();p.position=Vector2(35+i*122,803);p.size=Vector2(108,5);p.add_theme_stylebox_override("panel",game.style(Color("edc17a") if i<=page else Color("31515a"),2));panel.add_child(p)
 button(panel,"NEXT PANEL →" if page<count-1 else "WATCH HIM FLY →",Vector2(34,849),Vector2(472,66),next)
func _process(dt):
 refresh_values()
 if strategy_view!=null:strategy_view.refresh(dt)
func refresh_values():
 hud.visible=game.mode=="playing"
 var size=game.get_viewport_rect().size
 game.controls.viewport_size=size
 hud.position=Vector2((size.x-540)/2,0)
 interact.position=Vector2(325,size.y-295)
 var panel_scale=minf(size.x/540.0,size.y/960.0)
 panel.scale=Vector2.ONE*panel_scale
 panel.position=(size-Vector2(540,960)*panel_scale)/2
 panel.size=Vector2(540,960)
 if panel.get_child_count()>0:
  var background=panel.get_child(0)
  if background is ColorRect:background.set_anchors_preset(Control.PRESET_TOP_LEFT);background.position=-panel.position/panel_scale;background.size=size/panel_scale
 if game.controls.left_id<0:game.controls.left_origin=Vector2(size.x*.22,size.y-140)
 if game.controls.right_id<0:game.controls.right_origin=Vector2(size.x*.78,size.y-140)
 if not is_instance_valid(game.player):return
 hp.text=("GOD · " if game.immortal else "")+"HP %d/%d"%[game.player.hp,game.player.max_hp];cash.text="$ %03d"%game.money
 progress.text="LOG +%d%%  /  RATE +%d%%  /  EXPLORED %d"%[game.damage_level*25,game.rate_level*10,game.level.explored.size()]
 objective.text=""
 if game.inventory.boost>0:objective.text+="RUNNING TONIC %.1fs  "%game.inventory.boost
 if game.inventory.reviving>0:objective.text+="RESURRECTION %.1fs"%game.inventory.reviving
 if game.player.confused_time>0:objective.text+="REPENTANCE %.1fs — AIM DISTORTED"%game.player.confused_time
 if is_instance_valid(game.strategy):
  var battle_text=game.strategy.state.battles.summary(game.strategy.state.key(Vector2i(game.player.position/800)))
  if battle_text!="":objective.text+="\n"+battle_text.left(60)
 if game.mode=="playing" and is_instance_valid(game.fields) and game.fields.count("car")>0:objective.text+="\nCONVOY — CLEAR THE ROADS"
 if game.mode=="playing" and is_instance_valid(game.pursuit) and not game.pursuit.vehicles.is_empty():objective.text+="\nPURSUIT — CLEAR THE ROADS"
 interact.visible=game.mode=="playing" and (game.nearby_npc()!=null or game.nearby_clue()!="" or game.nearby_terminal()!="" or not game.nearby_service().is_empty())
 if game.mode=="playing" and is_instance_valid(game.strategy) and not game.strategy.state.news.is_empty():
  objective.text+="\n"+str(game.strategy.state.news[-1].text).left(55)
 hud.queue_redraw()
func draw_hud():
 if game.mode!="playing":return
 var c=game.controls
 for right in [false,true]:
  var origin=(c.right_origin if right else c.left_origin)-hud.position
  var value=c.aiming if right else c.movement
  hud.draw_circle(origin,56,Color(.03,.09,.1,.25));hud.draw_arc(origin,56,0,TAU,40,Color(.72,.84,.76,.24),2);hud.draw_circle(origin+value*42,18,Color(.83,.77,.56,.35))
  hud.draw_string(ThemeDB.fallback_font,origin+Vector2(-23,83),"FIRE" if right else "MOVE",HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color(.7,.8,.75,.5))

func blocks_gameplay(pos:Vector2)->bool:
 for child in hud.get_children():
  if child is Button and child.visible and child.get_global_rect().has_point(pos):return true
 if Rect2(hud.position+Vector2(14,16),Vector2(512,140)).has_point(pos):return true
 return interact.visible and interact.get_global_rect().has_point(pos)

func toggle_quality(mode):
 game.low_quality=not game.low_quality;game.atmosphere.refresh=0
 for chunk in game.level.loaded.values():chunk.queue_redraw()
 screen(mode)

func toggle_map():
 if game.mode=="map":game.resume();return
 if game.mode!="playing":return
 game.controls.reset();game.mode="map";map_open=true;atlas()
func atlas():
 strategy_menu();strategy_view.open("territory");game.mode="map";map_open=true
func journal():
 if game.mode not in ["playing","journal"]:return
 game.mode="journal";game.controls.reset();clear_panel()
 label(panel,"INVESTIGATION JOURNAL",Vector2(30,55),28,Color("efca88"))
 var scroll=ScrollContainer.new();scroll.position=Vector2(30,120);scroll.size=Vector2(480,690);panel.add_child(scroll)
 var entries=VBoxContainer.new();entries.size_flags_horizontal=Control.SIZE_EXPAND_FILL;scroll.add_child(entries)
 var data=game.level.model.investigation
 if data.journal.is_empty():
  var intro=Label.new();intro.text="No leads yet. Ask residents about Trump.\nInspect roadside document satchels.";intro.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;entries.add_child(intro)
 for entry in data.journal.values():
  var text=Label.new();text.text="%s · %s\n%s\n"%[entry.get("category","Leads"),entry.status,entry.text];text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;text.custom_minimum_size.x=450;text.add_theme_font_size_override("font_size",19);entries.add_child(text)
 button(panel,"RETURN",Vector2(30,865),Vector2(480,54),game.resume)
func conversation(npc,message=""):
 clear_panel()
 var p=game.level.model.investigation.people[npc.case_id]
 label(panel,p.name,Vector2(30,55),30,Color("efca88"))
 paragraph(panel,p.occupation+" · "+p.district,Vector2(30,105),480,18)
 paragraph(panel,message if message!="" else "Good evening. What do you want to know?",Vector2(30,180),480,22)
 var topics=["Who are you?","What is this place?","Where is another witness?","What do you know about Trump?","Anything unusual?"]
 if p.trust==0:topics.erase("Where is another witness?")
 if p.state=="BETRAYAL_FAILED":topics.append("Tell me what you were hiding.")
 for i in range(topics.size()):
  var topic=topics[i]
  button(panel,topic,Vector2(30,460+i*65),Vector2(480,54),func():conversation(npc,game.level.model.investigation.talk(npc.case_id,topic)))
 button(panel,"RETURN",Vector2(30,865),Vector2(480,54),game.resume)
func notice(text):
 game.mode="notice";game.controls.reset();clear_panel()
 label(panel,"EVIDENCE",Vector2(30,90),32,Color("efca88"));paragraph(panel,text,Vector2(30,210),480,23)
 button(panel,"RETURN",Vector2(30,865),Vector2(480,54),game.resume)

func strategy_menu():
 if strategy_view==null:
  strategy_view=preload("res://scripts/strategy/interface.gd").new();strategy_view.setup(self)
 strategy_view.open()
