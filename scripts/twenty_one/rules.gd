extends RefCounted
## This table plays «Очко» with a 36-card deck, not casino Blackjack.
const FACES := ["6","7","8","9","10","В","Д","К","Т"]
const SUITS := ["♣","♦","♥","♠"]
const VALUES := [6,7,8,9,10,2,3,4,11]
const DEALERS := [
 {"name":"Шёлковый Жак","portrait":20,"minimum":5,"stand":15},
 {"name":"Баронесса Бублик","portrait":14,"minimum":20,"stand":16},
 {"name":"Маэстро Зуб","portrait":4,"minimum":50,"stand":17},
]
const HELP := "36 карт. 6–10 = номинал. В = 2, Д = 3, К = 4, Т = 11.\nДва туза сразу дают 21. В начале у каждого две карты; у крупье одна закрыта.\nПеребор проигрывает сразу. После паса крупье раскрывает карту и берёт до своего порога.\nВыигрывает ближе к 21 без перебора. При равенстве ставка возвращается."

static func shuffled(rng:RandomNumberGenerator)->Array[int]:
 var result:Array[int]=[]
 for i in range(36):result.append(i)
 for i in range(35,0,-1):
  var j:=rng.randi_range(0,i)
  var card:=result[i];result[i]=result[j];result[j]=card
 return result

static func total(hand:Array[int])->int:
 var value:=0
 for card in hand:value+=VALUES[card%9]
 return 21 if hand.size()==2 and value==22 else value

static func outcome(player:Array[int],dealer:Array[int])->String:
 var p:=total(player)
 var d:=total(dealer)
 if p>21:return "loss"
 if d>21 or p>d:return "win"
 return "draw" if p==d else "loss"

static func valid_wager(wager:int,wallet:int,dealer:int)->bool:
 return dealer>=0 and dealer<DEALERS.size() and wager>=int(DEALERS[dealer].minimum) and wager<=wallet
