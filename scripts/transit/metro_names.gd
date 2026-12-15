extends RefCounted
## Stable art/PA vocabulary for the two generated cross-lines. A station's
## identity remains its old metro:zone-x-y ID; a missing site doesn't renumber it.
const NAMES:Dictionary={
 "delyanka":"Лесопилка",
 "zaprud":"Запруда",
 "plotina":"Плотина",
 "zarech":"Заречная",
 "kosmo":"Космодром",
 "sosny":"Сосновая",
 "rynok":"Старый рынок",
 "lug":"Заливные луга",
 "depo":"Южное депо",
}

static func key(x:int,y:int,size:int)->String:
 var mid:=floori(size*.5)
 if x==mid and y==mid:return "plotina"
 if y==mid:
  if x<mid:return "delyanka" if x==0 else "zaprud"
  return "kosmo" if x==size-1 else "zarech"
 if x==mid:
  if y<mid:return "sosny" if y==0 else "rynok"
  return "depo" if y==size-1 else "lug"
 return ""
