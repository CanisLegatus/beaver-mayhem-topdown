extends RefCounted
# In-world volumes, deliberately NOT entries in the author's personal library.
# leather, foil, spine, publisher's mark, cover title, relief strokes [0..10].
const ITEMS={
 "guard":["623749","f7d8ab","СОЛИТЕР","КПП  •  ДЕЖУРНЫЙ","Тетрадь сторожа",[[2,1,7,2,6,9,1,8,2,1],[4,2,9,1,10,8,6,9],[5,4,7,6,5,8,3,6,5,4]]],
 "courier":["173f58","ff965d","АДРЕСА","ЭКСПРЕСС  •  01","Дорожная книжка",[[0,2,10,2,10,8,0,8,0,2,5,6,10,2],[0,8,3,5],[10,8,7,5]]],
 "clerk":["235751","ffcd79","КАССА","ЩЕПКА  •  КАССА","Хозяин магазина",[[1,8,1,4,8,4,9,8,1,8],[2,4,2,1,6,1,6,4],[1,6,8,6],[4,7,6,7]]],
 "loader":["45442d","ffc069","РАМПА","СКЛАД  •  07","Складной устав",[[1,1,9,1,9,9,1,9,1,1,9,9],[1,9,9,1]]],
 "picker":["322e55","d9b8ff","ОТБОР","СЕКЦИЯ  •  08","Полки и партии",[[0,2,2,2,3,7,8,7,10,3,2,3],[4,8,4,9],[7,8,7,9],[5,3,5,7]]],
 "sorter":["663720","fcc889","ПОЧТА","ПОЧТА  •  04","Почтовые узлы",[[5,9,5,5,1,1],[5,5,9,1],[6,1,9,1,9,4],[1,4,1,1,4,1]]],
 "saw":["56382c","f2d297","РАСКРОЙ","АРТЕЛЬ  •  ЗУБ","Книга раскроя",[[0,2,10,2,9,7,8,6,7,7,6,6,5,7,4,6,3,7,2,6,1,7,0,2],[1,4,3,4]]],
 "dispatch":["2c3b55","9eefdd","ДЕПО","ПУТЕВОЙ  •  08","Один перегон",[[2,7,2,1,8,1,8,7,2,7],[2,4,8,4],[3,7,1,9],[7,7,9,9],[4,6,6,6]]],
 "fish":["14394a","93d7e2","УЛОВ","НА ЗАПРУДЕ","Секрет поплавка",[[0,5,3,2,6,2,8,4,10,2,10,8,8,6,6,8,3,8,0,5],[3,4,3,5],[6,2,5,0,4,2]]],
 "baker":["742f21","ffdf9a","ПЕКАРНЯ","ДЕЖУРНАЯ  •  ПЕЧЬ","Золотая корочка",[[2,9,2,6,1,5,1,3,3,1,7,1,9,3,9,5,8,6,8,9,2,9],[3,2,5,4],[5,2,7,4]]],
 "surveyor":["374c41","ffe6b1","МЕЖЕВАНИЕ","ПОЛЕВОЙ  •  03","Три маяка",[[5,0,7,4,10,5,6,6,5,10,4,6,0,5,4,4,5,0],[4,4,6,6]]],
 "cleaner":["244d65","b0e6ff","УБОРКА","ЦЕХ  •  МАРШРУТ","Чистый ход",[[1,7,6,7,7,9,0,9,1,7],[3,7,8,1],[6,4,7,5],[8,6,10,6],[9,5,9,7]]],
 "farmer":["375223","f9d675","УРОЖАЙ","ПОСЕВНАЯ","Четыре грядки",[[5,10,5,5,2,5,0,1,4,2,5,5,7,3,10,3,9,6,5,7],[1,10,9,10]]],
 "plumber":["253746","8adcf0","НАПОР","ВОДОКАНАЛ","Вода под давлением",[[0,1,6,1,9,4,9,9,5,9,5,5,0,5,0,1],[3,1,3,5],[5,7,9,7]]],
 "radio":["2b2551","e2b9ff","ЭФИР","УЗЕЛ  •  ПРИЁМ","Частота и код",[[0,3,2,5,0,7],[10,3,8,5,10,7],[5,2,3,9,7,9,5,2],[4,5,6,6]]],
 "electrician":["4e3822","ffd553","НАГРУЗКА","СЕТИ  •  03","Предел мощности",[[6,0,1,6,5,6,4,10,9,4,5,4,6,0]]],
}

static func valid(style:String)->bool:return style.begins_with("job_") and ITEMS.has(style.substr(4))

static func colors(style:String)->Array:
 var item:Array=ITEMS[style.substr(4)]
 var base:=Color(item[0])
 return [item[0],base.darkened(.37),item[1],base.darkened(.72),item[3],item[2]]

static func stamp(v)->void:
 var id:String=v.binding_id.substr(4)
 var item:Array=ITEMS[id]
 var front=v.front_cover
 var foil:Color=v._gold
 var dark:Color=v._dark_leather
 var edition:=ITEMS.keys().find(id)
 # Stamped icon follows the hinge, not the camera. The two inset corners
 # and the binding bands also remain visible when turning the book around.
 for path in item[5]:
  var line:=PackedVector2Array()
  for i in range(0,path.size(),2):
   line.append(Vector2((path[i]-5)*.069,-.26-(path[i+1]-5)*.069))
  v._path(front,line,.058,.033,foil)
 var tabs:=2+edition%3
 for i in tabs:
  for signum in [-1,1]:
   v._box(v.spine,Vector3(-.047,signum*(1.09-.074*i),0),Vector3(.013,.029,.425),foil)
 var finish:=edition%4
 for side in [-1.,1.]:
  v._box(front,Vector3(0,side*1.065,.038),Vector3(1.52,.012,.007),foil)
  if finish==0:
   for row in 9:
    v._box(front,Vector3(.817*side,(row-4)*.23,.038),Vector3(.012,.14,.006),foil.darkened(.25))
  elif finish==1:
   v._box(front,Vector3(.76*side,0,.039),Vector3(.034,2.13,.008),foil)
  elif finish==2:
   v._disc(front,Vector3(side*.71,.985,.044),.037,foil)
   v._disc(front,Vector3(side*.71,-.985,.044),.037,foil)
  else:
   v._box(front,Vector3(.8*side,0,.037),Vector3(.093,2.43,.009),dark)
 if id=="guard":
  for i in 12:
   var edge:=1. if i%2 else -1.
   v._line(front,Vector2(edge*.91,.15*i-.94),Vector2(edge*(.82+.02*(i%3)),.15*i-.9),.048,.013,foil.darkened(.4))
 elif id=="loader":
  for i in 9:v._line(front,Vector2(-.59+i*.14,.128),Vector2(-.53+i*.14,.19),.047,.042,foil)
 elif id=="clerk":
  for i in 18:v._box(v.rear_cover,Vector3(-.36+i*.041,-.28,-.04),Vector3(.012 if i%3 else .03,.42,.009),foil)
 var code=v._label(v.rear_cover,Vector3(0,.14,-.053),31,.006)
 code.rotation_degrees.y=180;code.text="№ %02d"%(edition+1);code.modulate=foil
