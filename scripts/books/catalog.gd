extends RefCounted

const FIRST:="zamshel"
const NAVIGATION:="b.navigation"
const INT_PREFIX:="b.int."
const INTELLECTUAL_IDS:=["rubik","ghost_cube","square1","hypercube4","fifteen","klotski","peg_solitaire","hanoi","soma","shogi","dai_shogi","xiangqi","mastermind","lights_out","sprouts","ricochet","einstein","digital_electronics","turing_machine","programmable_robot","domino"]
const CARD_PREFIX:="b.cards."
const CARD_IDS:=["encyclopedia","klondike","freecell","spider","yukon","pyramid","tripeaks","scorpion","forty_thieves","canfield","golf","whist","bridge","preferans","holdem","five_card_draw","durak","transfer_durak"]
const ORDER:=[FIRST,"censer","thimble","b.ledger","b.bell","b.map","b.rest","b.binding","b.ovenbook",NAVIGATION,"b.cards.encyclopedia","b.cards.klondike","b.cards.freecell","b.cards.spider","b.cards.yukon","b.cards.pyramid","b.cards.tripeaks","b.cards.scorpion","b.cards.forty_thieves","b.cards.canfield","b.cards.golf","b.cards.whist","b.cards.bridge","b.cards.preferans","b.cards.holdem","b.cards.five_card_draw","b.cards.durak","b.cards.transfer_durak"]
const ITEMS:={
 "b.int.rubik":{"title":"Кубик Рубика","file":"res://assets/books/intellectual/rubik.json","short":"Кубик Рубика","accent":"#d6af6b","leather":"#31504c","mark":"1","purchase_only":true,"intellectual_shelf":true,"cover":"res://assets/books/intellectual/covers/rubik.svg"},
 "b.int.ghost_cube":{"title":"Ghost Cube","file":"res://assets/books/intellectual/ghost_cube.json","short":"Ghost Cube","accent":"#d6af6b","leather":"#47354e","mark":"2","purchase_only":true,"intellectual_shelf":true,"cover":"res://assets/books/intellectual/covers/ghost_cube.svg"},
 "b.int.square1":{"title":"Square-1","file":"res://assets/books/intellectual/square1.json","short":"Square-1","accent":"#d6af6b","leather":"#4a4b70","mark":"3","purchase_only":true,"intellectual_shelf":true,"cover":"res://assets/books/intellectual/covers/square1.svg"},
 "b.int.hypercube4":{"title":"Четырёхмерный куб","file":"res://assets/books/intellectual/hypercube4.json","short":"Четырёхмерный куб","accent":"#d6af6b","leather":"#74562f","mark":"4","purchase_only":true,"intellectual_shelf":true,"cover":"res://assets/books/intellectual/covers/hypercube4.svg"},
 "b.int.fifteen":{"title":"Пятнашки","file":"res://assets/books/intellectual/fifteen.json","short":"Пятнашки","accent":"#d6af6b","leather":"#354c63","mark":"5","purchase_only":true,"intellectual_shelf":true,"cover":"res://assets/books/intellectual/covers/fifteen.svg"},
 "b.int.klotski":{"title":"Клоцки","file":"res://assets/books/intellectual/klotski.json","short":"Клоцки","accent":"#d6af6b","leather":"#6d493e","mark":"6","purchase_only":true,"intellectual_shelf":true,"cover":"res://assets/books/intellectual/covers/klotski.svg"},
 "b.int.peg_solitaire":{"title":"Peg Solitaire","file":"res://assets/books/intellectual/peg_solitaire.json","short":"Peg Solitaire","accent":"#d6af6b","leather":"#31504c","mark":"7","purchase_only":true,"intellectual_shelf":true,"cover":"res://assets/books/intellectual/covers/peg_solitaire.svg"},
 "b.int.hanoi":{"title":"Ханойская башня","file":"res://assets/books/intellectual/hanoi.json","short":"Ханойская башня","accent":"#d6af6b","leather":"#47354e","mark":"8","purchase_only":true,"intellectual_shelf":true,"cover":"res://assets/books/intellectual/covers/hanoi.svg"},
 "b.int.soma":{"title":"Кубик Сома","file":"res://assets/books/intellectual/soma.json","short":"Кубик Сома","accent":"#d6af6b","leather":"#4a4b70","mark":"9","purchase_only":true,"intellectual_shelf":true,"cover":"res://assets/books/intellectual/covers/soma.svg"},
 "b.int.shogi":{"title":"Сёги","file":"res://assets/books/intellectual/shogi.json","short":"Сёги","accent":"#d6af6b","leather":"#74562f","mark":"10","purchase_only":true,"intellectual_shelf":true,"cover":"res://assets/books/intellectual/covers/shogi.svg"},
 "b.int.dai_shogi":{"title":"Дай сёги","file":"res://assets/books/intellectual/dai_shogi.json","short":"Дай сёги","accent":"#d6af6b","leather":"#354c63","mark":"11","purchase_only":true,"intellectual_shelf":true,"cover":"res://assets/books/intellectual/covers/dai_shogi.svg"},
 "b.int.xiangqi":{"title":"Сянци","file":"res://assets/books/intellectual/xiangqi.json","short":"Сянци","accent":"#d6af6b","leather":"#6d493e","mark":"12","purchase_only":true,"intellectual_shelf":true,"cover":"res://assets/books/intellectual/covers/xiangqi.svg"},
 "b.int.mastermind":{"title":"Mastermind","file":"res://assets/books/intellectual/mastermind.json","short":"Mastermind","accent":"#d6af6b","leather":"#31504c","mark":"13","purchase_only":true,"intellectual_shelf":true,"cover":"res://assets/books/intellectual/covers/mastermind.svg"},
 "b.int.lights_out":{"title":"Lights Out","file":"res://assets/books/intellectual/lights_out.json","short":"Lights Out","accent":"#d6af6b","leather":"#47354e","mark":"14","purchase_only":true,"intellectual_shelf":true,"cover":"res://assets/books/intellectual/covers/lights_out.svg"},
 "b.int.sprouts":{"title":"Sprouts","file":"res://assets/books/intellectual/sprouts.json","short":"Sprouts","accent":"#d6af6b","leather":"#4a4b70","mark":"15","purchase_only":true,"intellectual_shelf":true,"cover":"res://assets/books/intellectual/covers/sprouts.svg"},
 "b.int.ricochet":{"title":"Рикошетные роботы","file":"res://assets/books/intellectual/ricochet.json","short":"Рикошетные роботы","accent":"#d6af6b","leather":"#74562f","mark":"16","purchase_only":true,"intellectual_shelf":true,"cover":"res://assets/books/intellectual/covers/ricochet.svg"},
 "b.int.einstein":{"title":"Загадка Эйнштейна","file":"res://assets/books/intellectual/einstein.json","short":"Загадка Эйнштейна","accent":"#d6af6b","leather":"#354c63","mark":"17","purchase_only":true,"intellectual_shelf":true,"cover":"res://assets/books/intellectual/covers/einstein.svg"},
 "b.int.digital_electronics":{"title":"Цифровая электроника","file":"res://assets/books/intellectual/digital_electronics.json","short":"Цифровая электроника","accent":"#d6af6b","leather":"#6d493e","mark":"18","purchase_only":true,"intellectual_shelf":true,"cover":"res://assets/books/intellectual/covers/digital_electronics.svg"},
 "b.int.turing_machine":{"title":"Машина Тьюринга","file":"res://assets/books/intellectual/turing_machine.json","short":"Машина Тьюринга","accent":"#d6af6b","leather":"#31504c","mark":"19","purchase_only":true,"intellectual_shelf":true,"cover":"res://assets/books/intellectual/covers/turing_machine.svg"},
 "b.int.programmable_robot":{"title":"Программируемый робот","file":"res://assets/books/intellectual/programmable_robot.json","short":"Программируемый робот","accent":"#d6af6b","leather":"#47354e","mark":"20","purchase_only":true,"intellectual_shelf":true,"cover":"res://assets/books/intellectual/covers/programmable_robot.svg"},
 "b.int.domino":{"title":"Домино","file":"res://assets/books/intellectual/domino.json","short":"Домино","accent":"#d6af6b","leather":"#4a4b70","mark":"21","purchase_only":true,"intellectual_shelf":true,"cover":"res://assets/books/intellectual/covers/domino.svg"},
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
 if is_rich(id):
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

static func is_intellectual(id:String)->bool:
 return id.begins_with(INT_PREFIX) and id.substr(INT_PREFIX.length()) in INTELLECTUAL_IDS
static func item_for_intellectual(id:String)->String:
 return INT_PREFIX+id if id in INTELLECTUAL_IDS else ""
static func is_rich(id:String)->bool:return is_card(id) or is_intellectual(id)
static func rich_id(id:String)->String:
 return id.substr(INT_PREFIX.length()) if is_intellectual(id) else card_id(id)

static func intellectual_order()->Array[String]:
 var out:Array[String]=[]
 for id:String in INTELLECTUAL_IDS:out.append(INT_PREFIX+id)
 return out
