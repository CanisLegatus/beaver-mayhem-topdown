extends RefCounted
## Seven active days. Only actions and passing the day change the crop, not real elapsed time.
const DAYS:=7
const MAX_ENERGY:=6
const WAGE:=45
const FIELD_TAB:=80
const MARKET_TAB:=81
const NEXT_DAY:=50
const SOIL:=["Песок","Суглинок","Низина"]
const WEATHER:=["Ясно","Облачно","Дождь","Жара"]
const CHANGE:=[-2,-1,2,-3]
const CROPS:=["Пусто","Рожь","Репа","Капуста","Бобы"]
const MIN_WET:=[0,2,2,3,1]
const MAX_WET:=[0,5,5,6,3]
const GROW:=[0,2,3,4,3]
const YIELD:=[0,2,3,4,3]
const PRICES:=[0,2,3,4,3]
const CENTER:=Color("#fff1cc")
const MOSS:=Color("#aad2a0")
const DIM:=Color("#b2ccbb")
const AMBER:=Color("#ffce88")
const WET:=Color("#94d2f3")
const BAD:=Color("#ffb198")
const BED_PALETTES:=["5a4233","5c3a2f","493c2d"]
const CROP_PALETTES:=["5a4233","a0954d","91ab60","6db379","c2a17a"]

static func _calendar(n:int)->Dictionary:
 var rng:=RandomNumberGenerator.new()
 rng.seed=n*153679+7211
 var weather:Array[int]=[]
 var soils:Array[int]=[0,1,1,2]
 var climates:=[0,0,1,1,1,2,2,3]
 var biases:=[0,1,2,3,1,2,0]
 var climate:=rng.randi_range(0,3)
 for i in DAYS:
  weather.append(climates[rng.randi_range(0,climates.size()-1)] if (i%2==0 or rng.randf()<.52) else climate)
 for i in range(3,0,-1):
  var j:=rng.randi_range(0,i)
  var swap:=soils[i];soils[i]=soils[j];soils[j]=swap
 var early:=rng.randi_range(1,4)
 var late:=posmod(early-1+rng.randi_range(1,3),4)+1
 var order_count:=rng.randi_range(3,4)
 var orders:Array=[{"crop":early,"qty":order_count,"due":maxi(GROW[early]+1,4),"bonus":order_count*int(PRICES[early])+4},
  {"crop":late,"qty":rng.randi_range(4,5),"due":rng.randi_range(6,7),"bonus":0}]
 orders[1].bonus=int(orders[1].qty)*int(PRICES[late])+6
 var prices:Array=[]
 for day in DAYS:
  var row:Array[int]=[0]
  for crop in range(1,5):
   row.append(maxi(1,int(PRICES[crop])+rng.randi_range(-1,1)+int(crop==biases[day])))
  prices.append(row)
 return {"weather":weather,"orders":orders,"prices":prices,"soils":soils,"tank":rng.randi_range(7,9)}

static func _bed(n:int,i:int,soil:int)->Dictionary:
 return {"soil":soil,"moisture":2+int(soil==2)+posmod(n+2*i,3)%2,"tilled":i%2==0,
  "crop":0,"growth":0,"stress":0,"ripe":0,"mulch":false}

static func create(n:int)->Dictionary:
 var seed_id:=clampi(n,0,9999)
 var plan:=_calendar(seed_id)
 var beds:Array=[]
 for i in 4:beds.append(_bed(seed_id,i,plan.soils[i]))
 return {"schema":2,"n":seed_id,"day":1,"energy":MAX_ENERGY,"water":plan.tank,"tank":plan.tank,
  "weather":plan.weather,"prices":plan.prices,"orders":plan.orders,"claimed":[false,false],
  "stock":[0,0,0,0,0],"beds":beds,"selected":0,"market":false,"raw":0,"sold":0,"harvested":0,
  "done":false,"errors":0,
  "note":"Выбери грядку. Сверь, сколько дней нужно урожаю, с заказом на рынке."}

static func _spend(s:Dictionary)->bool:
 if s.energy<=0:s.note="Сил нет. Закончи день: силы восстановятся.";return false
 s.energy-=1
 return true

static func _clear(b:Dictionary)->void:
 b.crop=0;b.growth=0;b.stress=0;b.ripe=0;b.mulch=false;b.tilled=true

static func _moisture_after(b:Dictionary,weather:int)->int:
 var change:=int(CHANGE[weather])
 if b.soil==0 and weather==3:change-=1
 if b.soil==2 and weather==2:change+=1
 if change<0 and b.mulch:change+=1
 return clampi(int(b.moisture)+change,0,7)

static func yield_now(b:Dictionary)->int:
 if b.crop==0 or b.ripe==0:return 0
 return maxi(1,int(YIELD[b.crop])-int(float(b.stress)/2.)-maxi(0,int(b.ripe)-2))

static func _grow(b:Dictionary,weather:int)->void:
 b.moisture=_moisture_after(b,weather)
 var crop:int=b.crop
 if crop==0:return
 if b.ripe>0:
  b.ripe=mini(7,int(b.ripe)+1)
  return
 var dry:=int(MIN_WET[crop])-int(b.moisture)
 var soaked:=int(b.moisture)-int(MAX_WET[crop])
 var strain:=maxi(dry,soaked)
 if strain>0:b.stress=mini(14,int(b.stress)+strain)
 if strain<=1:
  b.growth+=1
  if b.growth>=GROW[crop]:b.ripe=1

static func unit_price(s:Dictionary,crop:int)->int:
 return int(s.prices[clampi(int(s.day)-1,0,DAYS-1)][crop])

static func pending(s:Dictionary,i:int)->bool:
 return not bool(s.claimed[i]) and s.day<=s.orders[i].due

static func _next(s:Dictionary)->void:
 if s.day>=DAYS:
  # Zero hidden sale: goods still in the barn at closing price deserve pay.
  for crop in range(1,5):
   s.raw+=int(s.stock[crop])*unit_price(s,crop)
   s.sold+=int(s.stock[crop]);s.stock[crop]=0
  s.done=true
  s.note="Рынок закрыт. "+summary(s)
  return
 var weather:int=s.weather[int(s.day)-1]
 var matured:=0
 for b:Dictionary in s.beds:
  var was_ripe:int=b.ripe
  _grow(b,weather)
  if was_ripe==0 and b.ripe>0:matured+=1
 s.day+=1;s.energy=MAX_ENERGY
 var recharge:=clampi(int(s.tank)-int(s.water),0,3 if weather==2 else 1)
 s.water+=recharge
 s.note="Новый день. В бак +%d."%recharge
 if matured>0:s.note+=" Созрело грядок: %d. Собери, пока урожай не перезрел."%matured
 for i in 2:
  if not s.claimed[i] and s.day==s.orders[i].due+1:
   s.note+=" Срок заказа %d прошёл: есть прилавок."%(i+1)

static func turn(s:Dictionary,index:int)->void:
 if s.get("done",true):return
 if index in range(4):s.selected=index;return
 if index in [FIELD_TAB,MARKET_TAB]:s.market=index==MARKET_TAB;return
 if index==NEXT_DAY:_next(s);return
 if index in [30,31]:
  var i:=index-30
  if not pending(s,i):return
  var order:Dictionary=s.orders[i]
  var crop:int=order.crop;var qty:int=order.qty
  if s.stock[crop]<qty:s.note="Для заказа не хватает %d ед. культуры «%s»."%[qty-int(s.stock[crop]),CROPS[crop]];return
  s.claimed[i]=true;s.stock[crop]-=qty;s.raw+=int(order.bonus);s.sold+=qty
  s.note="Заказ %d доставлен: +$%d."%[i+1,order.bonus]
  return
 if index in range(41,45):
  var crop:=index-40
  var qty:=int(s.stock[crop])
  if qty==0:return
  var total:=qty*unit_price(s,crop)
  s.raw+=total;s.sold+=qty;s.stock[crop]=0
  s.note="Продано с прилавка: %s ×%d. +$%d."%[CROPS[crop],qty,total]
  return
 var b:Dictionary=s.beds[s.selected]
 if index in range(11,15):
  if b.crop!=0 or not b.tilled or not _spend(s):return
  b.crop=index-10
  s.note="Посев: %s. Проверь влагу после прогноза; расти начнёт в конце дня."%CROPS[b.crop]
 elif index==20:
  if b.tilled or not _spend(s):return
  b.tilled=true
  s.note="Грядка разрыхлена. Теперь выбери семена."
 elif index==21:
  if s.water<=0:s.note="Бак пуст. Дождь или следующая ночь пополнят запас.";return
  if b.moisture>5 or not _spend(s):return
  s.water-=1;b.moisture+=2
  s.note="Полив одной грядки: +2 к влаге, −1 воды из бака."
 elif index==22:
  var amount:=yield_now(b)
  if amount<=0 or not _spend(s):return
  var crop:int=b.crop
  s.stock[crop]+=amount;s.harvested+=amount
  s.note="Собрано: %s ×%d. Продай на рынке или сдашь в заказ."%[CROPS[crop],amount]
  _clear(b)
 elif index==23:
  if b.crop==0 or b.mulch or not _spend(s):return
  b.mulch=true
  s.note="Покрыли соломой: грядка теряет на 1 влагу меньше в сухую погоду."
 elif index==24:
  if b.moisture<4 or not _spend(s):return
  b.moisture-=2
  s.note="Отведена лишняя вода: −2 к влаге."
 elif index==25:
  if b.crop==0 or b.ripe>0 or not _spend(s):return
  var discard:=str(CROPS[b.crop])
  _clear(b)
  s.note="Убрали недозрелый посев «%s». Можно сразу заменить культуру."%discard

static func expected(s:Dictionary,debit:=0)->int:
 return maxi(0,mini(WAGE,roundi(float(s.get("raw",0))*2./3.))-maxi(0,debit))

static func pay(s:Dictionary,debit:=0)->int:
 return expected(s,debit) if s.get("done",false) else 0

static func summary(s:Dictionary)->String:
 var completed:=int(s.claimed[0])+int(s.claimed[1])
 return "Собрано %d ед. · Заказы %d из 2.\nВыручка $%d: две трети в оплату (до $%d)."%[s.harvested,completed,s.raw,WAGE]

static func valid(s:Variant)->bool:
 if not s is Dictionary or not s.get("schema") is int or s.schema!=2 or not s.get("n") is int or int(s.n)<0 or int(s.n)>9999:return false
 if not s.get("done") is bool or s.done or not s.get("errors") is int or s.errors!=0 or not s.get("market") is bool or not s.get("note") is String or s.note.length()>180:return false
 for spec:Array in [["day",1,DAYS],["energy",0,MAX_ENERGY],["tank",7,9],["water",0,9],["selected",0,3],["raw",0,300],["sold",0,72],["harvested",0,72]]:
  var key:String=spec[0]
  if not s.get(key) is int or s[key]<spec[1] or s[key]>spec[2]:return false
 if s.water>s.tank or s.sold>s.harvested:return false
 var plan:=_calendar(s.n)
 for key:String in ["orders","weather","prices","tank"]:
  if typeof(s.get(key))!=typeof(plan[key]) or s[key]!=plan[key]:return false
 for sized:Array in [["beds",4],["stock",5],["claimed",2]]:
  if not s.get(sized[0]) is Array or s[sized[0]].size()!=sized[1]:return false
 var counted:int=s.sold
 for amount:Variant in s.stock:
  if not amount is int or amount<0 or amount>72:return false
  counted+=int(amount)
 if counted!=s.harvested or s.stock[0]!=0 or not s.claimed[0] is bool or not s.claimed[1] is bool:return false
 for i in 4:
  var b=s.beds[i]
  if not b is Dictionary or typeof(b.get("soil"))!=typeof(plan.soils[i]) or b.soil!=plan.soils[i] or not b.get("tilled") is bool or not b.get("mulch") is bool:return false
  for spec:Array in [["crop",0,4],["moisture",0,7],["growth",0,4],["stress",0,14],["ripe",0,7]]:
   if not b.get(spec[0]) is int or b[spec[0]]<spec[1] or b[spec[0]]>spec[2]:return false
  if b.crop>0:
   if not b.tilled or b.growth>GROW[b.crop] or (b.ripe>0)!=(b.growth==GROW[b.crop]):return false
  elif b.growth!=0 or b.ripe!=0 or b.stress!=0 or b.mulch:return false
 return true

static func _button(ui,x:int,y:int,w:int,name:String,index:int,active:=true,h:=49)->void:
 ui.button(x,y,w,name,ui.board.action.bind(index),active,h)

static func _moist_color(b:Dictionary,m:int)->Color:
 if b.crop<=0:return WET
 return BAD if m<MIN_WET[b.crop] or m>MAX_WET[b.crop] else MOSS

static func _bed_overview(s:Dictionary,ui)->void:
 for i in 4:
  var b:Dictionary=s.beds[i]
  var x:=24+(i%2)*216
  var y:=176+int(float(i)/2.)*111
  var now_weather:int=s.weather[int(s.day)-1]
  var next_wet:=_moisture_after(b,now_weather)
  ui.tile(x,y,209,104,BED_PALETTES[b.soil])
  ui.tile(x,y,209,4,"e9b86c" if s.selected==i else CROP_PALETTES[b.crop])
  var state:="к сбору ×%d"%yield_now(b) if b.ripe>0 else "%d/%d роста"%[b.growth,GROW[b.crop]] if b.crop>0 else "под посев" if b.tilled else "целина"
  _button(ui,x+4,y+8,201,"Г%d · %s"%[i+1,CROPS[b.crop] if b.crop>0 else SOIL[b.soil]],i,true)
  # Small crop glyphs and a separate water bar are readouts, never touch targets.
  for furrow in 3:
   var px:=x+142+furrow*17
   ui.tile(px,y+60,14,24,"79563a" if b.tilled else "694932")
   ui.tile(px,y+76,14,2,"b08559" if b.tilled else "856248")
   if b.crop>0:
    var height:=5+3*int(b.growth)+furrow%2
    var foliage:String=CROP_PALETTES[b.crop] if b.stress<4 else "ad8851"
    ui.tile(px+6,y+76-height,2,height,foliage)
    ui.tile(px+2,y+78-height,10,3,foliage)
    if b.ripe>0:ui.tile(px+4,y+73-height,6,6,"eabe65")
  ui.word(x+9,y+57,128,20,state,14,MOSS if b.ripe>0 else CENTER)
  ui.word(x+9,y+80,130,19,"Влага %d → %d%s"%[b.moisture,next_wet," · укр." if b.mulch else ""],14,_moist_color(b,next_wet))
  for drop in 7:
   ui.tile(x+141+8*drop,y+91,6,4,"84b8d5" if drop<next_wet else "322f29")

static func _field(s:Dictionary,ui)->void:
 _bed_overview(s,ui)
 var b:Dictionary=s.beds[s.selected]
 var x:=470
 ui.tile(x,176,466,230,"223c34")
 var title:="Грядка %d · %s"%[int(s.selected)+1,SOIL[b.soil]]
 if b.crop>0:title+=" · %s"%CROPS[b.crop]
 ui.word(x+10,181,445,29,title,17,CENTER)
 if b.crop==0 and not b.tilled:
  _button(ui,x+10,220,440,"Разрыхлить почву",20,s.energy>0)
  ui.word(x+10,277,442,44,"Разрыхлённая грядка готова для семян.",16,DIM)
 elif b.crop==0:
  for i in 4:
   var col:=i%2
   var line:=int(float(i)/2.)
   _button(ui,x+10+col*224,218+line*55,216,"%s · %d д. / вл. %d–%d"%[CROPS[i+1],GROW[i+1],MIN_WET[i+1],MAX_WET[i+1]],11+i,s.energy>0)
  ui.word(x+10,326,443,25,"Семена: дни до роста при хорошей влаге.",15,DIM)
 else:
  var ready:=yield_now(b)
  _button(ui,x+10,220,216,"Полить +2",21,s.energy>0 and s.water>0 and b.moisture<=5)
  _button(ui,x+234,220,216,"Собрать ×%d"%ready,22,s.energy>0 and ready>0)
  _button(ui,x+10,275,216,"Укрыть соломой",23,s.energy>0 and not b.mulch)
  _button(ui,x+234,275,216,"Отвести воду −2",24,s.energy>0 and b.moisture>=4)
  var warning:="Созрел." if ready>0 else "Влага %d–%d; стресс %d."%[MIN_WET[b.crop],MAX_WET[b.crop],b.stress]
  ui.word(x+10,335,205,36,warning,15,BAD if b.stress>1 else DIM)
  _button(ui,x+234,330,216,"Убрать недозрелое",25,s.energy>0 and ready<=0)
 if b.crop==0:
  _button(ui,x+10,355,216,"Полить +2",21,s.energy>0 and s.water>0 and b.moisture<=5)
  _button(ui,x+234,355,216,"Отвести воду −2",24,s.energy>0 and b.moisture>=4)

static func _market(s:Dictionary,ui)->void:
 for i in 2:
  var o:Dictionary=s.orders[i]
  var x:=24+i*458
  ui.tile(x,176,449,91,"32463a")
  var name:="Заказ %d · %s ×%d · до дня %d"%[i+1,CROPS[o.crop],o.qty,o.due]
  ui.word(x+10,180,422,24,name,16,CENTER)
  var own:=int(s.stock[o.crop])
  var status:="Доставлено" if s.claimed[i] else "Срок прошёл" if not pending(s,i) else "%d/%d в сарае · $%d"%[own,o.qty,o.bonus]
  ui.word(x+10,211,247,40,status,16,MOSS if own>=o.qty or s.claimed[i] else AMBER)
  _button(ui,x+254,211,183,"Сдать заказ %d"%(i+1),30+i,pending(s,i) and own>=o.qty)
 for i in 4:
  var crop:=i+1
  var x:=24+i*229
  ui.tile(x,279,219,112,"263d35")
  ui.word(x+10,285,197,24,"%s · запас %d"%[CROPS[crop],s.stock[crop]],16,CENTER)
  ui.word(x+10,313,196,20,"$%d за ед. сегодня"%unit_price(s,crop),15,MOSS)
  _button(ui,x+8,338,203,"Продать %s"%CROPS[crop],40+crop,s.stock[crop]>0)

static func draw(s:Dictionary,ui)->void:
 var day_index:=int(s.day)-1
 var tomorrow:=str(WEATHER[s.weather[day_index+1]]).to_lower() if day_index+1<DAYS else "последний день"
 var outlook:="Вечером: %s · завтра: %s"%[str(WEATHER[s.weather[day_index]]).to_lower(),tomorrow]
 if day_index+2<DAYS:outlook+=" · далее "+("влажно" if s.weather[day_index+2]==2 else "сухо")
 if s.day==DAYS:outlook="Вечером закроется рынок; новый урожай уже не успеет."
 ui.word(24,84,476,34,"ДЕНЬ %d / %d  ·  Сбыто $%d → $%d"%[s.day,DAYS,s.raw,expected(s)],23,CENTER)
 ui.word(512,84,424,34,"Силы %d/%d   ·   Бак %d/%d"%[s.energy,MAX_ENERGY,s.water,s.tank],18,WET)
 ui.word(24,123,490,40,outlook,16,AMBER)
 _button(ui,533,120,194,"Грядки",FIELD_TAB,s.market)
 _button(ui,737,120,199,"Рынок и заказы",MARKET_TAB,not s.market)
 if s.market:_market(s,ui)
 else:_field(s,ui)
 ui.word(24,419,571,38,"Работа руками стоит 1 силу. Рынок без затрат сил.",16,DIM)
 _button(ui,643,409,293,"Закрыть сезон" if s.day==DAYS else "Закончить день  →",NEXT_DAY)
