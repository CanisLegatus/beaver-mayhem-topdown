extends RefCounted
## Small shop with one mixing bench, two rack positions, two independently
## heated ovens and a shared cooling shelf. No state refers to a UI node.
const FORMAT:=1
const QUARTER:=.25
const HEAT:=[22,160,195,235]
const RECIPES:=[
 ["Багет", 7,24,176,1680,2],
 ["Слойка",10,17,160,1360,1],
 ["Ржаной",9,36,195,2260,2],
 ["Фокачча",6,22,226,1550,3]
] # title, mixing, proof, preferred °C, bake energy, suggested heat
const COLOR:=[Color("f4c888"),Color("e99b9c"),Color("add3bc"),Color("f1a36f")]
const GOLD:=Color("eec27e")
const PAPER:=Color("f8e6cc")
const MINT:=Color("9adcca")
const INK:=Color("17272b")
const FADE:=Color("adbab6")
const RED:=Color("f69578")
const PALE:=Color("e0bc99")
const WARM_WINDOW:=704 # minimum baked window: > 4 s at normal heat
const HARDEN:=52 # shelf in the proof cabinet, not an instant QTE
const CAP:=8
const MAX_CLOCK:=14400

static func create(seed_value:int)->Dictionary:
 var rand:=RandomNumberGenerator.new()
 rand.seed=seed_value
 var menu:Array=[0,1,2,3]
 # Preserve recipes and counts, not a pre-authored production order.
 for i in range(3,0,-1):
  var j:=rand.randi_range(0,i);var other:int=menu[j];menu[j]=menu[i];menu[i]=other
 var s:={"bakery_format":FORMAT,"n":seed_value,"q":0,"rest":0.0,"done":false,"errors":0,
  "note":"","selected":0,"rack":0,"mixed_until":0,"delivered":0,"on_time":0,"rejected":0,"waste":0,
  "orders":[],"racks":[{},{}],"stock":[[0,0],[0,0],[0,0],[0,0]],
  "ovens":[{"heat":2,"temp":178.0,"tray":{}},{"heat":1,"temp":156.0,"tray":{}}]}
 for i in 4:
  var sku:int=menu[i] if i!=3 or seed_value%3==0 else menu[1+posmod(seed_value,2)]
  var at:int=0 if i==0 else rand.randi_range(8*i,14*i)
  s.orders.append({"sku":sku,"qty":2 if i==0 else 1+rand.randi_range(0,1),"arrive":at,"due":9999,"closed":0,"served":-1})
 # Calibrate deadlines against an achievable serial plan (no discounts,
 # no luck). Preheat during proof and allow actual human headroom.
 var times:=baseline(s)
 for i in s.orders.size():s.orders[i].due=times[i]+18+rand.randi_range(1,12)
 s.note=first_tip(s)
 return s

static func first_tip(s:Dictionary)->String:
 var first:Dictionary=s.orders[0]
 var r:Array=RECIPES[first.sku]
 return "Первый заказ: %s ×%d. «Замес ×2», дождись расстойки, затем печь · %d°C."%[r[0],first.qty,HEAT[r[5]]]

static func baseline(s:Dictionary)->Array[int]:
 # A conservative plan, deliberately leaves benefits from overlapping
 # batches up to the player. Called only once at shift start.
 var out:Array[int]=[]
 var sim:=s.duplicate(true)
 for i in sim.orders.size():
  var order:Dictionary=sim.orders[i]
  var r:Array=RECIPES[order.sku]
  while sim.q<order.arrive:_quarter(sim)
  sim.selected=i;sim.rack=0
  turn(sim,3+order.qty);turn(sim,19+r[5])
  for n in r[1]+r[2]+2:_quarter(sim)
  turn(sim,24)
  for n in 180:
   if not sim.ovens[0].tray.is_empty() and sim.ovens[0].tray.energy>=r[4]+55:break
   _quarter(sim)
  turn(sim,25);turn(sim,9)
  out.append(sim.q)
  for n in 4:_quarter(sim)
 return out

static func shelf(s:Dictionary)->int:
 var n:=0
 for stock in s.stock:n+=stock[0]+stock[1]
 return n

static func open_count(s:Dictionary)->int:
 var n:=0
 for row in s.orders:
  if row.closed==0:n+=1
 return n

static func _quarter(s:Dictionary)->void:
 s.q=mini(s.q+1,MAX_CLOCK)
 for i in 2:
  var o:Dictionary=s.ovens[i]
  var goal:int=HEAT[o.heat]
  var heat_speed:=9 if i==0 else 5
  o.temp=move_toward(float(o.temp),float(goal),float(heat_speed if o.temp<goal else (6 if i==0 else 3)))
  var b:Dictionary=o.tray
  if b.is_empty() or b.burnt:continue
  var r:Array=RECIPES[b.sku]
  var threshold:int=r[4]
  b.energy+=maxi(0,int(o.temp)-106)
  b.damage+=maxi(0,int(o.temp)-int(r[3])-17)
  if b.energy>=threshold+WARM_WINDOW+420 or b.damage>=990:
   b.burnt=true
   s.note="%s подгорел в печи %s. Выгрузи в утиль и переделай или обслужи другой заказ."%[r[0],["А","Б"][i]]

static func tick(s:Dictionary,dt:float)->void:
 if not s.done and s.q<MAX_CLOCK:
  s.rest+=clampf(dt,0.,.1)
  if s.rest>=QUARTER:
   s.rest-=QUARTER
   _quarter(s)

static func _make(s:Dictionary,qty:int)->void:
 var r:Dictionary=s.orders[s.selected]
 if r.closed!=0 or s.q<r.arrive:s.note="Сначала выбери открытый заказ.";return
 if s.q<s.mixed_until:s.note="Замес ещё на столе. Печь можно настроить заранее.";return
 if not s.racks[s.rack].is_empty():s.note="Место занято. Выбери другую полку или освободи эту.";return
 var recipe:Array=RECIPES[r.sku]
 s.mixed_until=s.q+int(recipe[1])
 s.racks[s.rack]={"sku":r.sku,"qty":qty,"proof_from":s.mixed_until,"energy":0,"damage":0,"burnt":false}
 s.note="%s ×%d: замес, затем расстойка. За это время успеешь настроить печь."%[recipe[0],qty]

static func tray_state(b:Dictionary,q:int)->int:
 if b.is_empty():return -1
 var r:Array=RECIPES[b.sku]
 if b.burnt:return 4
 var age:int=q-b.proof_from
 if age>=int(r[2])+2*HARDEN:return 4
 if age>=int(r[2])+HARDEN:return 3
 if age>=int(r[2]):return 2
 return 1 if age>=0 else 0

static func _take(s:Dictionary,oven:Dictionary)->void:
 var b:Dictionary=oven.tray
 if b.is_empty():s.note="В этой печи пока нет выпечки.";return
 var r:Array=RECIPES[b.sku]
 if b.burnt:
  s.waste+=b.qty;s.errors+=1;oven.tray={}
  s.note="Печь свободна. Горелая партия ушла в утиль, вычет $%d."%b.qty;return
 if b.energy<int(r[4]):
  s.note="Середина ещё сырая. Противень остаётся в печи; штрафа нет.";return
 if shelf(s)+b.qty>CAP:s.note="На полке нет места. Выдай готовый заказ или очисти выбранный сорт.";return
 var quality:=1 if b.energy>=int(r[4])+WARM_WINDOW or b.damage>540 else 0
 s.stock[b.sku][quality]+=b.qty
 oven.tray={}
 s.note="%s ×%d на полке. %s"%[r[0],b.qty,"Можно продать с уценкой." if quality else "Хрустящая корочка. Выбери подходящий заказ."]

static func _serve(s:Dictionary,mode:int)->void:
 var row:Dictionary=s.orders[s.selected]
 if row.closed!=0:s.note="Этот заказ уже закрыт.";return
 if s.q<row.arrive:s.note="Клиент ещё в пути. Следи за очередью.";return
 var r:Array=RECIPES[row.sku]
 var stock:Array=s.stock[row.sku]
 if mode==11:
  row.closed=3;row.served=s.q
  s.rejected+=1;s.errors+=3
  s.note="Заказ снят. За него не заплатят."
  return
 var use_second:=mini(row.qty,stock[1]) if mode==10 else 0
 if stock[0]+use_second<row.qty or (mode==10 and use_second==0):
  s.note="На полке нет подходящей партии для выдачи. Готовую выпечку сначала вынь из печи.";return
 stock[1]-=use_second;stock[0]-=row.qty-use_second
 row.closed=2 if mode==10 else 1
 row.served=s.q;s.delivered+=1
 var late:bool=s.q>int(row.due)
 if not late:s.on_time+=1
 s.errors+=int(late)*2+int(mode==10)
 s.note="%s ×%d выдан%s%s."%[r[0],row.qty,"о с опозданием" if late else "о вовремя"," · уценка" if mode==10 else ""]

static func turn(s:Dictionary,i:int)->void:
 if s.done or i<0:return
 if i<4:s.selected=i;return
 if i in [4,5]:_make(s,i-3);return
 if i in [6,7]:s.rack=i-6;return
 if i==8:
  var tray:Dictionary=s.racks[s.rack]
  if tray.is_empty():return
  s.waste+=tray.qty;s.errors+=1;s.racks[s.rack]={};s.note="Противень освобождён. Замес на столе заканчивается своим ходом.";return
 if i in [9,10,11]:_serve(s,i);return
 if i==12:
  if open_count(s)>0:
   s.note="Выдай или сними все четыре заказа, затем сдавай смену.";return
  s.done=true
  s.note="Выдано %d / 4 · вовремя %d · снято %d · списано изделий %d."%[s.delivered,s.on_time,s.rejected,s.waste]
  return
 if i==13:
  var sku:int=s.orders[s.selected].sku
  var stock:Array=s.stock[sku]
  var total:int=stock[0]+stock[1]
  if total>0:
   s.waste+=total;s.errors+=1;s.stock[sku]=[0,0];s.note="Полка освобождена: списан выбранный сорт."
  return
 var oven:=int((i-20)/8)
 var action:=i-20-oven*8
 if i<20 or oven<0 or oven>=2:return
 var o:Dictionary=s.ovens[oven]
 if action in [0,1,2,3]:
  o.heat=[1,2,3,0][action];return
 if action==5:_take(s,o);return
 if action!=4:return
 if not o.tray.is_empty():s.note="Печь занята. Сначала выгрузи этот противень.";return
 var b:Dictionary=s.racks[s.rack]
 var status:=tray_state(b,s.q)
 if status<2:s.note="Выбери противень с готовой расстойкой. Сырой не загружаем.";return
 if status==4:s.note="Тесто опало. Освободи полку и замеси новую партию.";return
 if status==3:b.damage+=570
 o.tray=b;s.racks[s.rack]={}
 s.note="%s в печи %s. Следи за жаром и объёмом работы, Заглядывай в окно, пока обслуживаешь другие заказы."%[RECIPES[b.sku][0],["А","Б"][oven]]

static func _whole(x:Variant,lo:int,hi:int)->bool:
 return x is int and x>=lo and x<=hi

static func _valid_batch(v:Variant,rack:bool)->bool:
 if not v is Dictionary:return false
 if v.is_empty():return true
 if not v.has_all(["sku","qty","proof_from","energy","damage","burnt"]):return false
 return _whole(v.sku,0,3) and _whole(v.qty,1,2) and _whole(v.proof_from,0,MAX_CLOCK+15) and _whole(v.energy,0,4000) and _whole(v.damage,0,1200) and v.burnt is bool and (not rack or v.energy==0 and v.damage==0 and not v.burnt)

static func valid(s:Variant)->bool:
 if not s is Dictionary or not s.get("bakery_format") is int or s.bakery_format!=FORMAT or not s.get("done") is bool or s.done or not s.get("n") is int or not s.get("note") is String:return false
 for field in ["q","mixed_until","errors","waste"]:
  if not _whole(s.get(field),0,MAX_CLOCK+15):return false
 for field in ["selected","delivered","on_time","rejected"]:
  if not _whole(s.get(field),0,3 if field=="selected" else 4):return false
 if not _whole(s.get("rack"),0,1) or not s.get("rest") is float or not is_finite(s.rest) or s.rest<0. or s.rest>=QUARTER:return false
 for field in ["orders","racks","stock","ovens"]:
  if not s.get(field) is Array or s[field].size()!=(2 if field in ["racks","ovens"] else 4):return false
 for v in s.racks:
  if not _valid_batch(v,true):return false
 for o in s.ovens:
  if not o is Dictionary or not _whole(o.get("heat"),0,3) or not o.get("temp") is float or not is_finite(o.temp) or o.temp<22 or o.temp>235 or not _valid_batch(o.get("tray"),false):return false
 for item in s.stock:
  if not item is Array or item.size()!=2 or not _whole(item[0],0,CAP) or not _whole(item[1],0,CAP):return false
 var sold:=0;var refused:=0;var timed:=0
 for o in s.orders:
  if not o is Dictionary or not _whole(o.get("sku"),0,3) or not _whole(o.get("qty"),1,2) or not _whole(o.get("arrive"),0,100) or not _whole(o.get("due"),int(o.arrive),1000) or not _whole(o.get("closed"),0,3) or not _whole(o.get("served"),-1,s.q):return false
  if (o.closed==0)!=(o.served==-1) or o.closed>0 and o.served<o.arrive:return false
  if o.closed in [1,2]:
   sold+=1;timed+=int(o.served<=o.due)
  if o.closed==3:refused+=1
 return shelf(s)<=CAP and sold==s.delivered and refused==s.rejected and timed==s.on_time

static func _cmd(ui,x:int,y:int,w:int,name:String,i:int)->void:
 ui.button(x,y,w,name,ui.board.action.bind(i),true,49)
static func draw(s:Dictionary,ui)->void:
 # All live readouts are Canvas draws. Buttons are recreated only after an
 # actual command by the ordinary shift host, never on a temperature tick.
 ui.word(24,78,276,36,"ЗАКАЗЫ",18,GOLD)
 ui.word(321,78,277,36,"ЗАМЕС И РАССТОЙКА",18,GOLD)
 ui.word(662,78,270,36,"ПЕЧИ  /  ТЕМПЕРАТУРА",18,GOLD)
 for j in 4:
  var o:Dictionary=s.orders[j]
  _cmd(ui,24,121+61*j,212,"%s ×%d"%[RECIPES[o.sku][0],o.qty],j)
 _cmd(ui,24,369,106,"Выдать",9)
 _cmd(ui,139,369,120,"Уценка",10)
 _cmd(ui,24,421,106,"Снять",11)
 _cmd(ui,139,421,120,"Сдать смену",12)
 _cmd(ui,315,124,145,"Замес ×1",4)
 _cmd(ui,467,124,145,"Замес ×2",5)
 _cmd(ui,315,212,62,"А",6)
 _cmd(ui,315,272,62,"Б",7)
 _cmd(ui,315,327,145,"Списать тесто",8)
 _cmd(ui,469,327,143,"Списать сорт",13)
 for j in 2:
  var y:=139+153*j
  for k in 4:_cmd(ui,635+75*k,y,70,["160°","195°","235°","Выкл."][k],20+8*j+k)
  _cmd(ui,636,y+55,144,"Загрузить",24+8*j)
  _cmd(ui,787,y+55,144,"Выгрузить",25+8*j)

static func _line(c:Control,x:float,y:float,value:String,ink:Color=PAPER,size:=16)->void:
 c.draw_string(ThemeDB.fallback_font,Vector2(x,y),value,HORIZONTAL_ALIGNMENT_LEFT,-1.,size,ink)
static func _progress(c:Control,x:float,y:float,w:float,p:float,ink:Color)->void:
 c.draw_rect(Rect2(x,y,w,4),Color("2d4445"))
 c.draw_rect(Rect2(x,y,w*clampf(p,0.,1.),4),ink)

static func animate(s:Dictionary,c:Control)->void:
 c.draw_rect(Rect2(15,77,298,388),Color("172e34"))
 c.draw_rect(Rect2(310,77,307,388),Color("243c3b"))
 c.draw_rect(Rect2(626,77,317,388),Color("28312f"))
 _line(c,321,117,"Выдано %d/4   •   Вовремя %d"%[s.delivered,s.on_time],FADE,14)
 for j in 4:
  var row:Dictionary=s.orders[j]
  var y:=125.+61.*j
  var time_left:=ceili(float(row.due-s.q)*QUARTER)
  var state:="в пути %d с"%ceili(float(row.arrive-s.q)*QUARTER) if s.q<row.arrive else "%d с"%time_left if time_left>=0 else "+%d с"%(-time_left)
  if row.closed>0:state=["","выдан","уценка","снят"][row.closed]
  _line(c,244,y+26.,state,RED if row.closed==0 and time_left<5 else MINT,13)
  if s.selected==j:c.draw_rect(Rect2(18,y-4.,4,50),COLOR[row.sku])
 for j in 2:
  var slot:Dictionary=s.racks[j]
  var y:=225.+60.*j
  var status:=tray_state(slot,s.q)
  if s.rack==j:c.draw_rect(Rect2(308,y-13.,4,48),GOLD)
  if status<0:_line(c,384,y+14.,"Свободный противень",FADE,14);continue
  var r:Array=RECIPES[slot.sku]
  var waits:int=maxi(0,slot.proof_from+int(r[2])-int(s.q))
  _line(c,385,y,"%s ×%d"%[r[0],slot.qty],COLOR[slot.sku])
  var state:String=["Замес", "Расстойка · %.1f с"%(waits*QUARTER), "К печи", "Тесто перестояло", "Опало · в утиль"][status]
  _line(c,385,y+20.,state,MINT if status==2 else RED if status>=3 else FADE,14)
  _progress(c,385,y+30.,223.,1.-float(waits)/float(r[2]),COLOR[slot.sku] if status<3 else RED)
 var stock:Array=s.stock[s.orders[s.selected].sku]
 _line(c,316,401.,"Полка %d/%d · %s"%[shelf(s),CAP,RECIPES[s.orders[s.selected].sku][0]],GOLD,16)
 _line(c,317,429.,"Готово: %d    Уценка: %d"%[stock[0],stock[1]],MINT,16)
 for j in 2:
  var oven:Dictionary=s.ovens[j]
  var y:=126.+153.*j
  var ember:=clampf((float(oven.temp)-25.)/215.,0.,1.)
  c.draw_rect(Rect2(633,y-20.,300.,139.),Color("3a3030").lerp(Color("76482f"),ember*.55))
  c.draw_rect(Rect2(633,y-20.,3.,139.),Color("30605c").lerp(Color("f6ae66"),ember))
  _line(c,635,y,["А · Быстрая","Б · Каменная"][j]+"  %d° → %d°"%[roundi(oven.temp),HEAT[oven.heat]],GOLD,17)
  var item:Dictionary=oven.tray
  if item.is_empty():_line(c,635,y+139.,"Свободна",FADE,14);continue
  var r:Array=RECIPES[item.sku]
  var optimal:int=r[4]
  var label:="Горелое" if item.burnt else "Уценка" if item.energy>=optimal+WARM_WINDOW or item.damage>540 else "Готово" if item.energy>=optimal else "Выпекается"
  var tone:Color=RED if label in ["Горелое","Уценка"] else MINT if label=="Готово" else COLOR[item.sku]
  _line(c,635,y+134.,"%s · %s"%[r[0],label],tone,15)
  _progress(c,635,y+142.,293.,float(item.energy)/float(optimal+WARM_WINDOW+420),tone)

static func pay(s:Dictionary)->int:
 var cash:=0
 for i in s.orders.size():
  var row:Dictionary=s.orders[i]
  if row.closed not in [1,2]:continue
  cash+=14-int(i==0)
  cash-=4*int(row.served>row.due)+2*int(row.closed==2)
 return clampi(cash-s.waste,0,55)

static func summary(s:Dictionary)->String:
 var markdown_sales:=0
 for row in s.orders:
  if row.closed==2:markdown_sales+=1
 return "Выдано %d / %d · вовремя %d · уценка %d · списано изделий %d."%[s.delivered,s.orders.size(),s.on_time,markdown_sales,s.waste]
