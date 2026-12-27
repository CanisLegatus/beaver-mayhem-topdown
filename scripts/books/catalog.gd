extends RefCounted

const FIRST:="zamshel"
const NAVIGATION:="b.navigation"
const ORDER:=[FIRST,"censer","thimble","b.ledger","b.bell","b.map","b.rest","b.binding","b.ovenbook",NAVIGATION]
const ITEMS:={
 NAVIGATION:{"title":"Основы мореплавания","file":"res://assets/books/navigation.txt","short":"Мореплавание","accent":"#d6b77d","leather":"#284a5a","mark":"⚓","purchase_only":true},
 "b.ledger":{"title": "Вторая колонка", "file": "res://assets/books/b_ledger.txt", "short": "Вторая колонка", "accent": "#e6bb79", "leather": "#304e48", "mark": "1"},
 "b.bell":{"title": "Звонок на верёвочке", "file": "res://assets/books/b_bell.txt", "short": "Звонок на верёвочке", "accent": "#b6d5aa", "leather": "#553739", "mark": "2"},
 "b.map":{"title": "План с грушей", "file": "res://assets/books/b_map.txt", "short": "План с грушей", "accent": "#e3bdb9", "leather": "#394963", "mark": "3"},
 "b.rest":{"title": "Пауза для двух голосов", "file": "res://assets/books/b_rest.txt", "short": "Пауза для двух голосов", "accent": "#e6bb79", "leather": "#304e48", "mark": "4"},
 "b.binding":{"title": "Книга, которой оставили поля", "file": "res://assets/books/b_binding.txt", "short": "Книга, которой оставили поля", "accent": "#b6d5aa", "leather": "#553739", "mark": "5"},
 "b.ovenbook":{"title": "Четвёртая корка", "file": "res://assets/books/b_ovenbook.txt", "short": "Четвёртая корка", "accent": "#e3bdb9", "leather": "#394963", "mark": "6"},
 FIRST:{"title":"Сказ о Замшеле","file":"res://assets/books/zamshel.txt","short":"Замшел","accent":"#dbba72","leather":"#33594a","mark":"♠"},
 "censer":{"title":"Сказ о великой кадильнице","file":"res://assets/books/censer.txt","short":"Кадильница","accent":"#e6ab60","leather":"#59313e","mark":"♦"},
 "thimble":{"title":"Фукорийский разоблачитель змей и пропавший напалечник","file":"res://assets/books/thimble.txt","short":"Напалечник","accent":"#e2af77","leather":"#365473","mark":"⬡"},
}
const PAGE_LIMIT:=360

static func pages(id:String)->Array[String]:
 var result:Array[String]=[]
 if not ITEMS.has(id):return result
 var path:String=ITEMS[id].file
 if not FileAccess.file_exists(path):return result
 var remaining:=FileAccess.get_file_as_string(path)
 if id==NAVIGATION:
  result.assign(remaining.strip_edges().split("\f",false));return result
 while remaining.length()>PAGE_LIMIT:
  var boundary:=maxi(remaining.rfind(" ",PAGE_LIMIT-1),remaining.rfind("\n",PAGE_LIMIT-1))
  var end:=boundary+1 if boundary>PAGE_LIMIT/2 else PAGE_LIMIT
  var paragraph:=remaining.rfind("\n\n",PAGE_LIMIT-2)
  var sentence:=maxi(remaining.rfind(". ",PAGE_LIMIT-2),maxi(remaining.rfind("! ",PAGE_LIMIT-2),remaining.rfind("? ",PAGE_LIMIT-2)))
  if paragraph>=PAGE_LIMIT*0.68:end=paragraph+2
  elif sentence>=PAGE_LIMIT*0.60:end=sentence+2
  result.append(remaining.substr(0,end))
  remaining=remaining.substr(end)
 if not remaining.is_empty():result.append(remaining)
 return result
