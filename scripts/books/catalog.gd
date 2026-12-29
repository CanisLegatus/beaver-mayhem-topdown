extends RefCounted

const FIRST:="zamshel"
const NAVIGATION:="b.navigation"
const CARD_PREFIX:="b.cards."
const CARD_IDS:=["encyclopedia","klondike","freecell","spider","yukon","pyramid","tripeaks","scorpion","forty_thieves","canfield","golf","whist","bridge","preferans","holdem","five_card_draw","durak","transfer_durak"]
const ORDER:=[FIRST,"censer","thimble","b.ledger","b.bell","b.map","b.rest","b.binding","b.ovenbook",NAVIGATION,"b.cards.encyclopedia","b.cards.klondike","b.cards.freecell","b.cards.spider","b.cards.yukon","b.cards.pyramid","b.cards.tripeaks","b.cards.scorpion","b.cards.forty_thieves","b.cards.canfield","b.cards.golf","b.cards.whist","b.cards.bridge","b.cards.preferans","b.cards.holdem","b.cards.five_card_draw","b.cards.durak","b.cards.transfer_durak"]
const ITEMS:={
 "b.cards.encyclopedia":{"title":"Энциклопедия карточных игр","file":"res://assets/books/cards/encyclopedia.json","short":"Энциклопедия карточных игр","accent":"#d6af6b","leather":"#224b4b","mark":"01","purchase_only":true,"guard_shelf":true,"cover":"res://assets/cards/book_covers/encyclopedia.svg"},
 "b.cards.klondike":{"title":"Косынка","file":"res://assets/books/cards/klondike.json","short":"Косынка","accent":"#d6af6b","leather":"#74562f","mark":"02","purchase_only":true,"guard_shelf":true,"cover":"res://assets/cards/book_covers/klondike.svg"},
 "b.cards.freecell":{"title":"Свободная ячейка","file":"res://assets/books/cards/freecell.json","short":"Свободная ячейка","accent":"#d6af6b","leather":"#354c63","mark":"03","purchase_only":true,"guard_shelf":true,"cover":"res://assets/cards/book_covers/freecell.svg"},
 "b.cards.spider":{"title":"Паук","file":"res://assets/books/cards/spider.json","short":"Паук","accent":"#d6af6b","leather":"#47354e","mark":"04","purchase_only":true,"guard_shelf":true,"cover":"res://assets/cards/book_covers/spider.svg"},
 "b.cards.yukon":{"title":"Юкон","file":"res://assets/books/cards/yukon.json","short":"Юкон","accent":"#d6af6b","leather":"#31504c","mark":"05","purchase_only":true,"guard_shelf":true,"cover":"res://assets/cards/book_covers/yukon.svg"},
 "b.cards.pyramid":{"title":"Пирамида","file":"res://assets/books/cards/pyramid.json","short":"Пирамида","accent":"#d6af6b","leather":"#765d3b","mark":"06","purchase_only":true,"guard_shelf":true,"cover":"res://assets/cards/book_covers/pyramid.svg"},
 "b.cards.tripeaks":{"title":"Три пика","file":"res://assets/books/cards/tripeaks.json","short":"Три пика","accent":"#d6af6b","leather":"#3e536d","mark":"07","purchase_only":true,"guard_shelf":true,"cover":"res://assets/cards/book_covers/tripeaks.svg"},
 "b.cards.scorpion":{"title":"Скорпион","file":"res://assets/books/cards/scorpion.json","short":"Скорпион","accent":"#d6af6b","leather":"#6d493e","mark":"08","purchase_only":true,"guard_shelf":true,"cover":"res://assets/cards/book_covers/scorpion.svg"},
 "b.cards.forty_thieves":{"title":"Сорок разбойников","file":"res://assets/books/cards/forty_thieves.json","short":"Сорок разбойников","accent":"#d6af6b","leather":"#634332","mark":"09","purchase_only":true,"guard_shelf":true,"cover":"res://assets/cards/book_covers/forty_thieves.svg"},
 "b.cards.canfield":{"title":"Кэнфилд","file":"res://assets/books/cards/canfield.json","short":"Кэнфилд","accent":"#d6af6b","leather":"#774956","mark":"10","purchase_only":true,"guard_shelf":true,"cover":"res://assets/cards/book_covers/canfield.svg"},
 "b.cards.golf":{"title":"Гольф","file":"res://assets/books/cards/golf.json","short":"Гольф","accent":"#d6af6b","leather":"#405d3c","mark":"11","purchase_only":true,"guard_shelf":true,"cover":"res://assets/cards/book_covers/golf.svg"},
 "b.cards.whist":{"title":"Вист","file":"res://assets/books/cards/whist.json","short":"Вист","accent":"#d6af6b","leather":"#4a4b70","mark":"12","purchase_only":true,"guard_shelf":true,"cover":"res://assets/cards/book_covers/whist.svg"},
 "b.cards.bridge":{"title":"Контрактный бридж","file":"res://assets/books/cards/bridge.json","short":"Контрактный бридж","accent":"#d6af6b","leather":"#374e68","mark":"13","purchase_only":true,"guard_shelf":true,"cover":"res://assets/cards/book_covers/bridge.svg"},
 "b.cards.preferans":{"title":"Преферанс","file":"res://assets/books/cards/preferans.json","short":"Преферанс","accent":"#d6af6b","leather":"#573f53","mark":"14","purchase_only":true,"guard_shelf":true,"cover":"res://assets/cards/book_covers/preferans.svg"},
 "b.cards.holdem":{"title":"Техасский холдем","file":"res://assets/books/cards/holdem.json","short":"Техасский холдем","accent":"#d6af6b","leather":"#6e4141","mark":"15","purchase_only":true,"guard_shelf":true,"cover":"res://assets/cards/book_covers/holdem.svg"},
 "b.cards.five_card_draw":{"title":"Пятикарточный покер","file":"res://assets/books/cards/five_card_draw.json","short":"Пятикарточный покер","accent":"#d6af6b","leather":"#695234","mark":"16","purchase_only":true,"guard_shelf":true,"cover":"res://assets/cards/book_covers/five_card_draw.svg"},
 "b.cards.durak":{"title":"Подкидной дурак","file":"res://assets/books/cards/durak.json","short":"Подкидной дурак","accent":"#d6af6b","leather":"#36534d","mark":"17","purchase_only":true,"guard_shelf":true,"cover":"res://assets/cards/book_covers/durak.svg"},
 "b.cards.transfer_durak":{"title":"Переводной дурак","file":"res://assets/books/cards/transfer_durak.json","short":"Переводной дурак","accent":"#d6af6b","leather":"#4b5369","mark":"18","purchase_only":true,"guard_shelf":true,"cover":"res://assets/cards/book_covers/transfer_durak.svg"},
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
const JOB_READ_IDS:=["job_guard","job_courier","job_clerk","job_loader","job_picker","job_sorter","job_saw","job_dispatch","job_fish","job_baker","job_surveyor","job_cleaner","job_farmer","job_plumber","job_radio","job_electrician"]
const PAGE_LIMIT:=360

static func pages(id:String)->Array[String]:
 var result:Array[String]=[]
 if not ITEMS.has(id):return result
 var path:String=ITEMS[id].file
 if not FileAccess.file_exists(path):return result
 var remaining:=FileAccess.get_file_as_string(path)
 if is_card(id):
  var book=JSON.parse_string(remaining)
  if book is Dictionary:
   for chapter in book.get("chapters",[]):
    for page in chapter.get("pages",[]):result.append(str(page.get("text","")))
  return result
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

static func is_card(id:String)->bool:
 return id.begins_with(CARD_PREFIX) and id.substr(CARD_PREFIX.length()) in CARD_IDS
static func card_id(id:String)->String:
 return id.substr(CARD_PREFIX.length()) if is_card(id) else ""
static func item_for_card(id:String)->String:
 return CARD_PREFIX+id if id in CARD_IDS else ""
