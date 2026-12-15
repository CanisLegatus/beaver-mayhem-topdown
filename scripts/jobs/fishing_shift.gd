extends RefCounted
const CONDITIONS:=["Тихая вода","Порывистый ветер","Вода после дождя"]
const BAIT:=["Хлеб","Блесна","Червь"]
const DEPTH:=["Отмель 0,7 м","Средняя 1,5 м","Дно 2,8 м"]
const FISH:=["Плотва","Окунь","Лещ"]
const CATCH:=["плотву","окуня","леща"]
const HABITS:=["Мелкая дрожь и короткие рывки","Серия резких бросков","Тяжёлые, долгие потяжки"]
const GOLD:=Color("f1c478")
const PAPER:=Color("faefd0")
const JADE:=Color("81debb")
const RED:=Color("ff9070")
const WATER:=Color("3c9695")

static func create(s:Dictionary)->void:
 var level:=posmod(int(s.n),3)
 s.merge({"fish_format":1,"fish":0,"phase":"idle","time":0.0,"clock":0.0,"cast":0,"species":0,"level":level,  "bait":-1,"depth":-1,"strain":0.,"distance":0.,"fight":"neutral","force":0.,"risk":0.,"fatigue":0.,  "slack":0.,"beat":-1,"alarm":0,"profile":1.0,"window":1.8,"bite_at":0.,"sway":0.,"lures":[],"weight":0.0,  "event":"","event_no":0,"note":""},true)
 _order(s)

static func _order(s:Dictionary)->void:
 s.species=posmod(int(s.n)+int(s.fish),3)
 s.note="Заказ на "+CATCH[s.species]+". Подбери снасть по карточке. Дрожь — пробует, нырок — подсекай."

static func depth_for(species:int,level:int)->int:
 if level==1 and species==0:return 1
 if level==2 and species==1:return 2
 return species

static func bite_event(s:Dictionary,name:String)->void:
 s.event=name;s.event_no+=1

static func tick(s:Dictionary,dt:float)->void:
 if not s.has("fish_format") or s.done:return
 dt=clampf(dt,0.,.1);s.clock+=dt;s.time+=dt
 if s.phase=="idle":return
 if s.phase=="wait":
  var r:float=s.bite_at
  var nibble:=int(s.beat)
  if s.time>=r-.95 and nibble<0:
   bite_event(s,"nibble")
   s.beat=0
   s.note="Поплавок дрожит. Рыба пробует наживку. Не подсекай."
  elif s.time>=r-.40 and nibble==0:
   bite_event(s,"nibble")
   s.beat=1
  if s.time>=r:
   if s.qualify==0:
    s.phase="idle";s.time=0.
    s.note="Только щипки. Поменяй наживку или горизонт; сверяйся с карточкой."
   else:
    s.phase="bite";s.time=0.
    s.note="Поплавок нырнул! Подсекай."
    bite_event(s,"bite")
  return
 if s.phase=="bite":
  if s.time>s.window:_recover(s,"Поклёвку пропустил. Новый заброс.",false)
  return
 # A reversible stress model: fight with the line, not a series of button combos.
 var period:float=[3.35,2.52,4.52][s.species]
 var style:float=[.66,.86,.92][s.species]
 var stage:=fposmod((float(s.time)+float(s.sway))/period,1.)
 var preparing:=stage>=.19 and stage<.36
 var surge:=smoothstep(.33,.45,stage)*(1.-smoothstep(.60,.78,stage))
 if s.species==1:surge*=.74+.26*pow(sin(stage*19.),2.)
 var minutes:float=1.-.41*s.fatigue
 var pull:float=(.22+style*.58*surge+.14*float(preparing))*minutes*s.profile+.08*s.level
 if s.beat!=(2 if surge>.53 else 1 if preparing else 0):
  s.beat=2 if surge>.53 else 1 if preparing else 0
  if s.beat==1:bite_event(s,"warning")
  if s.beat==2:bite_event(s,"run")
 s.force=pull
 var mode:float=.43 if s.fight=="reel" else -.31 if s.fight=="release" else .13
 var desired:=clampf(pull+mode,.0,1.3)
 s.strain=lerpf(float(s.strain),desired,1.-exp(-dt*(5.2 if desired>s.strain else 4.2)))
 s.risk=clampf(float(s.risk)+dt*(2.5 if s.strain>.94 else -1.60),0.,1.4)
 s.slack=clampf(float(s.slack)+dt*(.96 if s.strain<.11 else -1.55),0.,1.3)
 if s.risk>=1.05:
  _recover(s,"Леска лопнула. На рывке держи или стравливай; тяни, пока рыба успокоилась.",true)
  return
 if s.slack>=1.08:
  _recover(s,"Слишком долго провисала леска. Начни новый заброс.",false)
  return
 var gain:=0.0
 if s.fight=="reel":
  gain=2.34*(1.-.73*pull)
 elif s.fight=="release":
  gain=-.76-.34*surge
 else:
  gain=-.10*surge
 s.distance=clampf(float(s.distance)-dt*gain,.75,19.5)
 s.fatigue=clampf(float(s.fatigue)+dt*(.035 if s.strain>.22 else .012),0.,1.)
 var last_alarm:int=s.alarm
 s.alarm=2 if s.strain>=.88 else 1 if s.strain<=.12 else 0
 if last_alarm!=s.alarm and s.alarm==2:bite_event(s,"strain")
 if s.distance>=19.4 or s.time>46.:_recover(s,"Рыба ушла за корягу. Следующий заброс.",false)

static func _recover(s:Dictionary,note:String,snap:bool)->void:
 s.phase="idle";s.time=0.;s.strain=0.;s.distance=0.;s.errors+=1;s.fight="neutral";s.risk=0.;s.slack=0.
 s.note=note
 bite_event(s,"snap" if snap else "miss")

static func turn(s:Dictionary,i:int)->void:
 if s.phase=="idle":
  if i in [6,7,8]:s.depth=i-6;return
  if i in [9,10,11]:s.bait=i-9;return
  if i!=0:return
  if s.depth<0 or s.bait<0:s.note="Сначала выбери глубину и наживку.";return
  s.cast+=1
  var rng:=RandomNumberGenerator.new()
  rng.seed=(int(s.n)+987)*156949+int(s.cast)*193939
  var target:=depth_for(s.species,s.level)
  var depth_ok:bool=s.depth==target
  var bait_ok:bool=s.bait==s.species
  s.qualify=int(depth_ok)+int(bait_ok)
  # Correct habitat with a less tempting lure brings smaller, easier fish;
  # fish striking on the wrong horizon are quicker but catch more sharply.
  s.profile=.84 if depth_ok and not bait_ok else 1.12 if bait_ok and not depth_ok else 1.
  s.sway=rng.randf_range(.04,.31)
  s.window=[2.04,1.68,1.51][s.species]+(.16 if s.level==0 else .0)-(.25 if s.qualify==1 else 0.)
  s.bite_at=rng.randf_range(2.15,3.8)+.22*s.level+(-.74 if bait_ok and not depth_ok else .62 if depth_ok and not bait_ok else 0.)
  s.phase="wait";s.time=0.;s.beat=-1;s.strain=0.;s.note="Жди настоящего нырка; движение ветра и короткие щипки пока игнорируй."
  bite_event(s,"cast")
 elif i==0 and s.phase in ["wait","bite"]:
  s.phase="idle";s.time=0.;s.note="Снасть выбрана обратно. Можно сменить глубину или наживку."
  bite_event(s,"reel")
 elif i==1 and s.phase=="wait":
  _recover(s,"Рановато. Подсекай на длинном нырке, не на дрожи.",false)
 elif i==1 and s.phase=="bite":
  s.phase="hook";s.time=0.;s.strain=.39;s.risk=0.;s.slack=0.;s.beat=-1;s.alarm=0;s.fatigue=0.
  s.distance=([6.7,8.1,9.3][s.species]+.47*s.level)*s.profile
  s.fight="neutral";s.note="Подсёк! На рывке держи или страви; тяни на передышке. У берега подведи в подсак."
  bite_event(s,"hook")
 elif s.phase=="hook":
  if i in [2,3,4]:
   s.fight=["reel","neutral","release"][i-2]
   if i!=3:bite_event(s,"reel" if i==2 else "payout")
  elif i==5:
   if s.distance>1.45 or s.strain<.18 or s.strain>.84:
    s.note="Для подсака: ближе полутора метров и леска в рабочей зоне."
    return
   s.weight+=roundf(([.23,.56,1.07][s.species]+float(s.sway)*.38+.10*float(s.qualify))*s.profile*100.)*.01
   s.lures.append(s.species)
   s.fish+=1;s.phase="idle";s.strain=0.;s.distance=0.;s.time=0.
   s.done=s.fish==3
   bite_event(s,"land")
   if s.done:s.note="Три вида в садке · общий вес %.2f кг. Смена закрыта."%s.weight
   else:
    var caught:String=FISH[s.species]
    _order(s)
    s.note=caught+" в садке. Новый заказ: "+str(FISH[s.species]).to_lower()+". Подбери другую снасть."

static func layout_phase(s:Dictionary)->String:
 return "wait" if s.phase=="bite" else str(s.phase)

static func draw(s:Dictionary,ui)->void:
 ui.content.set_meta("fish_layout_phase",layout_phase(s))
 ui.word(30,81,495,44,"ЗАПРУДА    /    "+str(CONDITIONS[s.level]),18,GOLD)
 ui.word(557,82,365,45,"%d / 3  в садке    ·    %.2f кг"%[s.fish,s.weight],18,JADE)
 if s.phase=="idle":
  ui.word(571,144,332,44,"Сейчас ищем: "+str(FISH[s.species]),20,PAPER)
  ui.word(571,181,332,51,HABITS[s.species],16,JADE)
  ui.word(571,222,332,60,"Рыба кормится: "+str(DEPTH[depth_for(s.species,s.level)]).to_lower()+". Приманка: "+str(BAIT[s.species]).to_lower()+".",17,PAPER)
  ui.word(570,282,360,48,"Мимо глубины: быстрее, но резче. Не та наживка: рыба мельче, ждать дольше.",14,GOLD)
  for i in 3:
   ui.button(30+i*183,329,174,("✓ " if s.depth==i else "")+DEPTH[i],ui.board.action.bind(6+i),true,54)
   ui.button(30+i*183,394,174,("✓ " if s.bait==i else "")+BAIT[i],ui.board.action.bind(9+i),true,54)
  ui.button(570,394,360,"ЗАБРОСИТЬ",ui.board.action.bind(0),s.bait>=0 and s.depth>=0,54)
 elif s.phase in ["wait","bite"]:
  ui.button(30,388,257,"Выбрать снасть",ui.board.action.bind(0),true,60)
  ui.button(654,388,276,"ПОДСЕЧЬ",ui.board.action.bind(1),true,60)
 else:
  for i in 4:
   var label:String=["Подтягивать","Держать","Стравить","Подсак"][i]
   if i<3 and s.fight==["reel","neutral","release"][i]:label="▶ "+label
   ui.button(30+i*232,388,204,label,ui.board.action.bind(2+i),true,62)

static func animate(s:Dictionary,c:Control)->void:
 if not s.has("fish_format"):return
 var cast_area:=Rect2(29,129,526,193 if s.phase=="idle" else 236)
 c.draw_rect(cast_area,Color("153c46"))
 var clock:float=s.clock
 for i in 8:
  var y:=cast_area.position.y+13.+float(i)*24.
  if y>=cast_area.end.y-7.:break
  var wobble:=sin(clock*(1.4+.22*s.level)+float(i)*.67)*18.
  c.draw_line(Vector2(43.+wobble,y),Vector2(489.+wobble,y+.22*float(i)),Color(WATER,.15+.019*i),1.8,true)
 if s.phase=="idle":
  var label:String="У кромки воды" if s.depth<0 else DEPTH[s.depth]
  _word(c,label,Vector2(48,304),17,PAPER)
  return
 var submerge:=0.
 if s.phase=="bite":submerge=13.+7.*sin(minf(float(s.time),.42)*3.2)
 elif s.phase=="wait" and s.beat>=0:submerge=6.*absf(sin(clock*21.))
 var p:=Vector2(308.+sin(clock*1.2)*15.,242.+submerge+sin(clock*2.35)*5.)
 if s.phase=="hook":p=Vector2(111.+clampf(s.distance*34.,0.,380.)+sin(clock*4.3)*s.force*26.,240.+sin(clock*6.)*s.force*32.)
 var start:=Vector2(61.,165.)
 var points:=PackedVector2Array()
 var bend:float=(1.-clampf(s.strain,0.,1.))*25.
 for i in 17:
  var fraction:=float(i)/16.
  points.append(start.lerp(p,fraction)+Vector2(0.,sin(fraction*PI)*bend))
 c.draw_polyline(points,PAPER if s.strain<.83 else RED,3. if s.strain>.81 else 1.8,true)
 c.draw_circle(p,8. if s.phase!="bite" else 4.,GOLD,true)
 for i in 3:
  var wave:=fposmod(clock*(2.4 if s.phase=="bite" else 1.)+float(i)/3.,1.)
  c.draw_arc(p,10.+wave*64.,0,TAU,32,Color(JADE,.51*(1.-wave)),1.6,true)
 if s.phase=="bite":
  _word(c,"НЫРОК!",Vector2(581,190),32,GOLD)
  _word(c,"Подсекай сейчас",Vector2(581,225),20,PAPER)
 elif s.phase=="wait":
  _word(c,"СЛЕДИ ЗА ПОПЛАВКОМ",Vector2(581,191),20,JADE)
  _word(c,"Дрожь ≠ поклёвка",Vector2(581,230),18,PAPER)
 else:
  var mood:="РЫВОК  ·  держи / страви" if s.beat==2 else "Набирает ход…" if s.beat==1 else "Передышка  ·  подтягивай"
  _word(c,mood,Vector2(577,171),20,RED if s.beat==2 else GOLD)
  _word(c,"Натяжение: %d %%"%roundi(s.strain*100.),Vector2(577,215),18,PAPER)
  c.draw_rect(Rect2(577,228,343,17),Color("302f39"))
  c.draw_rect(Rect2(577+343*.18,228,343*(.84-.18),17),Color("368077"))
  c.draw_rect(Rect2(577,228,343*clampf(s.strain,0.,1.),17),Color(JADE if s.strain<.84 else RED,.70))
  c.draw_line(Vector2(577+343*.94,226),Vector2(577+343*.94,249),RED,3.)
  _word(c,"До подсака: %.1f м"%s.distance,Vector2(577,283),19,JADE if s.distance<=1.45 else PAPER)
  var warning:="Не давай провиснуть!" if s.alarm==1 else "УБЕРИ НАТЯЖЕНИЕ" if s.alarm==2 else "Можно подвести в подсак" if s.distance<=1.45 else "Рабочая зона отмечена на шкале"
  _word(c,warning,Vector2(577,328),17,RED if s.alarm>0 else GOLD)

static func _word(c:Control,label:String,p:Vector2,k:int,color:Color)->void:
 c.draw_string(ThemeDB.fallback_font,p,label,HORIZONTAL_ALIGNMENT_LEFT,460,k,color)
