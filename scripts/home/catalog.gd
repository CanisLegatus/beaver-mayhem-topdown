extends RefCounted

const GAME_TABLES := {
 "chess_table":{"game":"chess","room":2,"cell":Vector2i(19,3)},
 "go_table":{"game":"go","room":1,"cell":Vector2i(11,2)},
 "domino_table":{"game":"domino","room":0,"cell":Vector2i(5,5)},
 "twenty_one_table":{"game":"twenty_one","room":5,"cell":Vector2i(16,10)},
 "billiards_table":{"game":"billiards","room":4,"cell":Vector2i(3,10)},
}

const ITEMS:Dictionary = {
 "stove": {"title":"Чугунная плита","cost":75,"size":Vector2i(1,1),"art":"res://assets/stove.png","category":"Кухня"},
 "bed": {"title":"Кровать лесника","cost":95,"size":Vector2i(1,2),"art":"res://assets/bed.png","category":"Спальня"},
 "chair": {"title":"Деревянный стул","cost":20,"size":Vector2i(1,1),"art":"res://assets/chair.png","category":"Мебель"},
 "computer": {"title":"Домашний компьютер","cost":0,"size":Vector2i(1,1),"art":"res://assets/home/computer.svg","category":"Мастерская"},
 "fridge_cream": {"title":"Холодильник «Сливки»","cost":140,"size":Vector2i(1,1),"art":"res://assets/home/fridge_cream.svg","category":"Кухня"},
 "fridge_mint": {"title":"Мятный холодильник","cost":145,"size":Vector2i(1,1),"art":"res://assets/home/fridge_mint.svg","category":"Кухня"},
 "fridge_red": {"title":"Холодильник «Красный лёд»","cost":165,"size":Vector2i(1,1),"art":"res://assets/home/fridge_red.svg","category":"Кухня"},
 "table": {"title":"Обеденный стол","cost":60,"size":Vector2i(2,1),"art":"res://assets/table.png","category":"Мебель"},
 "chess_table":{"title":"Шахматный стол","cost":0,"size":Vector2i(2,1),"art":"res://assets/table.png","category":"Мебель","starter_only":true},
 "go_table":{"title":"Стол для го","cost":0,"size":Vector2i(2,1),"art":"res://assets/table.png","category":"Мебель","starter_only":true},
 "domino_table":{"title":"Стол для домино","cost":0,"size":Vector2i(2,1),"art":"res://assets/table.png","category":"Мебель","starter_only":true},
 "twenty_one_table":{"title":"Карточный стол «21»","cost":0,"size":Vector2i(2,1),"art":"res://assets/table.png","category":"Мебель","starter_only":true},
 "billiards_table":{"title":"Бильярдный стол","cost":0,"size":Vector2i(2,2),"art":"res://assets/home/billiards_table.svg","category":"Мебель","starter_only":true},
 "table_round": {"title":"Круглый дубовый стол","cost":65,"size":Vector2i(1,1),"art":"res://assets/home/table_round.svg","category":"Мебель"},
 "table_long": {"title":"Длинный стол","cost":105,"size":Vector2i(3,1),"art":"res://assets/home/table_long.svg","category":"Мебель"},
 "coffee_table": {"title":"Журнальный столик","cost":35,"size":Vector2i(1,1),"art":"res://assets/home/coffee_table.svg","category":"Мебель"},
 "wardrobe": {"title":"Платяной шкаф","cost":90,"size":Vector2i(2,1),"art":"res://assets/wardrobe.png","category":"Спальня"},
 "wardrobe_green": {"title":"Шкаф «Шалфей»","cost":95,"size":Vector2i(2,1),"art":"res://assets/home/wardrobe_green.svg","category":"Спальня"},
 "dresser": {"title":"Комод","cost":70,"size":Vector2i(2,1),"art":"res://assets/home/dresser.svg","category":"Спальня"},
 "bookshelf": {"title":"Полка с книгами","cost":80,"size":Vector2i(2,1),"art":"res://assets/home/bookshelf.svg","category":"Мебель"},
 "sofa_green": {"title":"Диван «Мох»","cost":120,"size":Vector2i(2,1),"art":"res://assets/home/sofa_green.svg","category":"Мебель"},
 "sofa_red": {"title":"Бордовый диван","cost":125,"size":Vector2i(2,1),"art":"res://assets/home/sofa_red.svg","category":"Мебель"},
 "armchair": {"title":"Кресло для чтения","cost":65,"size":Vector2i(1,1),"art":"res://assets/home/armchair.svg","category":"Мебель"},
 "rug_rust": {"title":"Терракотовый ковёр","cost":28,"size":Vector2i(2,1),"art":"res://assets/home/rug_rust.svg","category":"Декор"},
 "rug_teal": {"title":"Бирюзовый ковёр","cost":32,"size":Vector2i(2,1),"art":"res://assets/home/rug_teal.svg","category":"Декор"},
 "rug_round": {"title":"Круглый коврик","cost":24,"size":Vector2i(1,1),"art":"res://assets/home/rug_round.svg","category":"Декор"},
 "sink": {"title":"Кухонная мойка","cost":60,"size":Vector2i(1,1),"art":"res://assets/home/sink.svg","category":"Кухня"},
 "counter": {"title":"Кухонная столешница","cost":58,"size":Vector2i(2,1),"art":"res://assets/home/counter.svg","category":"Кухня"},
 "sideboard": {"title":"Буфет","cost":90,"size":Vector2i(2,1),"art":"res://assets/home/sideboard.svg","category":"Кухня"},
 "lamp": {"title":"Торшер","cost":38,"size":Vector2i(1,1),"art":"res://assets/home/lamp.svg","category":"Декор"},
 "plant": {"title":"Фикус в кадке","cost":30,"size":Vector2i(1,1),"art":"res://assets/home/plant.svg","category":"Декор"},
 "plant_fern": {"title":"Папоротник","cost":25,"size":Vector2i(1,1),"art":"res://assets/home/plant_fern.svg","category":"Декор"},
 "plant_cactus": {"title":"Кактус","cost":20,"size":Vector2i(1,1),"art":"res://assets/home/plant_cactus.svg","category":"Декор"},
 "bench": {"title":"Лавка","cost":37,"size":Vector2i(2,1),"art":"res://assets/home/bench.svg","category":"Мебель"},
 "workbench": {"title":"Верстак","cost":85,"size":Vector2i(2,1),"art":"res://assets/workbench.png","category":"Мастерская"},
 "tool_chest": {"title":"Ящик для инструментов","cost":50,"size":Vector2i(1,1),"art":"res://assets/home/tool_chest.svg","category":"Мастерская"},
 "crate": {"title":"Хозяйственный ящик","cost":18,"size":Vector2i(1,1),"art":"res://assets/crate.png","category":"Мастерская"},
}

const FLOORS:Dictionary = {
 "wood": {"title":"Старые доски","cost":0,"art":"res://assets/floor_wood.png","color":Color("#805333")},
 "stone": {"title":"Серый камень","cost":25,"art":"res://assets/floor_stone.png","color":Color("#696963")},
 "workshop": {"title":"Промышленная плитка","cost":28,"art":"res://assets/floor_workshop.png","color":Color("#7c6752")},
 "pine": {"title":"Светлая сосна","cost":22,"art":"res://assets/home/pine.svg","color":Color("#ba8c57")},
 "walnut": {"title":"Тёмный орех","cost":35,"art":"res://assets/home/walnut.svg","color":Color("#664136")},
 "white_oak": {"title":"Белёный дуб","cost":33,"art":"res://assets/home/white_oak.svg","color":Color("#aa9b80")},
 "terracotta": {"title":"Терракота","cost":32,"art":"res://assets/home/terracotta.svg","color":Color("#aa6047")},
 "jade": {"title":"Зелёный кафель","cost":38,"art":"res://assets/home/jade.svg","color":Color("#436f5e")},
 "slate": {"title":"Синий сланец","cost":39,"art":"res://assets/home/slate.svg","color":Color("#465970")},
 "checker": {"title":"Шахматная плитка","cost":42,"art":"res://assets/home/checker.svg","color":Color("#806653")},
 "linen": {"title":"Льняное покрытие","cost":30,"art":"res://assets/home/linen.svg","color":Color("#ae9875")},
 "moss": {"title":"Мшистое покрытие","cost":34,"art":"res://assets/home/moss.svg","color":Color("#657555")},
}

static func item(id:String)->Dictionary:
 return ITEMS.get(id,{})
