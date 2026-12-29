extends RefCounted
## A shift accrues once per real interception or completed deal. Purchases
## and Durak settlements already affect the wallet and are never paid twice.
const BASE:=50
const RIFLE:=15
const DOG:=10
const PRIZES:=[15,25,40]
const KEY:="payroll"
const LIMIT:=1_000_000_000

static func create()->Dictionary:
 return {"schema":1,"wins":[0,0,0],"deal":0,"credited":0,"rifle":0,"dog":0,
  "goods":0,"delivery":0,"claims":0,"durak":0,"extra_cards":0,"cards_cash":0,"checkout":"active","delay":0.0,"withheld":0,"pest_cash":0,"pest_credit":0,"pest_withheld":0}

static func valid(n:Dictionary)->bool:
 var ledger:Variant=n.get(KEY)
 if not ledger is Dictionary or ledger.get("schema")!=1:return false
 for field in ["deal","credited","rifle","dog","goods","delivery","claims","withheld"]:
  if not ledger.get(field) is int or ledger[field]<0 or ledger[field]>LIMIT:return false
 for field in ["pest_cash","pest_credit","pest_withheld"]:
  if ledger.has(field) and (not ledger[field] is int or ledger[field]<0 or ledger[field]>LIMIT):return false
 if not ledger.get("durak") is int or absi(ledger.durak)>LIMIT:return false
 if not ledger.get("extra_cards",0) is int or ledger.get("extra_cards",0)<0 or ledger.get("extra_cards",0)>LIMIT:return false
 if not ledger.get("cards_cash",0) is int or absi(ledger.get("cards_cash",0))>LIMIT:return false
 if not ledger.get("wins") is Array or ledger.wins.size()!=PRIZES.size():return false
 var wins:=0
 for value in ledger.wins:
  if not value is int or value<0 or value>LIMIT:return false
  wins+=value
 if wins!=ledger.credited or ledger.deal<ledger.credited or ledger.deal>ledger.credited+1:return false
 var radio:Variant=n.get("radio",{})
 var quota:Variant=n.get("radio_quota",radio.get("wanted",0) if radio is Dictionary else 0)
 var planned:int=n.get("raids",[]).size()+clampi(int(quota) if quota is int else 0,0,5)
 # Legacy fixtures allowed 11; paid schedules now have up to 24 actual visitors.
 if ledger.rifle+ledger.dog>maxi(11,planned):return false
 if not ledger.get("delay") is float or not is_finite(ledger.delay) or ledger.delay<0. or ledger.delay>30.:return false
 if ledger.get("checkout","") not in ["active","awaiting","dialing","ringing","answered","receipt"]:return false
 var phase:String=ledger.checkout
 if not n.get("finished",false) and phase!="active":return false
 if phase=="dialing" and ledger.delay>10.:return false
 if phase in ["active","awaiting","ringing","receipt"] and ledger.delay!=0.:return false
 if phase in ["active","awaiting"] and ledger.withheld!=0:return false
 return true

static func valid_deal(state:Dictionary)->bool:
 var ledger:Dictionary=state.get("night",{}).get(KEY,{})
 if ledger.is_empty():return false
 if not state.get("dealt",true):return ledger.deal==0 and ledger.credited==0
 if int(ledger.deal)<=0:return false
 if state.done:return ledger.credited==ledger.deal
 return ledger.credited+1==ledger.deal

static func note_interception(n:Dictionary,source:String)->void:
 var ledger:Dictionary=n.get(KEY,{})
 if not ledger.is_empty() and not n.get("finished",false):ledger[source]+=1

static func wins_cash(ledger:Dictionary)->int:
 var total:=0
 for i in PRIZES.size():total+=int(ledger.wins[i])*PRIZES[i]
 return total

static func book_deal(n:Dictionary,level:int)->int:
 var ledger:Dictionary=n.get(KEY,{})
 if ledger.is_empty() or ledger.checkout!="active" or n.get("finished",false) or not ledger.credited<ledger.deal:return 0
 if level<0 or level>=PRIZES.size():return 0
 ledger.credited=ledger.deal
 ledger.wins[level]+=1
 return PRIZES[level]

static func breakdown(n:Dictionary)->Dictionary:
 var ledger:Dictionary=n[KEY]
 var rifle_cash:=int(ledger.rifle)*RIFLE
 var dog_cash:=int(ledger.dog)*DOG
 var cards:=wins_cash(ledger)+15*int(ledger.get("extra_cards",0))
 var gross:=BASE+rifle_cash+dog_cash+cards
 var sacks:=clampi(int(n.lost),0,6)
 # Calculate using the full gross before rounding. Six sacks always erase
 # the complete payout; no separate per-sack rounding bias accumulates.
 var penalty:=roundi(float(gross*sacks)/6.)
 var paid:=maxi(0,gross-penalty-int(ledger.withheld))
 return {"gross":gross,"penalty":penalty,"paid":paid,"rifle_cash":rifle_cash,"dog_cash":dog_cash,
  "cards":cards,"net":paid+int(ledger.durak)+int(ledger.get("cards_cash",0))-int(ledger.goods)-int(ledger.delivery)-int(ledger.claims)-int(ledger.get("pest_cash",0))}

static func note_wallet(n:Dictionary,field:String,delta:int)->void:
 var ledger:Dictionary=n.get(KEY,{})
 if not ledger.is_empty():ledger[field]=int(ledger.get(field,0))+delta

static func note_order(n:Dictionary,goods:int,delivery:int,debt:int)->void:
 note_wallet(n,"goods",goods)
 note_wallet(n,"delivery",delivery)
 note_wallet(n,"claims",debt)

static func receipt(n:Dictionary)->String:
 var ledger:Dictionary=n[KEY]
 var p:=breakdown(n)
 var extra:="\nДругие пасьянсы: %d · +$%d\nПокер: %s$%d (уже в кошельке)"%[int(ledger.get("extra_cards",0)),15*int(ledger.get("extra_cards",0)),"+" if int(ledger.get("cards_cash",0))>=0 else "−",absi(int(ledger.get("cards_cash",0)))] if int(ledger.get("extra_cards",0))!=0 or int(ledger.get("cards_cash",0))!=0 else ""
 return ("Ставка: +$%d
"
  +"Остановлено ружьём: %d · +$%d
"
  +"Остановлено Жучкой: %d · +$%d
"
  +"Пасьянсы: %d обычн. / %d сложн. / %d эксперт · +$%d
"
  +"Начислено до штрафов: $%d
"
  +"Потеряно мешков: %d / 6 · −$%d
"
  +"Прочие удержания: −$%d
"
  +"Выплачено: $%d
"
  +"Игра с Жучкой: %s$%d (уже в кошельке)
"
  +"Закупки: −$%d · доставка: −$%d
"
  +"Оплаченные претензии: −$%d
"
  +"P.E.S.T.: наличные −$%d, запасы $%d, из зарплаты −$%d\n"
  +"Чистый итог смены: %s$%d")%[BASE,ledger.rifle,p.rifle_cash,ledger.dog,p.dog_cash,
   ledger.wins[0],ledger.wins[1],ledger.wins[2],wins_cash(ledger),p.gross,n.lost,p.penalty,ledger.withheld,p.paid,
   "+" if ledger.durak>=0 else "−",absi(ledger.durak),ledger.goods,ledger.delivery,ledger.claims,ledger.get("pest_cash",0),ledger.get("pest_credit",0),ledger.get("pest_withheld",0),
   "+" if p.net>=0 else "−",absi(p.net)]+extra
