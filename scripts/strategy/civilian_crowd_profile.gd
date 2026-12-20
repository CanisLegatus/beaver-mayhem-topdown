extends RefCounted
const LIFE=preload("res://scripts/strategy/civilian_life.gd")
const ORIGINS:=["beaver","redneck","spacex","neutral","outcast"]
const MIX:=[0,0,1,0,2,0,3,0,0,1,4,0,0,0,0,2]
const LOOKS:={
 "beaver":["civilian_beaver","district_frontier/beaver_resident","civilian_cook"],
 "redneck":["civilian_redneck","civilian_worker"],"spacex":["civilian_spacex"],
 "neutral":["district_hamlet/stepan","district_hamlet/agafya"],
 "outcast":["district_outcast/resident","district_outcast/resident_seer"]
}
static func intensity(time:float)->float:
 var hour:=fposmod(time+LIFE.OPEN,LIFE.DAY)*24./LIFE.DAY
 return maxf(.28*smoothstep(5.,9.,hour)*(1.-smoothstep(20.,23.,hour)),
  maxf(1.-smoothstep(.75,2.4,absf(hour-8.)),1.-smoothstep(.8,2.55,absf(hour-17.5))))
static func origin(owner:String,slot:int,key:String)->String:
 var home:=owner if owner in ORIGINS else "neutral"
 var i:int=MIX[posmod(slot,MIX.size())]
 if not i:return home
 var other:=ORIGINS.filter(func(value):return value!=home)
 return other[posmod(i-1+key.hash(),other.size())]
static func art(source:String,slot:int)->String:
 var options:Array=LOOKS.get(source,LOOKS.neutral)
 return options[posmod(slot,options.size())]
