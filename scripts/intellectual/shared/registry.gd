extends RefCounted
## Only the requested group's script and surface are loaded. The public
## catalog is stable even when an installation is being upgraded; missing
## modules are a hard error, never a playable substitute.
const ROWS=[
 ["rubik","twisty","Кубик Рубика","held",.22,.22],
 ["ghost_cube","twisty","Ghost Cube","held",.22,.22],
 ["square1","twisty","Square-1","held",.22,.22],
 ["hypercube4","twisty","Четырёхмерный куб","table",.78,.56],
 ["fifteen","mechanical","Пятнашки","table",.50,.50],
 ["klotski","mechanical","Клоцки","table",.48,.61],
 ["peg_solitaire","mechanical","Peg Solitaire","table",.60,.60],
 ["hanoi","mechanical","Ханойская башня","table",.76,.42],
 ["soma","mechanical","Кубик Сома","table",.68,.56],
 ["shogi","strategy","Сёги","table",.84,.77],
 ["dai_shogi","strategy","Дай сёги","table",1.10,.88],
 ["xiangqi","strategy","Сянци","table",.86,.74],
 ["mastermind","logic","Mastermind","table",.48,.66],
 ["lights_out","logic","Lights Out","table",.50,.50],
 ["sprouts","logic","Sprouts","table",.68,.55],
 ["ricochet","logic","Рикошетные роботы","table",.78,.66],
 ["einstein","logic","Загадка Эйнштейна","table",.90,.64],
 ["digital_electronics","electronics","Цифровая электроника","table",1.12,.70],
 ["turing_machine","electronics","Машина Тьюринга","table",1.05,.60],
 ["programmable_robot","robot_domino","Программируемый робот","table",1.04,.84],
 ["domino","robot_domino","Домино","table",1.06,.60],
]
const METHODS=["games","new_game","validate","legal_actions","apply_action","view"]
static func row(id:String)->Dictionary:
 for r:Array in ROWS:
  if String(r[0])==id:return {"id":id,"group":r[1],"title":r[2],"placement":r[3],"extent":[r[4],r[5]],"book_id":"b.int."+id}
 return {}
static func rows()->Array:
 var out:Array=[]
 for r:Array in ROWS:out.append(row(r[0]))
 return out
static func path_for(id:String,file:String)->String:
 var meta:=row(id)
 if meta.is_empty() or file not in ["provider","surface"]:return ""
 return "res://scripts/intellectual/%s/%s.gd"%[meta.group,file]
static func provider_for(id:String)->Script:
 var path:=path_for(id,"provider")
 if path.is_empty() or not ResourceLoader.exists(path):return null
 var p:=load(path) as Script
 if p==null:return null
 for method:String in METHODS:
  if not p.has_method(method):return null
 return p
static func surface_for(id:String)->Script:
 var path:=path_for(id,"surface")
 if path.is_empty() or not ResourceLoader.exists(path):return null
 return load(path) as Script
static func descriptor(id:String,p:Script=null)->Dictionary:
 var provider:Script=p if p!=null else provider_for(id)
 if provider==null:return {}
 for desc:Dictionary in provider.games():
  if String(desc.get("id",""))==id:return desc.duplicate(true)
 return {}
