extends RefCounted
const D=preload("res://scripts/intellectual/robot_domino/domino.gd")
const R=preload("res://scripts/intellectual/robot_domino/robot.gd")
static func games()->Array:
	return [{"id":"programmable_robot","title":"Программируемый робот","variants":[{"id":"maze","title":"Лабиринт"},{"id":"line","title":"По линии"},{"id":"sort","title":"Сортировка"},{"id":"carry","title":"Перенос"},{"id":"avoid","title":"Препятствия"},{"id":"autonav","title":"Автонавигация"},{"id":"custom","title":"Свободный полигон"}],"players":1,"description":"Настоящий интерпретатор команд, колёсный привод, датчики и захват.","difficulty":4,"minutes":15,"luck":0},{"id":"domino","title":"Домино","variants":[{"id":"classic","title":"Классическое"},{"id":"kozel","title":"Козёл"},{"id":"sea_kozel","title":"Морской козёл"},{"id":"osel","title":"Осёл"},{"id":"block","title":"Block"},{"id":"all_fives","title":"All Fives"}],"players":2,"players_min":2,"players_max":4,"description":"Физические кости, скрытые руки, базар и стратегическое блокирование.","difficulty":2,"minutes":10,"luck":3}]
static func new_game(id:String,variant:String,seed_:int,o:Dictionary={})->Dictionary:
	if id=="domino":return D.init(variant,seed_,o)
	if id=="programmable_robot":return R.init(variant,seed_,o)
	return {}
static func legal_actions(s:Dictionary,seat:int=0)->Array:return D.legal_actions(s,seat) if s.game=="domino" else R.legal(s,seat)
static func apply_action(s:Dictionary,a:Dictionary)->Dictionary:return D.apply(s,a) if s.game=="domino" else R.apply(s,a)
static func view(s:Dictionary,seat:int=0)->Dictionary:return D.view(s,seat) if s.game=="domino" else R.view(s)
static func validate(s:Dictionary)->bool:
	if s.get("game","")=="domino":return D.valid(s)
	if s.get("game","")=="programmable_robot":return R.valid(s)
	return false
static func ai_action(o:Dictionary,seed_:int)->Dictionary:return D.ai(o,seed_) if o.game=="domino" else {}
static func suggest(s:Dictionary,seat:int=0)->Dictionary:return D.ai(D.view(s,seat),39) if s.game=="domino" else {}
