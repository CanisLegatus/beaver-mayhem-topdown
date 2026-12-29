extends RefCounted
const MM=preload("res://scripts/intellectual/logic/mastermind.gd")
const LO=preload("res://scripts/intellectual/logic/lights_out.gd")
const SP=preload("res://scripts/intellectual/logic/sprouts.gd")
const RR=preload("res://scripts/intellectual/logic/ricochet.gd")
const EI=preload("res://scripts/intellectual/logic/einstein.gd")
static func games()->Array:
	return [
		{"id":"mastermind","title":"Мастермайнд","variants":[{"id":"code4","title":"4 места · 6 цветов"},{"id":"code5","title":"5 мест · 7 цветов"},{"id":"code6","title":"6 мест · 8 цветов"},{"id":"setter","title":"Загадывает игрок · 4"},{"id":"setter5","title":"Загадывает игрок · 5"},{"id":"setter6","title":"Загадывает игрок · 6"}],"players":2,"difficulty":3,"minutes":10,"luck":1,"description":"Расшифруй цветовой код по ответам."},
		{"id":"lights_out","title":"Погаси свет","variants":[{"id":"5x5","title":"5 × 5"},{"id":"4x4","title":"4 × 4"},{"id":"6x6","title":"6 × 6"},{"id":"7x7","title":"7 × 7"}],"players":1,"difficulty":3,"minutes":8,"luck":0,"description":"Кнопка переключает соседние лампы."},
		{"id":"sprouts","title":"Ростки","variants":[{"id":"normal","title":"Обычные"},{"id":"misere","title":"Мизер"}],"players":2,"difficulty":4,"minutes":15,"luck":0,"description":"Рисуй линии между точками, не пересекая другие."},
		{"id":"ricochet","title":"Рикошетные роботы","variants":[{"id":"8x8","title":"8 × 8"},{"id":"10x10","title":"10 × 10"},{"id":"12x12","title":"12 × 12"}],"players":1,"difficulty":4,"minutes":12,"luck":0,"description":"Роботы скользят до препятствия. Найди кратчайший маршрут."},
		{"id":"einstein","title":"Загадка Эйнштейна","variants":[{"id":"easy","title":"4 дома · 3 категории"},{"id":"classic","title":"5 домов · 5 категорий"},{"id":"hard","title":"5 домов · 5 категорий, сложная"}],"players":1,"difficulty":5,"minutes":20,"luck":0,"description":"Сопоставь жителей, фракции и свойства по напечатанным уликам."}]
static func _script(game:String)->Script:
	match game:
		"mastermind":return MM
		"lights_out":return LO
		"sprouts":return SP
		"ricochet":return RR
		"einstein":return EI
	return null
static func new_game(game:String,variant:String,seed:int,options:Dictionary={})->Dictionary:
	var p=_script(game)
	if p==null:return {}
	var valid=false
	for row in games():
		if row.id==game:
			for v in row.variants:
				if v.id==variant:valid=true
	if not valid:return {}
	var s:Dictionary=p.start(variant,seed,options)
	return s
static func validate(s:Dictionary)->bool:
	var p=_script(String(s.get("game","")))
	return p!=null and p.valid(s)
static func legal_actions(s:Dictionary,seat:int=0)->Array:
	var p=_script(String(s.get("game","")))
	if p==null or s.get("status","")!="playing" or int(s.get("turn",-1))!=seat:return []
	return p.actions(s)
static func apply_action(s:Dictionary,a:Dictionary)->Dictionary:
	var p=_script(String(s.get("game","")))
	if p==null or s.get("status","")!="playing" or int(a.get("seat",s.turn))!=int(s.turn):return {"ok":false,"state":s,"error":"Недопустимый ход"}
	var next:Dictionary=p.play(s.duplicate(true),a)
	if next.is_empty() or not p.valid(next):return {"ok":false,"state":s,"error":"Недопустимый ход"}
	return {"ok":true,"state":next,"error":""}
static func view(s:Dictionary,seat:int=0)->Dictionary:
	var p=_script(String(s.get("game","")))
	if p==null:return {}
	var v:Dictionary=p.public_view(s,seat)
	v.merge({"game":s.game,"variant":s.variant,"status":s.status,"turn":int(s.turn),"seat":seat,"moves":int(s.moves),"actions":legal_actions(s,seat)},true)
	return v
static func ai_action(observation:Dictionary,seed:int)->Dictionary:
	var p=_script(String(observation.get("game","")))
	if p==null or not p.has_method("ai"):return {}
	return p.ai(observation,seed)
static func suggest(s:Dictionary,seat:int=0)->Dictionary:
	var p=_script(String(s.get("game","")))
	if p==null or not p.has_method("hint"):return {}
	return p.hint(view(s,seat))


## Full-path explanations only for fully observable one-player puzzles.
## Worker callers must use an immutable snapshot. No hidden secrets,
## generated answer state, or initial certificates are read.
static func solution(s:Dictionary,seat:int=0)->Dictionary:
	var out={"status":"unsupported","path":[],"optimal":false,"nodes":0,"minimum":-1}
	var id=String(s.get("game",""))
	if id not in ["lights_out","ricochet","einstein"] or seat!=0:return out
	if not validate(s):
		out.status="invalid";return out
	if s.status=="won":
		out.status="solved";out.optimal=id!="einstein";out.minimum=0 if out.optimal else -1;return out
	if s.status!="playing" or int(s.turn)!=seat:
		out.status="invalid";return out
	var v=view(s,seat)
	match id:
		"lights_out":
			var proof=LO.solve(int(v.n),int(v.board))
			if not proof.solvable:
				out.status="unreachable";return out
			for i in proof.solution:
				var pos="строка %d, столбец %d"%[floori(int(i)/float(v.n))+1,int(i)%int(v.n)+1]
				out.path.append({"type":"press","id":"press:"+str(i),"cell":i,"label":"Нажать: "+pos,"explanation":"Кратчайшее решение GF(2): переключить "+pos+"."})
			out.status="solved";out.optimal=true;out.minimum=int(proof.minimum)
			out.nodes=1<<int(proof.nullity)
		"ricochet":
			var proof=RR.solve(int(v.n),v.walls,v.robots,int(v.target_robot),int(v.target))
			out.status=proof.status;out.nodes=int(proof.get("visited",0))
			if out.status=="solved":
				out.optimal=true;out.minimum=int(proof.minimum)
				for a in proof.actions:
					var item:Dictionary=a.duplicate()
					item.label="Робот %d %s"%[int(a.robot)+1,["↑","→","↓","←"][int(a.direction)]]
					item.explanation="Один законный сдвиг на доказанном кратчайшем маршруте BFS."
					out.path.append(item)
		"einstein":
			# Verify uniqueness from printed clues alone. If a player left
			# wrong assignments, explicitly clear them, rather than silently
			# applying a complete hidden answer table over the physical board.
			var n=int(v.n);var k=int(v.categories)
			var proof=EI.solve(n,k,v.clues,[],2)
			out.nodes=int(proof.visited)
			if proof.unknown:
				out.status="unknown";return out
			if int(proof.count)!=1:
				out.status="unreachable" if proof.count==0 else "ambiguous";return out
			var work=s.duplicate(true)
			for c in k:
				for h in n:
					var value=int(work.grid[c][h])
					if value>=0 and int(proof.solution[c*n+value])!=h:
						var why="Снять «%s» с дома №%d: размещение несовместимо с единственным решением, доказанным напечатанными уликами."%[v.values[c][value],h+1]
						var a={"type":"assign","id":"assign","category":c,"house":h,"value":-1,"label":why,"explanation":why}
						var cleared=apply_action(work,a)
						if not cleared.ok:
							out.status="unknown";out.path=[];return out
						work=cleared.state;out.path.append(a)
			# Each subsequent assignment comes from the same public hint
			# engine that exposes its concrete premises and refutations.
			for i in n*k:
				var complete=true
				for row in work.grid:
					if row.has(-1):complete=false
				if complete:break
				var a=EI.hint(view(work,seat))
				if a.get("type","")!="assign" or not a.has("explanation_steps"):
					out.status="unknown";out.path=[];return out
				var r=apply_action(work,a)
				if not r.ok or r.state.grid==work.grid:
					out.status="unknown";out.path=[];return out
				work=r.state;out.path.append(a)
			var submit={"type":"submit","id":"submit","label":"Проверить все напечатанные улики","explanation":"Все значения расставлены. Проверяем каждое ограничение, а не угадываем."}
			var final=apply_action(work,submit)
			if not final.ok or final.state.status!="won":
				out.status="unknown";out.path=[];return out
			out.path.append(submit);out.status="solved"
			out.explanation="Логические выводы и опровержения альтернатив. Минимум действий не обещан."
	return out
