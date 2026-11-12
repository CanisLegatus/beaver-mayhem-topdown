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
 var top=Panel.new();top.position=Vector2(14,16);top.size=Vector2(512,88);top.add_theme_stylebox_override("panel",game.style(Color(.025,.065,.075,.95),12));top.mouse_filter=Control.MOUSE_FILTER_IGNORE;hud.add_child(top)
 hp=label(hud,"",Vector2(29,25),25,Color("f1ce88"));cash=label(hud,"",Vector2(200,29),20,Color("f1ce88"));progress=label(hud,"",Vector2(29,70),14,Color("a6c1bc"));objective=label(hud,"",Vector2(25,114),15,Color("d1c79d"))
 button(hud,"FACTIONS",Vector2(25,164),Vector2(229,44),strategy_menu)
 button(hud,"JOURNAL",Vector2(270,164),Vector2(229,44),journal)
 button(hud,"MAP",Vector2(375,30),Vector2(68,49),toggle_map)
 button(hud,"Ⅱ",Vector2(459,30),Vector2(48,49),func():game.show_screen("paused"))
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
func screen(mode):
 map_open=false;clear_panel()
 label(panel,"PROCEDURAL WOODLAND REVENGE",Vector2(42,69),15,Color("7ea89e"))
 label(panel,"BEAVER\nMAYHEM",Vector2(38,108),62,Color("efca88"))
 label(panel,"FACTION WARS  /  v0.6",Vector2(42,274),18,Color("91c9c2"))
 if mode=="paused":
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
 clear_panel();label(panel,"THE CROOKED DAM",Vector2(36,75),34,Color("efca88"));label(panel,"TAVERN & QUESTIONABLE ADVICE",Vector2(39,126),14,Color("91c9c2"))
 art(panel,"res://assets/keeper_1.png",Vector2(172,170),Vector2(195,215))
 paragraph(panel,"Keeper: A blond fellow was asking for rocket fuel.\nLocals may know more.\nRead road signs and ask witnesses.",Vector2(37,401),466,18)
 button(panel,"ASK ABOUT LOCAL WITNESSES",Vector2(38,450),Vector2(464,45),func():
  var text="Ask "+game.level.model.investigation.address("witness-0")+"."
  game.level.model.investigation.record("witness-0",text);shop(text))
 paragraph(panel,shop_message,Vector2(38,509),464,18)
 var trade=preload("res://scripts/systems/trade.gd")
 for i in range(3):
  var item=["heal","damage","rate"][i]
  var text=["FULL HEAL","LOG DAMAGE +25%","FIRE RATE +10%"][i]
  button(panel,text+"  /  $%d"%trade.price(game,item),Vector2(38,580+i*68),Vector2(464,53),func():game.purchase(item))
 label(panel,"YOUR CASH  $%d"%game.money,Vector2(39,802),23,Color("efca88"))
 button(panel,"BACK TO THE FOREST",Vector2(38,861),Vector2(464,53),game.resume)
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
func _process(_dt):refresh_values()
func refresh_values():
 hud.visible=game.mode=="playing"
 var size=game.get_viewport_rect().size
 game.controls.viewport_size=size
 hud.position=Vector2((size.x-540)/2,0)
 interact.position=Vector2(325,size.y-295)
 panel.position=(size-Vector2(540,960))/2
 panel.size=Vector2(540,960)
 if panel.get_child_count()>0:
  var background=panel.get_child(0)
  if background is ColorRect:background.set_anchors_preset(Control.PRESET_TOP_LEFT);background.position=-panel.position;background.size=size
 if game.controls.left_id<0:game.controls.left_origin=Vector2(size.x*.22,size.y-140)
 if game.controls.right_id<0:game.controls.right_origin=Vector2(size.x*.78,size.y-140)
 if not is_instance_valid(game.player):return
 hp.text="HP %02d"%game.player.hp;cash.text="$ %03d"%game.money
 progress.text="LOG +%d%%  /  RATE +%d%%  /  EXPLORED %d"%[game.damage_level*25,game.rate_level*10,game.level.explored.size()]
 objective.text="Find witnesses. Read signs. Follow the evidence."
 if game.mode=="playing" and is_instance_valid(game.fields) and game.fields.count("car")>0:objective.text+="\nCONVOY — CLEAR THE ROADS"
 if game.mode=="playing" and is_instance_valid(game.pursuit) and not game.pursuit.vehicles.is_empty():objective.text+="\nPURSUIT — CLEAR THE ROADS"
 interact.visible=game.mode=="playing" and (game.nearby_npc()!=null or game.nearby_clue()!="")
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
 if Rect2(hud.position+Vector2(25,164),Vector2(474,44)).has_point(pos):return true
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
 clear_panel()
 label(panel,"WOODLAND ATLAS",Vector2(30,40),31,Color("efca88"))
 label(panel,"Sheet %d / 4 · North ↑ · lots count east, then south"%(atlas_page+1),Vector2(30,92),15)
 var offset=Vector2i(atlas_page%2,atlas_page/2)*8
 var canvas=Control.new();canvas.position=Vector2(30,160);canvas.size=Vector2(480,480);canvas.mouse_filter=Control.MOUSE_FILTER_IGNORE;panel.add_child(canvas)
 var road=preload("res://scripts/world/road_network.gd").new();road.setup(game.level.model)
 canvas.draw.connect(func():
  var scale_value=480.0/6400
  var origin=Vector2(offset)*800
  for y in range(8):
   for x in range(8):
    var cell=offset+Vector2i(x,y)
    canvas.draw_rect(Rect2(Vector2(x,y)*60,Vector2(60,60)),game.level.model.BIOMES[game.level.model.chunks[cell].biome].color)
  for id in road.graph.get_point_ids():
   var a=road.graph.get_point_position(id)
   if not Rect2(origin,Vector2(6400,6400)).has_point(a):continue
   for other in road.graph.get_point_connections(id):
    var b=road.graph.get_point_position(other)
    if Rect2(origin,Vector2(6400,6400)).has_point(b):canvas.draw_line((a-origin)*scale_value,(b-origin)*scale_value,Color("b4a884"),2)
  for cell in game.level.model.chunks:
   var center=Vector2(cell)*800+Vector2(400,440)
   if not Rect2(origin,Vector2(6400,6400)).has_point(center):continue
   for building in game.level.model.chunks[cell].buildings:
    canvas.draw_rect(Rect2((building.rect.get_center()-origin)*scale_value-Vector2(2,2),Vector2(4,4)),Color("ead2a0"))
  for i in range(game.level.model.river_points.size()-1):
   var a=game.level.model.river_points[i];var b=game.level.model.river_points[i+1]
   if Rect2(origin,Vector2(6400,6400)).has_point(a) and Rect2(origin,Vector2(6400,6400)).has_point(b):canvas.draw_line((a-origin)*scale_value,(b-origin)*scale_value,Color("72b8c9"),5)
  for y in range(4):
   for x in range(4):
    var cell=offset+Vector2i(x,y)*2
    var p=Vector2(x,y)*120
    canvas.draw_rect(Rect2(p,Vector2(120,120)),Color("91c9c2"),false,1)
    var name=game.level.model.investigation.district(cell).replace(" ","\n")
    var lines=name.split("\n")
    for i in range(lines.size()):canvas.draw_string(ThemeDB.fallback_font,p+Vector2(6,20+i*17),lines[i],HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("fff0ca"))
    canvas.draw_string(ThemeDB.fallback_font,p+Vector2(6,108),"Lots %d–%d / %d–%d"%[cell.x+1,cell.x+2,cell.y+1,cell.y+2],HORIZONTAL_ALIGNMENT_LEFT,-1,10,Color("fff0ca")))
 for i in range(4):
  var page=i
  button(panel,["NW","NE","SW","SE"][i],Vector2(30+i*122,670),Vector2(112,48),func():atlas_page=page;atlas())
 paragraph(panel,"Roads: tan · district borders: mint\nThis atlas contains no live locations.\nMatch road signs and lot numbers to the sheets.",Vector2(30,740),480,18)
 button(panel,"RETURN",Vector2(30,865),Vector2(480,54),game.resume)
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
