extends Control
## Shopfront enamel pins, rendered on the same logical canvas as the board.
const PALETTE=[Color("ffb55f"),Color("7be4bf"),Color("a7c7ff"),Color("ff9a74"),Color("f7db84")]
var job:String
var ink:Color
func setup(id:String,index:int)->void:
 size=Vector2(48,48);job=id;ink=PALETTE[index%5]
 mouse_filter=Control.MOUSE_FILTER_IGNORE

func stroke(points:Array,w=2.2)->void:
 var v=PackedVector2Array()
 for i in range(0,points.size(),2):v.append(Vector2(points[i],points[i+1]))
 draw_polyline(v,ink,w,true)

func ring(x,y,r):
 draw_arc(Vector2(x,y),r,0,TAU,32,ink,2.1,true)

func _draw():
 draw_circle(Vector2(24,24),23,Color("11282d"))
 match job:
  "guard":
   stroke([9,13,27,9,34,32,16,37,9,13]);stroke([22,19,27,23,23,29,18,24,22,19]);stroke([29,12,38,16,34,30])
  "courier":
   stroke([9,15,37,15,37,32,9,32,9,15,23,26,37,15])
  "clerk":
   stroke([11,35,11,21,37,21,37,35,11,35,11,29,37,29])
   stroke([14,21,14,12,30,12,30,21]);stroke([18,25,24,25])
  "loader":
   stroke([10,14,37,14,37,32,10,32,10,14,37,32])
   stroke([10,32,37,14]);stroke([7,36,40,36])
  "picker":
   stroke([7,13,12,13,17,30,34,30,38,18,14,18])
   ring(20,35,2);ring(32,35,2)
  "sorter":
   stroke([23,38,23,26,35,14,35,24]);stroke([35,14,25,14])
   stroke([23,26,11,14,11,24]);stroke([11,14,20,14])
  "saw":
   ring(21,24,12);ring(21,24,6);stroke([24,12,35,12,40,24,35,36,21,36])
  "dispatch":
   stroke([15,12,32,12,35,30,13,30,15,12,14,23,33,23])
   stroke([18,31,11,38]);stroke([29,31,36,38]);stroke([19,35,29,35])
  "fish":
   stroke([9,24,17,16,25,16,33,22,39,16,39,32,33,26,25,32,17,32,9,24])
   ring(18,23,1.4)
  "baker":
   stroke([12,33,9,25,11,18,17,14,29,14,36,19,39,25,36,33,12,33])
   stroke([17,15,20,23]);stroke([25,15,28,23])
  "surveyor":
   ring(24,24,13);stroke([16,32,20,20,32,16,28,28,16,32])
  "cleaner":
   stroke([36,10,24,24,14,21,8,31,28,39,31,27,24,24])
   stroke([17,26,13,33]);stroke([23,28,20,35])
  "farmer":
   stroke([24,39,24,24,15,23,10,13,21,16,24,24,29,14,39,12,34,23,24,24])
  "plumber":
   stroke([8,16,29,16,35,22,35,38,26,38,26,25,8,25,8,16])
   stroke([15,12,15,30]);stroke([22,32,39,32])
  "radio":
   ring(24,23,3);ring(24,23,9);ring(24,23,14)
   stroke([20,39,24,25,28,39])
  "electrician":
   stroke([27,8,13,26,23,26,20,40,35,20,25,20,27,8])
