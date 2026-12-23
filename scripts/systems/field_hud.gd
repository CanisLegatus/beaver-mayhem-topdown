extends Control
# Presentation only: every counter and marker reads existing game authorities.
const Signals=preload("res://scripts/strategy/map_signals.gd")
const Civilians=preload("res://scripts/strategy/civilian_life.gd")
const MAP_ROAD_RADIUS:=2200.0
const MAP_MARKER_RADIUS:=1700.0
const MAP_HOME:=Color("79f6d4")
const MAP_FRIEND:=Color("7ed9aa")
const MAP_CIVILIAN:=Color("adc8d7")
const GOLD=Color("ffc94e")
const INK=Color("10191f")
const WHITE=Color("f4f1e8")
const MUTED=Color("a8b2b8")
const BLUE=Color("26b9ed")
const RED=Color("f45850")
const NAMES={"beaver":"БОБРЫ","spacex":"SpaceX","redneck":"ЛЕСОРУБЫ","outcast":"ИЗГОИ","neutral":"ФРОНТИР","player":"ИГРОК"}
const PLAYER_CARD=Rect2(12,12,244,128)
const BATTLE_SIZE=Vector2(310,82)
const STICK_BOTTOM=78.0
const DODGE_SIZE=50.0
var game
var view
var hp:Label
var cash:Label
var progress:Label
var objective:Label
var talk_note:Label
var note_left:=0.0
var talking_context_battle:=false
var mouse_context:Dictionary={}
var swallow_mouse:=false
var arc:Control
var interact:Button
var building_button:Button
var transit_button:Button
var transit_offer:=""
var mouse_offer:=""
var location:Label
var province:Label
var left_name:Label
var world_clock:Label
var capture_caption:Label
var combat_detail:Label
var player_portrait:TextureRect
var battle_title:Label
var left_score:Label
var right_score:Label
var capture_label:Label
var reinforcement_label:Label
var reinforcement_source:Label
var reinforcement_time:Label
var heal_count:Label
var speed_count:Label
var weapon_stats:Label
var status:Label
var dodge:Button
var heal:Button
var tonic:Button
var map_button:Button
var pause_button:Button
var command_button:Button
var journal_button:Button
var reinforcement_icon:TextureRect
var reinforcement_icons={}
var battle_nodes=[]
var reinforcement_nodes=[]
var icons={}
var portraits={}
var buttons=[]
var width=960.0
var height=540.0
var battle_card:Rect2
var reinforcement_card:Rect2
var quick_bar:Rect2
var map_center:Vector2
var centered_nodes:Dictionary
var quick_slots:Array[Button]
var indoor_run:=false
var territory={}
var battle={}
var incoming={}
var incoming_eta=0.0
var incoming_progress=0.0
var faction_left="beaver"
var faction_right="spacex"
var refresh_clock=0.0
var map_points=[]
var map_buildings=[]
var map_roads=[]
var _map_road_window:=Rect2i()
var _map_topology:Dictionary={}
var _map_road_rows:Array=[]
var map_circle=PackedVector2Array()
func setup(v):
 view=v;game=v.game;mouse_filter=Control.MOUSE_FILTER_IGNORE
 for name in ["beaver","spacex","redneck","outcast","portrait","launcher","reinforcement"]:icons[name]=load("res://assets/ui/"+name+".png")
 icons.spacex=load("res://assets/ui/spacex-shield-v3.png")
 for faction in ["beaver","spacex","redneck"]:reinforcement_icons[faction]=load("res://assets/ui/reinforcement-"+faction+"-v2.png")
 left_name=word("",Vector2(24,38),14);left_name.size.x=146;left_name.clip_text=true
 left_score=word("",Vector2(58,32),23);right_score=word("",Vector2(146,32),23)
 battle_title=word("БОЙ ЗА ПРОВИНЦИЮ",Vector2(8,8),11);battle_title.size.x=208;battle_title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 capture_label=word("",Vector2(233,15),19)
 world_clock=word("",Vector2(233,19),15,GOLD)
 capture_caption=word("",Vector2(233,59),9,MUTED)
 battle_nodes=[left_score,right_score,capture_label]
 portraits.left=picture("beaver",Rect2(8,29,40,43));portraits.right=picture("spacex",Rect2(174,29,40,43))
 pause_button=action("Ⅱ",Rect2(0,0,44,44),func():game.field_menu(game.show_screen.bind("paused")));pause_button.tooltip_text="Пауза / Esc"
 player_portrait=picture("portrait",Rect2(20,20,54,59))
 hp=word("",Vector2(82,22),15);cash=word("",Vector2(82,59),12,GOLD)
 status=word("",Vector2(199,55),11,MUTED)
 location=word("",Vector2(38,80),15);location.size.x=206;location.clip_text=true
 province=word("",Vector2(38,101),10,MUTED);province.size.x=206;province.clip_text=true
 reinforcement_label=word("ПОДКРЕПЛЕНИЕ",Vector2(47,5),10)
 reinforcement_source=word("",Vector2(47,23),10,MUTED);reinforcement_source.size.x=134;reinforcement_source.clip_text=true
 reinforcement_time=word("",Vector2(196,10),14,GOLD)
 reinforcement_icon=picture("reinforcement",Rect2(6,5,37,30))
 reinforcement_nodes=[reinforcement_label,reinforcement_source,reinforcement_time,reinforcement_icon]
 map_button=action("",Rect2(0,0,140,140),func():game.field_menu(view.toggle_map));map_button.tooltip_text="Живая карта / M"
 for state in ["normal","hover","pressed","focus"]:map_button.add_theme_stylebox_override(state,StyleBoxEmpty.new())
 map_button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
 command_button=action("⚑",Rect2(0,0,44,44),func():game.field_menu(view.strategy_menu));command_button.tooltip_text="Фракции / F"
 journal_button=action("≡",Rect2(0,0,44,44),func():game.field_menu(view.journal));journal_button.tooltip_text="Журнал расследования / J"
 combat_detail=word("",Vector2.ZERO,12,WHITE);combat_detail.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;combat_detail.size=Vector2(244,0)
 objective=word("",Vector2.ZERO,12,GOLD);objective.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;objective.size=Vector2(244,0)
 interact=action("E · ВЗАИМОДЕЙСТВИЕ",Rect2(0,0,224,46),game.interact);interact.add_theme_font_size_override("font_size",16);interact.hide()
 building_button=action("G · ВОЙТИ",Rect2(0,0,224,48),_secondary_action);building_button.hide()
 for button:Button in [interact,building_button]:
  button.focus_mode=Control.FOCUS_NONE
  button.pressed.disconnect(button.get_meta("hud_action"))

 talk_note=word("Собеседник уже недоступен",Vector2.ZERO,15,GOLD)
 talk_note.custom_minimum_size.x=284
 talk_note.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 talk_note.hide()
 visibility_changed.connect(func():
  if not visible:cancel_gestures())
 transit_button=action("T · ТРАНСПОРТ",Rect2(0,0,224,48),_transit_clicked);transit_button.hide()
 transit_button.button_down.connect(func():mouse_offer=transit_offer)
 transit_button.add_theme_font_size_override("font_size",15)
 transit_button.add_theme_color_override("font_disabled_color",GOLD)
 dodge=preload("res://scripts/systems/dodge_button.gd").new()
 dodge.text="»"
 dodge.size=Vector2.ONE*DODGE_SIZE
 dodge.add_theme_font_size_override("font_size",24)
 for style in ["normal","hover","pressed","focus","disabled"]:
  dodge.add_theme_stylebox_override(style,StyleBoxEmpty.new())
 dodge.pressed.connect(game.request_dodge)
 add_child(dodge)
 dodge.focus_mode=Control.FOCUS_NONE
 dodge.tooltip_text="Уворот / Пробел"
 heal=action("",Rect2(0,0,55,53),func():game.inventory.use("heal"));heal.tooltip_text="Аптечка / 1"
 tonic=action("",Rect2(0,0,55,53),func():game.inventory.use("speed"));tonic.tooltip_text="Тоник скорости / 2"
 view.art(heal,"res://assets/ui/medkit.png",Vector2(3,2),Vector2(44,42))
 view.art(tonic,"res://assets/ui/tonic.png",Vector2(3,2),Vector2(44,42))
 heal_count=word("",Vector2(0,0),13);remove_child(heal_count);heal.add_child(heal_count);heal_count.position=Vector2(39,33)
 speed_count=word("",Vector2(0,0),13);remove_child(speed_count);tonic.add_child(speed_count);speed_count.position=Vector2(39,33)
 # Retain this rail's slot geometry for the compact equipment control; the old
 # decorative launcher and weapon-stat plate are deliberately not constructed.
 var weapon=action("",Rect2(0,0,170,53),func():pass)
 weapon.mouse_filter=Control.MOUSE_FILTER_IGNORE;weapon.hide()
 var tools=action("",Rect2(0,0,47,53),func():game.field_menu(view.strategy_menu));tools.tooltip_text="Командование / F"
 var bag=action("",Rect2(0,0,47,53),func():game.field_menu(view.inventory_panel));bag.tooltip_text="Инвентарь / I"
 view.art(tools,"res://assets/ui/tools.png",Vector2(4,4),Vector2(39,42))
 view.art(bag,"res://assets/ui/backpack.png",Vector2(4,4),Vector2(39,42))
 progress=word("",Vector2.ZERO,11,MUTED)
 progress.size.x=410;progress.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 quick_slots=[heal,tonic,weapon,tools,bag]
 for node in [left_name,left_score,right_score,battle_title,capture_label,world_clock,capture_caption,portraits.left,portraits.right]+reinforcement_nodes:
  centered_nodes[node]=node.position
 arc=preload("res://scripts/equipment/field_arc.gd").new();add_child(arc);arc.setup(self)
 # The semantic context button stays alive as the source of captured NPC/door offers.
 # Only the round primary depicts it; its old rail cannot intercept an invisible hit.
 interact.self_modulate.a=0.;interact.mouse_filter=Control.MOUSE_FILTER_IGNORE
func set_player_portrait(look_id:int)->void:
 var texture:Texture2D=game.assets.get_texture("family/sprites/%02d"%look_id) if look_id!=game.CLASSIC_LOOK else null
 player_portrait.texture=icons.portrait
 if texture:
  var face:=AtlasTexture.new()
  face.atlas=texture
  face.region=Rect2(51,63,154,144)
  face.filter_clip=true
  player_portrait.texture=face

func word(text_value,pos,font_size,color=WHITE)->Label:
 var l=view.label(self,text_value,pos,font_size,color)
 l.add_theme_color_override("font_shadow_color",Color(0,0,0,.8));l.add_theme_constant_override("shadow_offset_y",1)
 return l
func picture(name,rect)->TextureRect:
 var p=TextureRect.new();p.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;p.texture=icons[name];p.position=rect.position;p.size=rect.size;p.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;p.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(p);return p
func chrome(fill,border,radius=10)->StyleBoxFlat:
 var s=StyleBoxFlat.new();s.bg_color=fill;s.border_color=border;s.set_border_width_all(1);s.set_corner_radius_all(radius);s.shadow_color=Color(0,0,0,.45);s.shadow_size=3;s.shadow_offset=Vector2(0,2);return s
func menu_theme()->Theme:
 var theme=Theme.new()
 theme.set_stylebox("normal","Button",chrome(Color("152229"),Color("897347"),8))
 theme.set_stylebox("hover","Button",chrome(Color("263a42"),GOLD,8))
 theme.set_stylebox("pressed","Button",chrome(Color("394b42"),GOLD,8))
 theme.set_stylebox("disabled","Button",chrome(Color("131b20"),Color("394348"),8))
 theme.set_stylebox("focus","Button",chrome(Color(0,0,0,0),GOLD,8))
 theme.set_color("font_color","Button",WHITE);theme.set_color("font_hover_color","Button",GOLD);theme.set_color("font_disabled_color","Button",Color("727f86"))
 theme.set_color("font_color","Label",WHITE)
 theme.set_stylebox("panel","Panel",chrome(INK,Color("5f665d")))
 return theme
func action(text_value,rect,callback,accent=false)->Button:
 var b=Button.new();b.text=text_value;b.position=rect.position;b.size=rect.size;b.add_theme_font_size_override("font_size",23);b.add_theme_color_override("font_color",WHITE)
 b.add_theme_stylebox_override("normal",chrome(Color(.035,.055,.065,.94),GOLD if accent else Color("7a8588")))
 b.add_theme_stylebox_override("hover",chrome(Color("243a42"),GOLD))
 b.add_theme_stylebox_override("pressed",chrome(Color("42544a"),GOLD))
 b.add_theme_stylebox_override("disabled",chrome(Color(.04,.06,.07,.75),Color("475056")))
 b.add_theme_stylebox_override("focus",chrome(Color(0,0,0,0),GOLD))
 b.pressed.connect(callback);b.set_meta("hud_action",callback);add_child(b);buttons.append(b);return b
func layout(area:Rect2):
 var factor=minf(area.size.x/960.0,area.size.y/540.0)
 scale=Vector2.ONE*factor
 position=area.position;size=area.size/factor
 width=size.x;height=size.y
 battle_card=Rect2(Vector2((width-BATTLE_SIZE.x)/2,12),BATTLE_SIZE)
 reinforcement_card=Rect2(Vector2(width-278,214),Vector2(262,49))
 for node in centered_nodes:
  node.position=centered_nodes[node]+(reinforcement_card.position if node in reinforcement_nodes else battle_card.position)
 pause_button.position=Vector2(width-56,12)
 journal_button.position=pause_button.position-Vector2(51,0)
 command_button.position=journal_button.position-Vector2(51,0)
 map_center=Vector2(width-86,138)
 map_circle.clear()
 for i in range(48):map_circle.append(map_center+Vector2.from_angle(i*TAU/48)*65)
 map_button.position=map_center-Vector2(70,70)
 quick_bar=Rect2(Vector2((width-430)/2,height-101),Vector2(430,89))
 var x=quick_bar.position.x+10
 for button in quick_slots:
  button.position=Vector2(x,quick_bar.position.y+8)
  x+=button.size.x+9
 progress.position=quick_bar.position+Vector2(10,68)
 interact.position=Vector2(width-236,height-224)
 building_button.position=interact.position-Vector2(0,53)
 talk_note.position=Vector2((width-284)*.5,160.)
 transit_button.position=interact.position-Vector2(240,0)
 dodge.position=stick_home(false)+Vector2(60,-55)
 if is_instance_valid(arc):
  arc.update_layout()
  interact.size=Vector2.ONE*(arc.r*2.);interact.position=arc.centers.primary-interact.size*.5
 game.controls.touch_area=area
 game.controls.stick_radius=55.0*factor
 if game.controls.left_id<0:game.controls.left_origin=position+stick_home(false)*factor
 if game.controls.right_id<0:game.controls.right_origin=position+stick_home(true)*factor
 update_status_position()
func stick_home(right:bool)->Vector2:
 return Vector2(width-84 if right else 84,height-STICK_BOTTOM)
func update_status_position():
 combat_detail.position=Vector2(PLAYER_CARD.position.x+5,PLAYER_CARD.end.y+8)
 objective.position=Vector2(combat_detail.position.x,combat_detail.position.y+(combat_detail.get_minimum_size().y+6 if combat_detail.visible else 0))
func refresh(dt):
 var timings=game.perf_timings
 var started=Time.get_ticks_usec() if timings else 0
 _hud_step(dt)
 if is_instance_valid(arc):arc.refresh_context()
 if timings:timings.record("hud",started)

func _hud_step(dt):
 if not is_instance_valid(game.player) or not is_instance_valid(game.strategy):return
 var s=game.strategy.state;var cell=Vector2i(game.player.position/800);territory=s.territories[s.key(cell)]
 hp.text="HP %d/%d"%[game.player.hp,game.player.max_hp];cash.text="$ %03d"%game.money;status.text=str(game.inventory.armor)
 # Fit large test/save balances without hiding their exact value or armor.
 cash.add_theme_font_size_override("font_size",10 if game.money>=100000 else 12)
 indoor_run=game.uses_indoor_hud()
 for n in [pause_button,map_button,command_button,journal_button,dodge,battle_title,capture_caption,progress,objective]:n.show()
 for b in quick_slots:b.show()
 quick_slots[2].hide()
 location.text=game.level.model.investigation.district(cell);province.text="Пров.: "+territory.district
 battle=Signals.local_battle(s,territory.id);incoming={};incoming_eta=INF
 faction_left="beaver";faction_right=territory.owner if territory.owner!="beaver" else "spacex"

 if not battle.is_empty():
  faction_right=territory.owner if battle.sides.has(territory.owner) else battle.sides.keys()[-1]
  for f in battle.sides:
   if f!=faction_right:faction_left=f;break
 var fighting=not battle.is_empty() or territory.capture>0 or territory.status=="Contested"
 var danger:bool=fighting or game.indoor_pursuers_active() or game.player.hit_grace>0.
 if danger and not talking_context_battle:cancel_gestures()
 talking_context_battle=danger
 note_left=maxf(0.,note_left-dt)
 talk_note.visible=note_left>0.
 for n in battle_nodes:n.visible=fighting
 if fighting:
  if battle.is_empty():faction_left=territory.claimant if territory.claimant!="" else "beaver";faction_right=territory.owner
  left_score.text=str(battle.get("sides",{}).get(faction_left,{}).get("tickets",s.troop_count(territory.id) if territory.owner==faction_left else 0))
  right_score.text=str(battle.get("sides",{}).get(faction_right,{}).get("tickets",s.troop_count(territory.id) if territory.owner==faction_right else 0))
  capture_label.text="%d%%"%int(clampf(territory.capture/s.capture_duration,0,1)*100)
  capture_label.visible=game.strategy.held==territory.id
 else:faction_right=territory.owner
 left_name.text=NAMES.get(territory.owner,territory.owner);left_name.visible=not fighting
 portraits.left.texture=icons.get(faction_left,icons.beaver);portraits.right.texture=icons.get(faction_right,icons.beaver)
 portraits.left.visible=fighting
 portraits.right.visible=faction_right!="neutral"
 battle_title.text="ТИКЕТЫ СТОРОН" if fighting else "ВЛАДЕЛЕЦ ПРОВИНЦИИ"
 world_clock.visible=not capture_label.visible;world_clock.text=Civilians.clock_text(s.time)
 capture_caption.text="ЗАХВАТ" if capture_label.visible else "ВРЕМЯ"
 combat_detail.text=Signals.capture_details(game.strategy,territory)
 if not battle.is_empty():
  if combat_detail.text!="":combat_detail.text+="\n"
  var participants=0
  for side in battle.sides.values():participants+=side.tickets
  combat_detail.text+="Участников %d · в волне %d · гарнизон %d"%[participants,battle.active.size(),s.troop_count(territory.id)]
 combat_detail.visible=combat_detail.text!=""
 for o in s.operations.values():
  if o.target!=territory.id or o.get("purpose","")!="reinforce" or o.status!="Traveling":continue
  var eta=0.0;var full=0.0;var remaining=0.0;var vehicle_found=false
  for id in o.get("vehicle_ids",[]):
   var v=s.fleet.vehicles.get(id,{})
   if v.is_empty() or v.task!=o.id or v.status not in ["Loading","Traveling","Unloading"] or v.passengers.is_empty():continue
   vehicle_found=true;var distance=route_distance(v.position,v.route,v.index);var total=route_distance(v.route[0] if not v.route.is_empty() else v.position,v.route,0)
   var seconds=distance/maxf(1,s.fleet.model(v).speed*(.5 if v.hp<s.fleet.model(v).hp*.3 else 1.0))
   if v.status=="Loading":seconds=INF
   elif v.status=="Unloading":seconds=v.wait
   if seconds>=eta:eta=seconds;remaining=distance;full=total
  if not vehicle_found:eta=INF
  if incoming.is_empty() or eta<incoming_eta:incoming=o;incoming_eta=eta;incoming_progress=clampf(1-remaining/maxf(1,full),0,1)
 for n in reinforcement_nodes:n.visible=not incoming.is_empty()
 if not incoming.is_empty():
  reinforcement_icon.texture=reinforcement_icons.get(incoming.faction,icons.reinforcement)
  reinforcement_label.text="РЕЗЕРВ · %d"%incoming.soldiers.size()
  reinforcement_source.text=Signals.operation_phase(s,incoming).capitalize()
  reinforcement_time.text="~%d:%02d"%[int(incoming_eta)/60,int(incoming_eta)%60] if is_finite(incoming_eta) else "—"
 heal_count.text=str(game.inventory.quantity("heal"));speed_count.text=str(game.inventory.quantity("speed"))
 heal.disabled=game.inventory.quantity("heal")==0 or game.player.hp>=game.player.max_hp;tonic.disabled=game.inventory.quantity("speed")==0

 progress.text="ИССЛЕДОВАНО %d / %d                         ПОБЕД %d"%[game.level.explored.size(),game.level.model.chunks.size(),game.kills]
 objective.text="БЕССМЕРТИЕ\n" if game.immortal else ""
 if game.strategy.state.civic_enabled and territory.has("owner"):
  var level:int=game.strategy.state.civic_law.level(territory.owner)
  if level>0:objective.text+="РОЗЫСК %d\n"%level
 if game.inventory.boost>0:objective.text+="ТОНИК %.1fс\n"%game.inventory.boost
 if game.inventory.reviving>0:objective.text+="ВОЗРОЖДЕНИЕ %.1fс\n"%game.inventory.reviving
 if game.player.confused_time>0:objective.text+="ПОКАЯНИЕ %.1fс\n"%game.player.confused_time
 if is_instance_valid(game.pursuit) and not game.pursuit.vehicles.is_empty():objective.text+="ПРЕСЛЕДОВАНИЕ · ОСВОБОДИ ДОРОГУ"
 if indoor_run:
  var room:Control=game.indoor_field_room()
  location.text="Дом" if game.mode=="home" else str(game.active_portal.get("label","Интерьер"))
  province.text="Пров.: "+territory.district
  var caption:String=room.field_action_text()
  interact.text="E · "+caption
  interact.tooltip_text=caption
  interact.visible=not caption.is_empty()
  for n in centered_nodes:n.hide()
  var nearby:Dictionary=room.person_nearby() if room.has_method("person_nearby") else {}
  building_button.visible=not nearby.is_empty() and caption!=nearby.title
  if building_button.visible:building_button.text="G · "+str(nearby.title)
  transit_button.hide()
  queue_redraw()
  return
 building_button.text="G · ВОЙТИ"
 var at_home:bool=game.can_enter_home()
 var door:Dictionary=game.nearby_building() if not at_home else {}
 var door_action:="ВЗЛОМ" if game.house_access.locked(game,door) else "ВОЙТИ"
 building_button.text="G · "+door_action
 var stop:Dictionary=game.nearby_transit()
 var npc=game.nearby_npc()
 var context:bool=npc!=null or game.nearby_terminal()!=""
 var service:bool=not game.nearby_service().is_empty()
 interact.text="E · ГОВОРИТЬ" if npc!=null and not at_home else "E · ВОЙТИ ДОМОЙ" if at_home else "E · "+door_action if not door.is_empty() and not context else "E · ВЗАИМОДЕЙСТВИЕ"
 interact.tooltip_text=str(door.get("label",""))
 interact.visible=game.mode=="playing" and (at_home or context or service or not door.is_empty())
 building_button.visible=game.mode=="playing" and not door.is_empty() and context
 building_button.tooltip_text=str(door.get("label",""))
 transit_button.visible=game.mode=="playing" and not stop.is_empty()
 transit_offer=""
 if not stop.is_empty():
  transit_button.disabled=false
  if stop.mode=="metro":
   transit_button.text="T · СПУСТИТЬСЯ В МЕТРО"
   transit_offer="metro:"+str(stop.id)
  else:
   var run:Dictionary=game.surface_bus.at_stop(stop.id)
   transit_button.disabled=run.is_empty()
   transit_offer=game.surface_bus.visit(run)
   transit_button.text=game.surface_bus.estimate(stop.id) if run.is_empty() else "T · СЕСТЬ\n"+game.surface_bus.destination(run,run.phase)
  transit_button.tooltip_text=str(stop.name)

 update_status_position()
 refresh_clock-=dt
 if refresh_clock<=0:refresh_clock=.2;refresh_map()
 queue_redraw()
func route_distance(origin,route,index)->float:
 var distance=0.0;var previous=Vector2(origin)
 for i in range(index,route.size()):distance+=previous.distance_to(Vector2(route[i]));previous=Vector2(route[i])
 return distance
func dodge_at(pos:Vector2)->bool:
 return visible and dodge.visible and dodge._has_point(get_global_transform().affine_inverse()*pos-dodge.position)
func blocks(pos)->bool:
 if is_instance_valid(arc) and not arc.hit(get_global_transform().affine_inverse()*pos).is_empty():return true
 if dodge_at(pos):return true
 var p=get_global_transform().affine_inverse()*pos
 for b in buttons:
  if b==interact:continue
  if b.visible and Rect2(b.position,b.size).has_point(p):return true
 if PLAYER_CARD.has_point(p) or quick_bar.has_point(p) or (not indoor_run and battle_card.has_point(p)):return true
 return not incoming.is_empty() and reinforcement_card.has_point(p)
func plate(rect,border=Color("59636a")):
 draw_style_box(chrome(Color(.025,.04,.05,.94),border,12),rect)
 draw_line(rect.position+Vector2(12,2),rect.position+Vector2(rect.size.x-12,2),Color(1,1,1,.1),1)
func bar(rect,value,color):
 draw_style_box(chrome(Color("303638"),Color(0,0,0,0),int(rect.size.y/2)),rect)
 if value>.001:
  var filled=Rect2(rect.position,Vector2(maxf(rect.size.y,rect.size.x*clampf(value,0,1)),rect.size.y))
  draw_style_box(chrome(color,Color(0,0,0,0),int(rect.size.y/2)),filled)
  draw_line(filled.position+Vector2(5,2),filled.end-Vector2(5,filled.size.y-2),Color(1,1,1,.2),1)
func _draw():
 if not is_instance_valid(game.player) or territory.is_empty():return
 if game.player.status.blind>0:
  draw_rect(Rect2(Vector2.ZERO,size),Color("1a2c32"))
  var fog=game.assets.get_texture("fx_blind")
  if fog:draw_texture_rect(fog,Rect2(Vector2.ZERO,size),false,Color(1,1,1,.42))
 draw_command_rail(PLAYER_CARD)
 if not indoor_run:draw_command_rail(battle_card)
 if left_score.visible:
  draw_set_transform(battle_card.position)
  draw_colored_polygon(PackedVector2Array([Vector2(31,29),Vector2(87,29),Vector2(94,48),Vector2(87,69),Vector2(31,69)]),Color("126a8c"))
  draw_colored_polygon(PackedVector2Array([Vector2(130,29),Vector2(186,29),Vector2(186,69),Vector2(130,69),Vector2(123,48)]),Color("882831"))
  draw_swords(Vector2(109,48))
  if capture_label.visible:bar(Rect2(233,45,65,8),territory.capture/game.strategy.state.capture_duration,GOLD)
  draw_set_transform(Vector2.ZERO)
 bar(Rect2(82,44,158,8),float(game.player.hp)/maxf(1,game.player.max_hp),Color("83bf39") if game.player.hp>game.player.max_hp*.3 else RED)
 var motion=game.player.locomotion
 draw_rect(Rect2(82,53,88,4),Color("303638"))
 draw_rect(Rect2(82,53,88*motion.stamina/motion.MAX_STAMINA,4),Color("66d6e1") if motion.ready_to_dodge() else Color("b3a17d"))
 var shield=PackedVector2Array([Vector2(184,58),Vector2(189,56),Vector2(194,58),Vector2(193,64),Vector2(189,68),Vector2(185,64),Vector2(184,58)])
 draw_colored_polygon(shield,Color("636e72"));draw_polyline(shield,WHITE,1,true)
 draw_circle(Vector2(25,91),6,GOLD);draw_circle(Vector2(25,91),2.5,INK);draw_colored_polygon(PackedVector2Array([Vector2(20,94),Vector2(30,94),Vector2(25,104)]),GOLD)
 if not indoor_run and not incoming.is_empty():
  plate(reinforcement_card,GOLD.darkened(.4))
  bar(Rect2(reinforcement_card.position+Vector2(47,42),Vector2(202,2)),incoming_progress,GOLD)
 draw_minimap()
 plate(quick_bar,Color("4a4f4b"))
 bar(Rect2(quick_bar.position+Vector2(10,65),Vector2(410,3)),float(game.level.explored.size())/maxi(1,game.level.model.chunks.size()),GOLD)
 draw_sticks()
 var reserve:float=game.jigota_charge.fraction()
 var ink:=Color("#d6a5ff") if reserve>0.0 else Color("#f27d72")
 draw_string(ThemeDB.fallback_font,Vector2(26,124),"ДЖИГОТНОСТЬ  %d%%"%ceili(reserve*100.0),HORIZONTAL_ALIGNMENT_LEFT,-1,9,ink)
 bar(Rect2(26,129,213,5),reserve,ink)
 var center=dodge.position+dodge.size*.5
 var radius=DODGE_SIZE*.5
 draw_circle(center,radius,Color(.035,.055,.065,.96),true,-1,true)
 draw_arc(center,radius-2,0,TAU,32,Color("56666a"),2,true)
 var charge=game.player.locomotion.stamina/game.player.locomotion.MAX_STAMINA
 if charge>0.0 and reserve>0.0:draw_arc(center,radius-2,-PI/2,-PI/2+TAU*charge,32,Color("e1c16e"),2.5,true)
 if reserve<=0.0:draw_line(center-Vector2(13,13),center+Vector2(13,13),Color("#de8075"),2.5,true)
func rail_polygon(rect,cut)->PackedVector2Array:
 var p=rect.position;var e=rect.end
 return PackedVector2Array([p+Vector2(cut,0),Vector2(e.x-cut,p.y),Vector2(e.x,p.y+cut),e-Vector2(0,cut),e-Vector2(cut,0),Vector2(p.x+cut,e.y),Vector2(p.x,e.y-cut),p+Vector2(0,cut)])
func draw_command_rail(rect:Rect2):
 draw_colored_polygon(rail_polygon(Rect2(rect.position+Vector2(0,3),rect.size),11),Color(0,0,0,.5))
 var shape=rail_polygon(rect,11);draw_colored_polygon(shape,Color("0d1419"))
 shape.append(shape[0]);draw_polyline(shape,GOLD.darkened(.25),2,true)
 var inner=rail_polygon(rect.grow(-3),8);inner.append(inner[0]);draw_polyline(inner,Color("89642a"),1,true)
func draw_swords(center):
 for direction in [Vector2(1,1),Vector2(-1,1)]:
  draw_line(center-direction*9,center+direction*9,WHITE,2.5,true)
  var hilt=center+direction*6;var side=direction.orthogonal()*3
  draw_line(hilt-side,hilt+side,GOLD,2,true)
func draw_sticks():
 var c=game.controls
 for right in [false]:
  var origin=get_global_transform().affine_inverse()*(c.right_origin if right else c.left_origin)
  var value=c.aiming if right else c.movement
  draw_circle(origin,55,Color(.025,.04,.05,.22));draw_arc(origin,55,0,TAU,64,Color(.85,.88,.83,.33),1.5,true)
  if right:
   draw_arc(origin+value*30,15,0,TAU,32,Color(1,1,1,.65),2,true)
   for direction in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:draw_line(origin+value*30+direction*10,origin+value*30+direction*22,Color(1,1,1,.65),2,true)
  else:
   draw_circle(origin+value*34,22,Color(.8,.85,.82,.22));draw_arc(origin+value*34,22,0,TAU,32,Color(.9,.9,.85,.3),1.5,true)
   for direction in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
    var tip=origin+direction*43;var side=direction.orthogonal()*4
    draw_colored_polygon(PackedVector2Array([tip,tip-direction*7+side,tip-direction*7-side]),Color(.9,.9,.85,.35))
func _refresh_map_roads(center:Vector2,topology:Dictionary)->void:
 var first:=Vector2i(((center-Vector2.ONE*MAP_ROAD_RADIUS)/800.0).floor())
 var last:=Vector2i(((center+Vector2.ONE*MAP_ROAD_RADIUS)/800.0).floor())
 var window:=Rect2i(first,last-first+Vector2i.ONE)
 # Logistics replaces the immutable topology on generation/restore. The exact
 # radius test still uses today's position, even when the candidate window stays put.
 if window!=_map_road_window or not is_same(topology,_map_topology):
  _map_road_window=window;_map_topology=topology;_map_road_rows.clear()
  for y in range(first.y,last.y+1):
   for x in range(first.x,last.x+1):
    for id in topology.cells.get(Vector2i(x,y),[]):
     var point:Vector2=topology.points[id]
     var edges:Array=[]
     for other in topology.links[id]:
      if int(other)<=int(id):continue
      var finish:Vector2=topology.points[other]
      edges.append([point,finish,Rect2(point,Vector2.ZERO).expand(finish)])
     if not edges.is_empty():_map_road_rows.append([point,edges])
 for row:Array in _map_road_rows:
  if center.distance_squared_to(row[0])<=MAP_ROAD_RADIUS*MAP_ROAD_RADIUS:map_roads.append_array(row[1])

func refresh_map():
 map_points.clear();map_buildings.clear();map_roads.clear()
 var s=game.strategy.state
 var center:Vector2=game.player.position
 var cell:=Vector2i(center/800)
 var count:int=game.level.model.chunk_count
 # Keep building rectangles live; only the read-only road graph is cached.
 for y in range(maxi(0,cell.y-2),mini(count,cell.y+3)):
  for x in range(maxi(0,cell.x-2),mini(count,cell.x+3)):
   for b in game.level.model.chunks[Vector2i(x,y)].buildings:map_buildings.append(b.rect)
 _refresh_map_roads(center,s.logistics.roads)
 if not game.level.home_site.is_empty():append_marker(center,game.level.home_site.door,MAP_HOME,"home")
 for t in s.territories.values():
  if t.id!="frontier":append_marker(center,t.base.terminal,GOLD,"hq")
  var color:Color=RED if s.hostile("player",t.owner) else MAP_FRIEND
  for r in t.militia:append_marker(center,r.get("position",t.control),color,"npc")
 for o in s.operations.values():
  if o.status in ["Traveling","Assaulting","Garrison"]:
   var color:Color=RED if s.hostile("player",o.faction) else MAP_FRIEND
   for r in o.soldiers:
    if not r.get("aboard",false):append_marker(center,r.get("position",o.position),color,"npc")
 for a in game.combatants:
  if is_instance_valid(a) and not a.dead and _map_marker_visible(center,a.position):
   var hostile:bool=s.hostile("player",a.faction) or s.security.hostile_faction(a.faction)
   map_points.append([a.position,RED if hostile else MAP_FRIEND,"npc"])
 var investigation=game.level.model.investigation
 for id in investigation.nearby_living_people(center,MAP_MARKER_RADIUS):
  map_points.append([investigation.people[id].position,MAP_CIVILIAN,"civilian"])
 var job:String=incoming.get("id","")
 for v in s.fleet.vehicles.values():
  if v.status!="Destroyed" and _map_marker_visible(center,v.position):
   map_points.append([v.position,GOLD if v.task==job and not incoming.is_empty() else s.COLORS[v.faction],"truck"])
 append_marker(center,s.custody_position(),GOLD,"target")

static func _map_marker_visible(center:Vector2,position:Vector2)->bool:
 return position.distance_squared_to(center)<MAP_MARKER_RADIUS*MAP_MARKER_RADIUS

func append_marker(center:Vector2,position:Vector2,color:Color,kind:String):
 # Keep a margin for motion between 5 Hz minimap snapshots.
 if _map_marker_visible(center,position):map_points.append([position,color,kind])

func map_pos(world_position)->Vector2:return map_center+(Vector2(world_position)-game.player.position)*.065
func clipped_line(a,b,color,width):
 # Clip both ends to the minimap circle analytically (no viewport or extra camera).
 var center=map_center;var delta=b-a;var offset=a-center;var aa=delta.length_squared()
 if aa<.0001:return
 var bb=2*offset.dot(delta);var cc=offset.length_squared()-65*65;var disc=bb*bb-4*aa*cc
 if disc<0:return
 var lo=maxf(0,(-bb-sqrt(disc))/(2*aa));var hi=minf(1,(-bb+sqrt(disc))/(2*aa))
 if lo<=hi:draw_line(a+delta*lo,a+delta*hi,color,width,true)
func draw_minimap():
 var timings=game.perf_timings
 var started=Time.get_ticks_usec() if timings else 0
 _minimap_step()
 if timings:timings.record("minimap",started)

func _minimap_step():
 var center=map_center
 draw_circle(center+Vector2(0,3),72,Color(0,0,0,.4));draw_circle(center,69,Color("101a20"))
 var world_center:Vector2=game.player.position
 var area=Rect2(world_center-Vector2.ONE*1000.0,Vector2.ONE*2000.0)
 for road in map_roads:
  if area.intersects(road[2],true):clipped_line(map_pos(road[0]),map_pos(road[1]),Color("4d5146"),4)
 for rect in map_buildings:
  var r=Rect2(map_pos(rect.position),rect.size*.065)
  if r.get_center().distance_to(center)>65+r.size.length()/2:continue
  var farthest=(r.get_center()-center).abs()+r.size*.5
  if farthest.length_squared()<=64.0*64.0:
   draw_rect(r,Color("3b4649"))
   continue
  var poly=PackedVector2Array([r.position,Vector2(r.end.x,r.position.y),r.end,Vector2(r.position.x,r.end.y)])
  var clipped=Geometry2D.intersect_polygons(poly,map_circle)
  for shape in clipped:
   if Geometry2D.triangulate_polygon(shape).size()>0:draw_colored_polygon(shape,Color("3b4649"))
 for marker in map_points:
  if world_center.distance_squared_to(marker[0])>(61.0/.065)*(61.0/.065):continue
  var p=map_pos(marker[0]);var kind=marker[2];var color=marker[1]
  if kind=="home":
   preload("res://scripts/strategy/atlas_symbols.gd").draw_mark(self,"home",p)
  elif kind=="hq":
   draw_rect(Rect2(p-Vector2(3,2),Vector2(6,6)),color,false,1.5);draw_line(p+Vector2(-5,-2),p+Vector2(0,-6),color,1.5,true);draw_line(p+Vector2(0,-6),p+Vector2(5,-2),color,1.5,true)
  elif kind=="truck":draw_rect(Rect2(p-Vector2(4,2),Vector2(8,4)),color)
  elif kind=="target":draw_arc(p,4,0,TAU,12,color,1.5,true)
  else:draw_circle(p,2.5 if kind=="npc" else 1.5,color)
 var direction=game.player.aim.normalized();var side=direction.orthogonal()
 var arrow=PackedVector2Array([center+direction*10,center-direction*7+side*6,center-direction*3,center-direction*7-side*6])
 draw_colored_polygon(arrow,BLUE);draw_polyline(PackedVector2Array([arrow[0],arrow[1],arrow[2],arrow[3],arrow[0]]),Color("08131c"),1.5,true)
 draw_arc(center,69,0,TAU,96,GOLD,1.6,true);draw_arc(center,66,0,TAU,96,Color("62604d"),1,true)
 draw_string(ThemeDB.fallback_font,center+Vector2(-5,-62),"N",HORIZONTAL_ALIGNMENT_LEFT,-1,12,WHITE)

var fingers:Dictionary={}
var swallowed:Dictionary={}
func cancel_gestures()->void:
 # Clear captured identity and keep swallowing the release of a cancelled
 # gesture (including the OS generating one after a modal transition).
 for index in fingers:
  var button:Button=fingers[index].control
  if is_instance_valid(button):button.set_pressed_no_signal(false)
  swallowed[index]=true
 fingers.clear()
 mouse_offer=""
 if not mouse_context.is_empty():
  var button:Button=mouse_context.control
  if is_instance_valid(button):button.set_pressed_no_signal(false)
  swallow_mouse=true
 mouse_context={}

func guard_touch(event:InputEventScreenTouch)->bool:
 if not event.pressed:return swallowed.erase(event.index)
 if not mouse_context.is_empty() or not fingers.is_empty() and not fingers.has(event.index):cancel_gestures()
 swallowed.erase(event.index)
 return false

func _capture_context(button:Button)->Dictionary:
 if button!=interact and button!=building_button:return {}
 var room=game.indoor_field_room()
 if is_instance_valid(room) and room.has_method("person_nearby"):
  var row:Dictionary=room.person_nearby()
  if not row.is_empty() and (button==building_button or button.text=="E · "+str(row.title)):
   return {"room":weakref(room),"id":str(row.resident)}
 elif game.mode=="playing" and button==interact and button.text=="E · ГОВОРИТЬ":
  var npc=game.nearby_npc()
  # No target in range during press must never turn into a different one.
  return {"npc":weakref(npc)} if is_instance_valid(npc) else {"lost":true}
 return {}

func _run_context(button:Button,target:Dictionary)->void:
 if target.is_empty():
  button.get_meta("hud_action").call()
  return
 var success:=false
 if target.has("npc"):
  var npc:Node2D=target.npc.get_ref()
  success=game.talk_to(npc) if is_instance_valid(npc) else false
 elif target.has("room"):
  var room:Node=target.room.get_ref()
  if is_instance_valid(room) and game.indoor_field_room()==room and room.can_talk_to(target.id):
   game._building_conversation(target.id)
   success=true
 if not success:note_left=1.8

func _capture_press(button:Button)->Dictionary:
 var row:Dictionary={"control":button,"rect":button.get_global_rect(),"caption":button.text,"mode":game.mode,"offer":transit_offer,"target":_capture_context(button)}
 if button==game.work_board.badge:row.work=game.work_board.gesture_token()
 return row

func _release_press(row:Dictionary,at:Vector2,cancelled:=false)->void:
 var button:Button=row.control
 if not is_instance_valid(button):return
 button.set_pressed_no_signal(false)
 if cancelled or not visible or game.mode!=row.mode or not row.rect.has_point(at) or row.rect!=button.get_global_rect():return
 if row.has("work"):
  if not button.is_visible_in_tree() or button.disabled or row.work.is_empty() or row.work!=game.work_board.gesture_token():return
 elif row.target.is_empty() and (not button.is_visible_in_tree() or button.disabled or button.text!=row.caption):return
 if button==transit_button:
  if row.offer==transit_offer:game.open_transit(row.offer)
 else:_run_context(button,row.target)

func handle_context_mouse(e:InputEventMouseButton)->bool:
 if e.pressed:
  swallow_mouse=false
  if not visible:return false
  for button:Button in [building_button,game.work_board.badge]:
   if is_instance_valid(button) and button.is_visible_in_tree() and not button.disabled and button.get_global_rect().has_point(e.position):
    cancel_gestures()
    mouse_context=_capture_press(button)
    button.set_pressed_no_signal(true)
    return true
  return false
 if swallow_mouse:
  swallow_mouse=false
  return true
 if mouse_context.is_empty():return false
 var row:=mouse_context
 mouse_context={}
 _release_press(row,e.position,e.canceled)
 return true

func _secondary_action()->void:
 var room=game.indoor_field_room()
 if is_instance_valid(room) and room.has_method("person_nearby"):
  var row:Dictionary=room.person_nearby()
  if not row.is_empty():game._building_conversation(str(row.resident))
 else:game.enter_building()

func _transit_clicked()->void:
 if not mouse_offer.is_empty() and mouse_offer==transit_offer:game.open_transit(mouse_offer)
 mouse_offer=""

# Process native touch using the real button rect, including safe area scaling.
# Do not rely on the Android mouse-emulation setting or let a lower panel
# steal the release. A drag off the control cancels rather than firing.
func handle_touch(event:InputEventScreenTouch)->bool:
 var idx:=event.index
 if not event.pressed:
  if not fingers.has(idx):return false
  var row:Dictionary=fingers[idx]
  fingers.erase(idx)
  _release_press(row,event.position,event.canceled)
  return true
 fingers.erase(idx)
 if event.canceled:return false
 if dodge_at(event.position):
  game.request_dodge();return true
 for button:Button in buttons:
  if button==interact:continue
  if button.is_visible_in_tree() and not button.disabled and button.get_global_rect().has_point(event.position):
   fingers[idx]=_capture_press(button)
   button.set_pressed_no_signal(true)
   return true
 return false
