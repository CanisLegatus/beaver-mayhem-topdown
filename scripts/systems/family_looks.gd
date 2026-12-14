extends RefCounted
## Stable IDs committed to v4 saves. Append new looks; never reorder.
const CLASSIC:=4
const NAMES:=[
 "Пляжный", "Гламурный", "Бесёнок", "Классический", "Обрыган",
 "Кабаре", "Зэк", "Орангутанг", "Мегажирный", "Нёрд",
 "Бобр-говно", "Готическая невеста", "Рисовод", "Папье-маше",
 "Космонавт", "Бобр-Иисус", "Кассир Галамарта", "Тамада", "Сантехник",
 "Дирижёр", "Русал", "Грибник", "Фарфоровый", "Бабуля",
 "Почтальон", "Снеговик", "Гид по катастрофам"
]
const COUNT:=27

static func valid_id(value:Variant)->bool:
 return value is int and value>=1 and value<=COUNT
