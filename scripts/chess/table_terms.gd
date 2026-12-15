extends RefCounted
## Chess lobby presets; the common wallet records only fictional game cash.
const ELO_MIN:=1320
const ELO_MAX:=3190
const ELO_STEP:=10
const BRACKETS:=[1600,1900,2200,2600]
const MIN_STAKES:=[5,20,50,100,200]

static func opponent_index(elo:int)->int:
 for i in range(BRACKETS.size()):
  if elo<BRACKETS[i]:return i
 return BRACKETS.size()

static func minimum(elo:int)->int:
 return MIN_STAKES[opponent_index(elo)]

static func valid(elo:int,wager:int,wallet:int)->bool:
 return elo>=ELO_MIN and elo<=ELO_MAX and wager>=minimum(elo) and wager<=wallet

static func payout(held:int,result:String)->int:
 if held<=0:return 0
 if result=="win":return held*2
 if result in ["draw","void"]:return held
 return 0
