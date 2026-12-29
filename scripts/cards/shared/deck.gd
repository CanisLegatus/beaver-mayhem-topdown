extends RefCounted
## Card IDs deliberately preserve the physical identity of double-deck cards.
const SUITS:=["♠","♥","♣","♦"]
const RANKS:=["A","2","3","4","5","6","7","8","9","10","J","Q","K"]
const MODULUS:=2147483647
static func rank(card:int)->int:return posmod(card,13)+1
static func suit(card:int)->int:return posmod(card,52)/13
static func red(card:int)->bool:return (suit(card)&1)==1
static func face(card:int)->String:return "" if card<0 or card>=104 else RANKS[rank(card)-1]+SUITS[suit(card)]
static func make(size:int)->Array[int]:
 var out:Array[int]=[]
 if size not in [32,36,52,104]:return out
 var minimum:=7 if size==32 else 6 if size==36 else 2
 for card:int in (104 if size==104 else 52):
  if rank(card)==1 or rank(card)>=minimum:out.append(card)
 return out
static func valid_deck(cards:Array,size:int)->bool:
 var expected:=make(size)
 if expected.is_empty() or cards.size()!=expected.size():return false
 var seen:Dictionary={}
 for card in cards:
  if not card is int or not card in expected or seen.has(card):return false
  seen[card]=true
 return true
# Stable integer RNG, explicit rejection sampling for unbiased Fisher-Yates.
# Avoid relying on engine RNG implementation for persistent daily seed IDs.
static func shuffled(size:int,seed_value:int)->Array[int]:
 var out:=make(size)
 var value:=posmod(seed_value,MODULUS-1)+1
 for i:int in range(out.size()-1,0,-1):
  var bound:=i+1
  var limit:=((MODULUS-1)/bound)*bound
  var roll:=limit
  while roll>=limit:
   value=(value*48271)%MODULUS
   roll=value-1
  var j:=roll%bound
  var swap:=out[i];out[i]=out[j];out[j]=swap
 return out
static func daily_seed(game:String,variant:String,utc_day:String)->int:
 var key:="beaver-cards-v1|%s|%s|%s"%[game,variant,utc_day]
 return key.sha256_text().substr(0,8).hex_to_int()
static func today_utc()->String:
 return Time.get_date_string_from_system(true)
