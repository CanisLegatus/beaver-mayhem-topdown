extends Control
# Presentation only: every counter and marker reads existing game authorities.
const GOLD=Color("ffc94e")
const INK=Color("10191f")
const WHITE=Color("f4f1e8")
const MUTED=Color("a8b2b8")
const BLUE=Color("26b9ed")
const RED=Color("f45850")
const NAMES={"beaver":"БОБРЫ","spacex":"SpaceX","redneck":"ЛЕСОРУБЫ","neutral":"ФРОНТИР","player":"ИГРОК"}
var game
var view
var hp:Label
var cash:Label
var progress:Label
var objective:Label
var interact:Button
var location:Label
var province:Label
var left_name:Label
var right_name:Label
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
var heal:Button
var tonic:Button
var map_button:Button
var battle_nodes=[]
var reinforcement_nodes=[]
var icons={}
var portraits={}
var buttons=[]
var height=960.0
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
var panel_regions=[]
func setup(v):
 view=v;game=v.game;mouse_filter=Control.MOUSE_FILTER_IGNORE
 for name in ["beaver","spacex","redneck","portrait","launcher","reinforcement"]:icons[name]=load("res://assets/ui/"+name+".png")
 left_name=word("",Vector2(74,30),16);right_name=word("",Vector2(362,30),13)
 left_score=word("",Vector2(186,43),25);right_score=word("",Vector2(331,43),25)
 battle_title=word("БОЙ ЗА ПРОВИНЦИЮ",Vector2(169,12),12)
 capture_label=word("",Vector2(196,76),12)
 battle_nodes=[left_score,right_score,capture_label]
 portraits.left=picture("beaver",Rect2(10,19,61,61));portraits.right=picture("spacex",Rect2(445,20,55,55))
 var pause=action("Ⅱ",Rect2(499,28,32,38),func():game.show_screen("paused"));pause.tooltip_text="Пауза / Esc"
 picture("portrait",Rect2(10,111,65,65))
 hp=word("",Vector2(81,117),16);cash=word("",Vector2(81,154),16,GOLD)
 status=word("",Vector2(81,177),11,MUTED)
 var plus=action("+",Rect2(187,116,31,31),func():game.inventory.use("heal"));plus.tooltip_text="Использовать аптечку / 1"
 location=word("",Vector2(38,204),19);location.size.x=270;location.clip_text=true
 province=word("",Vector2(38,230),12,MUTED);province.size.x=265;province.clip_text=true
 reinforcement_label=word("ПОДКРЕПЛЕНИЕ",Vector2(347,121),12)
 reinforcement_source=word("",Vector2(307,143),11,MUTED);reinforcement_source.size.x=160;reinforcement_source.clip_text=true
 reinforcement_time=word("",Vector2(472,119),17,GOLD)
 var truck=picture("reinforcement",Rect2(290,115,51,37))
 reinforcement_nodes=[reinforcement_label,reinforcement_source,reinforcement_time,truck]
 map_button=action("",Rect2(386,194,140,140),view.toggle_map);map_button.tooltip_text="Живая карта / M"
 for state in ["normal","hover","pressed","focus"]:map_button.add_theme_stylebox_override(state,StyleBoxEmpty.new())
 map_button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
 var command=action("⚑",Rect2(12,265,42,42),view.strategy_menu);command.tooltip_text="Фракции / F"
 var journal=action("≡",Rect2(62,265,42,42),view.journal);journal.tooltip_text="Журнал расследования / J"
 objective=word("",Vector2(14,319),12,GOLD);objective.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;objective.size=Vector2(275,58)
 interact=action("E · ВЗАИМОДЕЙСТВИЕ",Rect2(309,680,218,44),game.interact);interact.hide()
 heal=action("",Rect2(65,864,55,53),func():game.inventory.use("heal"));heal.tooltip_text="Аптечка / 1"
 tonic=action("",Rect2(128,864,55,53),func():game.inventory.use("speed"));tonic.tooltip_text="Тоник скорости / 2"
 view.art(heal,"res://assets/ui/medkit.png",Vector2(3,2),Vector2(44,42))
 view.art(tonic,"res://assets/ui/tonic.png",Vector2(3,2),Vector2(44,42))
 heal_count=word("",Vector2(0,0),13);remove_child(heal_count);heal.add_child(heal_count);heal_count.position=Vector2(39,33)
 speed_count=word("",Vector2(0,0),13);remove_child(speed_count);tonic.add_child(speed_count);speed_count.position=Vector2(39,33)
 var weapon=action("",Rect2(195,860,170,58),view.inventory_panel,true);weapon.tooltip_text="Оружие и улучшения / I"
 var weapon_art=TextureRect.new();weapon_art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;weapon_art.texture=icons.launcher;weapon_art.position=Vector2(3,-7);weapon_art.size=Vector2(93,66);weapon_art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;weapon_art.mouse_filter=Control.MOUSE_FILTER_IGNORE;weapon.add_child(weapon_art)
 weapon_stats=word("",Vector2.ZERO,11,GOLD);remove_child(weapon_stats);weapon.add_child(weapon_stats);weapon_stats.position=Vector2(93,27)
 var tools=action("",Rect2(377,864,47,53),view.strategy_menu);tools.tooltip_text="Командование / F"
 var bag=action("",Rect2(436,864,47,53),view.inventory_panel);bag.tooltip_text="Инвентарь / I"
 view.art(tools,"res://assets/ui/tools.png",Vector2(4,4),Vector2(39,42))
 view.art(bag,"res://assets/ui/backpack.png",Vector2(4,4),Vector2(39,42))
 progress=word("",Vector2(66,931),11,MUTED)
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
 b.pressed.connect(callback);add_child(b);buttons.append(b);return b
func layout(viewport_size):
 var factor=minf(viewport_size.x/540.0,viewport_size.y/880.0)
 scale=Vector2.ONE*factor;height=viewport_size.y/factor
 position=Vector2((viewport_size.x-540*factor)/2,0);size=Vector2(540,height)
 heal.position.y=height-96;tonic.position.y=height-96
 for b in buttons:
  if b.tooltip_text.begins_with("Оружие"):b.position.y=height-100
  elif b.tooltip_text.begins_with("Командование") or b.tooltip_text.begins_with("Инвентарь"):b.position.y=height-96
 progress.position.y=height-32;interact.position.y=height-250
 if game.controls.left_id<0:game.controls.left_origin=position+Vector2(87,height-175)*factor
 if game.controls.right_id<0:game.controls.right_origin=position+Vector2(453,height-175)*factor
func refresh(dt):
 if not is_instance_valid(game.player) or not is_instance_valid(game.strategy):return
 var s=game.strategy.state;var cell=Vector2i(game.player.position/800);territory=s.territories[s.key(cell)]
 hp.text="HP %d/%d"%[game.player.hp,game.player.max_hp];cash.text="$ %03d"%game.money;status.text="БРОНЯ %d"%game.inventory.armor
 location.text=game.level.model.investigation.district(cell);province.text="Провинция: "+territory.district
 battle={};incoming={};incoming_eta=INF
 faction_left="beaver";faction_right=territory.owner if territory.owner!="beaver" else "spacex"
 for b in s.battles.battles.values():
  if b.zone==territory.id and b.status=="Active":battle=b;break
 if not battle.is_empty():
  var sides=battle.sides.keys();faction_left="beaver" if sides.has("beaver") else sides[0]
  for f in sides:
   if f!=faction_left:faction_right=f;break
 var fighting=not battle.is_empty() or territory.capture>0 or territory.status=="Contested"
 for n in battle_nodes:n.visible=fighting
 if fighting:
  if battle.is_empty():faction_left=territory.claimant if territory.claimant!="" else "beaver";faction_right=territory.owner
  left_score.text=str(battle.get("sides",{}).get(faction_left,{}).get("tickets",s.troop_count(territory.id) if territory.owner==faction_left else 0))
  right_score.text=str(battle.get("sides",{}).get(faction_right,{}).get("tickets",s.troop_count(territory.id) if territory.owner==faction_right else 0))
  capture_label.text="Захват  %d%%"%int(clampf(territory.capture/s.capture_duration,0,1)*100)
 else:faction_right=territory.owner
 left_name.text=NAMES.get(faction_left,faction_left);right_name.text=NAMES.get(faction_right,faction_right)
 portraits.left.texture=icons.get(faction_left,icons.beaver);portraits.right.texture=icons.get(faction_right,icons.beaver)
 portraits.right.visible=faction_right!="neutral"
 battle_title.text="БОЙ ЗА ПРОВИНЦИЮ" if fighting else "ЖИВОЙ МИР  %02d:%02d"%[int(s.time)/60,int(s.time)%60]
 for o in s.operations.values():
  if o.target!=territory.id or o.get("purpose","")!="reinforce" or o.status!="Traveling":continue
  var eta=0.0;var full=0.0;var remaining=0.0;var vehicle_found=false
  for id in o.get("vehicle_ids",[]):
   var v=s.fleet.vehicles.get(id,{})
   if v.is_empty() or v.status=="Destroyed" or v.passengers.is_empty():continue
   vehicle_found=true;var distance=route_distance(v.position,v.route,v.index);var total=route_distance(v.route[0] if not v.route.is_empty() else v.position,v.route,0)
   var seconds=distance/maxf(1,s.fleet.model(v).speed*(.5 if v.hp<s.fleet.model(v).hp*.3 else 1.0))
   if seconds>=eta:eta=seconds;remaining=distance;full=total
  if not vehicle_found:remaining=route_distance(o.position,o.route,o.route_index);full=route_distance(o.route[0] if not o.route.is_empty() else o.position,o.route,0);eta=remaining/(170.0*(.6+.4*o.supply))
  if eta<incoming_eta:incoming=o;incoming_eta=eta;incoming_progress=clampf(1-remaining/maxf(1,full),0,1)
 for n in reinforcement_nodes:n.visible=not incoming.is_empty()
 if not incoming.is_empty():
  reinforcement_source.text="из "+s.territories[incoming.source].district
  reinforcement_time.text="~%d:%02d"%[int(incoming_eta)/60,int(incoming_eta)%60]
 heal_count.text=str(game.inventory.quantity("heal"));speed_count.text=str(game.inventory.quantity("speed"))
 heal.disabled=game.inventory.quantity("heal")==0 or game.player.hp>=game.player.max_hp;tonic.disabled=game.inventory.quantity("speed")==0
 weapon_stats.text="УРОН +%d%%\nТЕМП +%d%%"%[game.damage_level*25,game.rate_level*10]
 progress.text="ИССЛЕДОВАНО %d / 256                         ПОБЕД %d"%[game.level.explored.size(),game.kills]
 objective.text="БЕССМЕРТИЕ\n" if game.immortal else ""
 if game.inventory.boost>0:objective.text+="ТОНИК %.1fс\n"%game.inventory.boost
 if game.inventory.reviving>0:objective.text+="ВОЗРОЖДЕНИЕ %.1fс\n"%game.inventory.reviving
 if game.player.confused_time>0:objective.text+="ПОКАЯНИЕ %.1fс\n"%game.player.confused_time
 if is_instance_valid(game.pursuit) and not game.pursuit.vehicles.is_empty():objective.text+="ПРЕСЛЕДОВАНИЕ · ОСВОБОДИ ДОРОГУ"
 interact.visible=game.mode=="playing" and (game.nearby_npc()!=null or game.nearby_clue()!="" or game.nearby_terminal()!="" or not game.nearby_service().is_empty())
 refresh_clock-=dt
 if refresh_clock<=0:refresh_clock=.2;refresh_map()
 queue_redraw()
func route_distance(origin,route,index)->float:
 var distance=0.0;var previous=Vector2(origin)
 for i in range(index,route.size()):distance+=previous.distance_to(Vector2(route[i]));previous=Vector2(route[i])
 return distance
func blocks(pos)->bool:
 var p=get_global_transform().affine_inverse()*pos
 for b in buttons:
  if b.visible and Rect2(b.position,b.size).has_point(p):return true
 for rect in panel_regions:
  if rect.has_point(p):return true
 return false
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
 panel_regions=[Rect2(10,110,216,86)]
 var fighting=left_score.visible
 plate(Rect2(8,8,485,91));panel_regions.append(Rect2(8,8,485,91))
 if fighting:
  draw_colored_polygon(PackedVector2Array([Vector2(148,13),Vector2(383,13),Vector2(375,31),Vector2(156,31)]),Color("7a232c"))
  draw_colored_polygon(PackedVector2Array([Vector2(146,39),Vector2(264,39),Vector2(264,73),Vector2(146,73),Vector2(132,56)]),Color("126a8c"))
  draw_colored_polygon(PackedVector2Array([Vector2(275,39),Vector2(385,39),Vector2(400,56),Vector2(385,73),Vector2(275,73)]),Color("882831"))
  draw_circle(Vector2(270,55),22,INK);draw_line(Vector2(261,46),Vector2(279,64),WHITE,3,true);draw_line(Vector2(279,46),Vector2(261,64),WHITE,3,true)
  bar(Rect2(204,96,148,6),territory.capture/game.strategy.state.capture_duration,GOLD)
 else:
  draw_line(Vector2(151,58),Vector2(256,58),Color("277d9b"),3,true)
  draw_line(Vector2(284,58),Vector2(389,58),GOLD.darkened(.35),3,true)
  draw_circle(Vector2(270,58),8,GOLD);draw_circle(Vector2(270,58),4,INK)
 plate(Rect2(10,110,216,86));bar(Rect2(81,144,97,9),float(game.player.hp)/maxf(1,game.player.max_hp),Color("83bf39") if game.player.hp>game.player.max_hp*.3 else RED)
 draw_circle(Vector2(22,215),8,GOLD);draw_circle(Vector2(22,215),3,INK);draw_colored_polygon(PackedVector2Array([Vector2(15,219),Vector2(29,219),Vector2(22,232)]),GOLD)
 if not incoming.is_empty():
  plate(Rect2(284,110,246,72),GOLD.darkened(.4));panel_regions.append(Rect2(284,110,246,72))
  draw_line(Vector2(346,168),Vector2(510,168),Color("4b5153"),3)
  draw_line(Vector2(346,168),Vector2(346+164*incoming_progress,168),GOLD,3)
  for i in range(5):draw_circle(Vector2(346+i*41,168),4,GOLD if float(i)/4<=incoming_progress else Color("4b5153"))
 draw_minimap()
 plate(Rect2(55,height-106,438,89),Color("4a4f4b"))
 bar(Rect2(67,height-39,405,3),float(game.level.explored.size())/256,GOLD)
 draw_sticks()
func draw_sticks():
 var c=game.controls
 for right in [false,true]:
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
func refresh_map():
 map_points.clear();map_buildings.clear();map_roads.clear()
 var s=game.strategy.state;var center=game.player.position;var cell=Vector2i(center/800)
 for y in range(maxi(0,cell.y-2),mini(16,cell.y+3)):
  for x in range(maxi(0,cell.x-2),mini(16,cell.x+3)):
   for b in game.level.model.chunks[Vector2i(x,y)].buildings:map_buildings.append(b.rect)
 for id in s.logistics.points:
  var start=s.logistics.points[id]
  if start.distance_to(center)>2200:continue
  for other in s.logistics.links.get(id,[]):
   if int(other)>int(id):map_roads.append([start,s.logistics.points[other]])
 for t in s.territories.values():
  if t.id!="frontier":map_points.append([t.base.terminal,GOLD,"hq"])
  for r in t.militia:map_points.append([r.get("position",t.control),RED if s.hostile("player",t.owner) else Color("7ed9aa"),"npc"])
 for o in s.operations.values():
  if o.status in ["Traveling","Assaulting","Garrison"]:
   for r in o.soldiers:
    if not r.get("aboard",false):map_points.append([r.get("position",o.position),RED if s.hostile("player",o.faction) else Color("7ed9aa"),"npc"])
 for a in game.combatants:
  if is_instance_valid(a) and not a.dead:
   var hostile=s.hostile("player",a.faction) or s.security.hostile_faction(a.faction)
   map_points.append([a.position,RED if hostile else Color("7ed9aa"),"npc"])
 for p in game.level.model.investigation.people.values():
  if p.alive:map_points.append([p.position,Color("adc8d7"),"civilian"])
 for v in s.fleet.vehicles.values():
  if v.status!="Destroyed":map_points.append([v.position,GOLD if v.task==incoming.get("id","") and not incoming.is_empty() else s.COLORS[v.faction],"truck"])
 map_points.append([s.target.position,GOLD,"target"])
func map_pos(world_position)->Vector2:return Vector2(456,264)+(Vector2(world_position)-game.player.position)*.065
func clipped_line(a,b,color,width):
 # Clip both ends to the minimap circle analytically (no viewport or extra camera).
 var center=Vector2(456,264);var delta=b-a;var offset=a-center;var aa=delta.length_squared()
 if aa<.0001:return
 var bb=2*offset.dot(delta);var cc=offset.length_squared()-65*65;var disc=bb*bb-4*aa*cc
 if disc<0:return
 var lo=maxf(0,(-bb-sqrt(disc))/(2*aa));var hi=minf(1,(-bb+sqrt(disc))/(2*aa))
 if lo<=hi:draw_line(a+delta*lo,a+delta*hi,color,width,true)
func draw_minimap():
 var center=Vector2(456,264)
 draw_circle(center+Vector2(0,3),72,Color(0,0,0,.4));draw_circle(center,69,Color("101a20"))
 for road in map_roads:clipped_line(map_pos(road[0]),map_pos(road[1]),Color("4d5146"),4)
 for rect in map_buildings:
  var r=Rect2(map_pos(rect.position),rect.size*.065)
  if r.get_center().distance_to(center)>65+r.size.length()/2:continue
  var poly=PackedVector2Array([r.position,Vector2(r.end.x,r.position.y),r.end,Vector2(r.position.x,r.end.y)])
  var circle=PackedVector2Array()
  for i in range(48):circle.append(center+Vector2.from_angle(i*TAU/48)*65)
  var clipped=Geometry2D.intersect_polygons(poly,circle)
  for shape in clipped:draw_colored_polygon(shape,Color("3b4649"))
 for marker in map_points:
  var p=map_pos(marker[0]);var kind=marker[2];var color=marker[1]
  if p.distance_to(center)>61:continue
  if kind=="hq":
   draw_rect(Rect2(p-Vector2(3,2),Vector2(6,6)),color,false,1.5);draw_line(p+Vector2(-5,-2),p+Vector2(0,-6),color,1.5,true);draw_line(p+Vector2(0,-6),p+Vector2(5,-2),color,1.5,true)
  elif kind=="truck":draw_rect(Rect2(p-Vector2(4,2),Vector2(8,4)),color)
  elif kind=="target":draw_arc(p,4,0,TAU,12,color,1.5,true)
  else:draw_circle(p,2.5 if kind=="npc" else 1.5,color)
 var direction=game.player.aim.normalized();var side=direction.orthogonal()
 var arrow=PackedVector2Array([center+direction*10,center-direction*7+side*6,center-direction*3,center-direction*7-side*6])
 draw_colored_polygon(arrow,BLUE);draw_polyline(PackedVector2Array([arrow[0],arrow[1],arrow[2],arrow[3],arrow[0]]),Color("08131c"),1.5,true)
 draw_arc(center,69,0,TAU,96,GOLD,1.6,true);draw_arc(center,66,0,TAU,96,Color("62604d"),1,true)
 draw_string(ThemeDB.fallback_font,center+Vector2(-5,-62),"N",HORIZONTAL_ALIGNMENT_LEFT,-1,12,WHITE)
