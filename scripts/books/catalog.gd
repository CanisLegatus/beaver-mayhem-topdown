extends RefCounted

const FIRST:="zamshel"
const ORDER:=[FIRST,"censer","thimble"]
const ITEMS:={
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
