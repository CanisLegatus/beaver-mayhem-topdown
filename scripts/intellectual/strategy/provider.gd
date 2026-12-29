extends RefCounted
const ORTH=[Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1)]
const DIAG=[Vector2i(1,1),Vector2i(-1,1),Vector2i(1,-1),Vector2i(-1,-1)]
const KING=ORTH+DIAG
const DAI=["L N ST I C S G K G S C I ST N L","RC . CS . FL . BT DE BT . FL . CS . RC",". VO . AB . EW KR LN PH EW . AB . VO .","R FD SM VM B DH DK FK DK DH B VM SM FD R","P P P P P P P P P P P P P P P",". . . . GB . . . . . GB . . . ."]
const PROMO={"G":"R","S":"VM","C":"SM","FL":"B","L":"WH","RC":"W","B":"DH","BT":"FS","PH":"FK","KR":"LN","SM":"FB","VM":"FO","R":"DK","DH":"HF","DK":"SE","P":"G","GB":"DE","DE":"CP","AB":"G","CS":"G","EW":"G","FD":"G","I":"G","N":"G","ST":"G","VO":"G"}
const SP={"P":"G","L":"G","N":"G","S":"G","B":"DH","R":"DK"}
const NAMES={"K":"王","G":"金","S":"銀","C":"銅","FL":"豹","L":"香","RC":"車","B":"角","BT":"虎","PH":"鳳","KR":"麒","SM":"横","VM":"竪","R":"飛","DH":"馬","DK":"龍","FK":"奔","LN":"獅","P":"歩","GB":"仲","DE":"象","AB":"猪","CS":"猫","EW":"狼","FD":"飛龍","I":"鉄","N":"桂","ST":"石","VO":"牛","WH":"駒","W":"鯨","FS":"鹿","FO":"牛","FB":"猪","HF":"鷹","SE":"鷲","CP":"太","A":"士","E":"象","H":"馬","T":"砲"}
static func games()->Array:
	return [{"id":"shogi","title":"Сёги","variants":[{"id":"standard","title":"Японские сёги"}],"players":2,"difficulty":5,"minutes":30,"luck":0,"description":"9×9, перевороты и сброс захваченных фигур."},{"id":"dai_shogi","title":"Дай сёги","variants":[{"id":"hodges","title":"Исторический вариант Ходжеса"}],"players":2,"difficulty":5,"minutes":120,"luck":0,"description":"15×15, 130 фигур, сложные захваты льва."},{"id":"xiangqi","title":"Сянци","variants":[{"id":"wxf","title":"Китайские шахматы"}],"players":2,"difficulty":5,"minutes":40,"luck":0,"description":"9×10, река, дворцы, пушки и генералы."}]
static func piece(role:String,side:int,promoted:=false,base:="")->Dictionary:
	return {"role":role,"side":side,"promoted":promoted,"base":role if base=="" else base,"label":NAMES.get(role,role)}
static func new_game(game:String,variant:String,seed:int,options:Dictionary={})->Dictionary:
	var w:=15 if game=="dai_shogi" else 9
	var h:=10 if game=="xiangqi" else w
	var b:Array=[];b.resize(w*h);b.fill(null)
	var rows:Array=[]
	if game=="dai_shogi":rows=DAI
	elif game=="shogi":rows=["L N S G K G S N L",". B . . . . . R .","P P P P P P P P P"]
	elif game=="xiangqi":rows=["R H E A K A E H R",". . . . . . . . .",". T . . . . . T .","P . P . P . P . P"]
	else:return {}
	for y in rows.size():
		var tokens:Array=rows[y].split(" ")
		for x in tokens.size():
			var r:String=tokens[x]
			if r==".":continue
			b[(h-1-y)*w+x]=piece(r,0)
			b[y*w+w-1-x]=piece(r,1)
	for i in b.size():
		if b[i]!=null:b[i].uid=i
	var s={"game":game,"variant":variant,"seed":seed,"w":w,"h":h,"board":b,"hands":[{},{}],"turn":0,"status":"playing","winner":-1,"history":[],"positions":[],"difficulty":clampi(int(options.get("difficulty",2)),1,4),"impasse_offer":-1,"quiet_plies":0,"message":"Ваш ход"}
	var problem:=String(options.get("problem",""))
	if problem!="":_problem(s,problem)
	s.positions.append(_key(s))
	return s
static func _key(s:Dictionary)->String:
	var a:Array=[]
	for p in s.board:a.append("." if p==null else "%s:%d:%s"%[p.role,p.side,p.base])
	for hand in s.hands:
		var roles:Array=hand.keys();roles.sort()
		for r in roles:
			if int(hand[r])>0:a.append("%s%d"%[r,int(hand[r])])
		a.append("|")
	a.append(str(int(s.turn)))
	return ",".join(a)
static func _xy(s:Dictionary,i:int)->Vector2i:return Vector2i(i%int(s.w),i/int(s.w))
static func _inside(s:Dictionary,p:Vector2i)->bool:return p.x>=0 and p.x<int(s.w) and p.y>=0 and p.y<int(s.h)
static func _idx(s:Dictionary,p:Vector2i)->int:return p.y*int(s.w)+p.x
static func _palace(s:Dictionary,p:Vector2i,side:int)->bool:
	return p.x>=3 and p.x<=5 and (p.y>=7 if side==0 else p.y<=2)
static func _add(s:Dictionary,out:Array,from:int,to:Vector2i,side:int,via:=-1)->void:
	if not _inside(s,to):return
	var n:=_idx(s,to)
	var p=s.board[n]
	if (p!=null and int(p.side)==side and not (via>=0 and n==from)):return
	out.append({"from":from,"to":n,"via":via})
static func _ray(s:Dictionary,out:Array,i:int,d:Vector2i,side:int,limit:int=99)->void:
	var start:=_xy(s,i)
	for j in range(1,limit+1):
		var to:=start+d*j
		if not _inside(s,to):break
		_add(s,out,i,to,side)
		if s.board[_idx(s,to)]!=null:break
static func _steps(s:Dictionary,out:Array,i:int,dirs:Array,side:int)->void:
	for d:Vector2i in dirs:_add(s,out,i,_xy(s,i)+d,side)
static func _lion(s:Dictionary,out:Array,i:int,side:int,dirs:Array,second:Array)->void:
	var from:=_xy(s,i)
	for d:Vector2i in dirs:
		_add(s,out,i,from+d,side)
		if not _inside(s,from+d):continue
		var via:=_idx(s,from+d)
		var p=s.board[via]
		if p==null or int(p.side)!=side:
			for e:Vector2i in second:
				if dirs.size()<8 and e!=d and e!=-d:continue
				_add(s,out,i,from+d+e,side,via)
	for d:Vector2i in dirs:
		if dirs.size()==8:
			for x in range(-2,3):
				for y in range(-2,3):
					if maxi(absi(x),absi(y))==2:_add(s,out,i,from+Vector2i(x,y),side)
			break
		_add(s,out,i,from+d*2,side)
static func raw(s:Dictionary,i:int)->Array:
	var p=s.board[i]
	if p==null:return []
	var side:int=p.side
	var f:=-1 if side==0 else 1
	var fw:=Vector2i(0,f)
	var bk:=-fw
	var x1:=Vector2i(1,0)
	var x2:=-x1
	var fd:=[Vector2i(-1,f),Vector2i(1,f)]
	var bd:=[Vector2i(-1,-f),Vector2i(1,-f)]
	var out:Array=[]
	var r:String=p.role
	var start:=_xy(s,i)
	if s.game=="xiangqi":
		match r:
			"K":
				for d in ORTH:
					var z:Vector2i=start+d
					if _palace(s,z,side):_add(s,out,i,z,side)
				for d in [fw,bk]:
					var z:Vector2i=start+d
					while _inside(s,z):
						var q=s.board[_idx(s,z)]
						if q!=null:
							if q.role=="K" and q.side!=side:_add(s,out,i,z,side)
							break
						z+=d
			"A":
				for d in DIAG:
					if _palace(s,start+d,side):_add(s,out,i,start+d,side)
			"E":
				for d in DIAG:
					var z:Vector2i=start+d*2
					if _inside(s,z) and (z.y>=5 if side==0 else z.y<=4) and s.board[_idx(s,start+d)]==null:_add(s,out,i,z,side)
			"H":
				for d in ORTH:
					var leg:Vector2i=start+d
					if not _inside(s,leg) or s.board[_idx(s,leg)]!=null:continue
					var cross:=Vector2i(d.y,d.x)
					for e in [cross,-cross]:_add(s,out,i,start+d*2+e,side)
			"R":
				for d in ORTH:_ray(s,out,i,d,side)
			"T":
				for d in ORTH:
					var seen:=false
					var z:Vector2i=start+d
					while _inside(s,z):
						var q=s.board[_idx(s,z)]
						if q==null and not seen:_add(s,out,i,z,side)
						elif q!=null:
							if seen:
								_add(s,out,i,z,side);break
							seen=true
						z+=d
			"P":
				_steps(s,out,i,[fw],side)
				if start.y<=4 if side==0 else start.y>=5:_steps(s,out,i,[x1,x2],side)
		return out
	match r:
		"K","CP": _steps(s,out,i,KING,side)
		"G":_steps(s,out,i,ORTH+fd,side)
		"S":_steps(s,out,i,DIAG+[fw],side)
		"C":_steps(s,out,i,fd+[fw,bk],side)
		"FL":_steps(s,out,i,DIAG+[fw,bk],side)
		"I":_steps(s,out,i,fd+[fw],side)
		"ST":_steps(s,out,i,fd,side)
		"EW":_steps(s,out,i,fd+[fw,x1,x2],side)
		"AB":_steps(s,out,i,ORTH,side)
		"CS":_steps(s,out,i,DIAG,side)
		"P":_steps(s,out,i,[fw],side)
		"GB":_steps(s,out,i,[fw,bk],side)
		"BT":_steps(s,out,i,DIAG+[bk,x1,x2],side)
		"DE":_steps(s,out,i,DIAG+[fw,x1,x2],side)
		"N":_steps(s,out,i,[Vector2i(-1,2*f),Vector2i(1,2*f)],side)
		"L":_ray(s,out,i,fw,side)
		"RC":
			for d in [fw,bk]:_ray(s,out,i,d,side)
		"R","DK","VO":
			for d in ORTH:_ray(s,out,i,d,side,2 if r=="VO" else 99)
			if r=="DK":_steps(s,out,i,DIAG,side)
		"B","DH","FD":
			for d in DIAG:_ray(s,out,i,d,side,2 if r=="FD" else 99)
			if r=="DH":_steps(s,out,i,ORTH,side)
		"PH":
			_steps(s,out,i,ORTH,side)
			for d in DIAG:_add(s,out,i,start+d*2,side)
		"KR":
			_steps(s,out,i,DIAG,side)
			for d in ORTH:_add(s,out,i,start+d*2,side)
		"SM","VM","FS":
			for d in ([x1,x2] if r=="SM" else [fw,bk]):_ray(s,out,i,d,side)
			_steps(s,out,i,[fw,bk] if r=="SM" else ([x1,x2] if r=="VM" else [x1,x2]+DIAG),side)
		"FK":
			for d in KING:_ray(s,out,i,d,side)
		"WH","W","FO","FB":
			for d in ([fw,bk]+fd if r=="WH" else ([fw,bk]+bd if r=="W" else (DIAG+[fw,bk] if r=="FO" else DIAG+[x1,x2]))):_ray(s,out,i,d,side)
		"LN":_lion(s,out,i,side,KING,KING)
		"HF","SE":
			var special:=[fw] if r=="HF" else fd
			for d in KING:
				if not special.has(d) and (r=="HF" or not fd.has(d)):_ray(s,out,i,d,side)
			_lion(s,out,i,side,special,special+([bk] if r=="HF" else bd))
	return out
static func _zone(s:Dictionary,i:int,side:int)->bool:
	var y:=_xy(s,i).y
	var n:=5 if s.game=="dai_shogi" else 3
	return y<n if side==0 else y>=int(s.h)-n
static func _dead(s:Dictionary,r:String,i:int,side:int)->bool:
	var y:=_xy(s,i).y
	var distance:=y if side==0 else int(s.h)-1-y
	return distance<(2 if r=="N" else 1) and r in ["N","P","L"]
static func _id(a:Dictionary)->String:
	return str(a.from)+">"+str(a.to)+":"+str(a.get("via",-1))+":"+str(a.get("drop",""))+":"+str(a.get("promote",false))
static func _action(a:Dictionary)->Dictionary:
	a.id=_id(a);a.type="drop" if a.has("drop") else "move"
	a.label=str(a.get("drop",""))+" "+str(a.from)+" → "+str(a.to)+(" 成" if a.get("promote",false) else "")
	return a
static func _pseudo(s:Dictionary,side:int)->Array:
	var out:Array=[]
	for i in s.board.size():
		var p=s.board[i]
		if p==null or int(p.side)!=side:continue
		for a in raw(s,i):
			var can:=false
			var must:=false
			if not p.promoted and s.game=="shogi" and SP.has(p.role):
				can=_zone(s,i,side) or _zone(s,a.to,side)
				must=_dead(s,p.role,a.to,side)
			elif not p.promoted and s.game=="dai_shogi" and PROMO.has(p.role):
				var capture:bool=(a.to!=i and s.board[a.to]!=null) or (a.via>=0 and s.board[a.via]!=null)
				can=(not _zone(s,i,side) and _zone(s,a.to,side)) or (capture and (_zone(s,i,side) or _zone(s,a.to,side) or (a.via>=0 and _zone(s,a.via,side))))
			if not must:out.append(_action(a.duplicate()))
			if can:
				a.promote=true;out.append(_action(a))
	if s.game=="shogi":
		for r in s.hands[side]:
			if s.hands[side][r]<=0:continue
			for i in s.board.size():
				if s.board[i]!=null or _dead(s,r,i,side):continue
				if r=="P":
					var duplicate:=false
					for j in range(i%int(s.w),s.board.size(),int(s.w)):
						var p=s.board[j]
						if p!=null and p.role=="P" and int(p.side)==side:duplicate=true;break
					if duplicate:continue
				out.append(_action({"from":-1,"to":i,"via":-1,"drop":r}))
	return out
static func _put(s:Dictionary,a:Dictionary,side:int)->Dictionary:
	var q:=s.duplicate()
	q.board=s.board.duplicate()
	q.hands=s.hands.duplicate(true)
	var dst:int=a.to
	var src:int=a.from
	if a.has("drop"):
		q.hands[side][a.drop]-=1
		q.board[dst]=piece(a.drop,side)
		q.board[dst].uid=int(s.history.size())+int(s.w)*int(s.h)
	else:
		var p:Dictionary=q.board[src].duplicate()
		q.board[src]=null
		for i in [int(a.get("via",-1)),dst]:
			if i<0:continue
			var victim=q.board[i]
			if victim!=null and int(victim.side)!=side:
				if s.game=="shogi":q.hands[side][victim.base]=int(q.hands[side].get(victim.base,0))+1
				q.board[i]=null
		if a.get("promote",false):
			var table:=PROMO if s.game=="dai_shogi" else SP
			var uid:int=int(p.get("uid",src))
			p=piece(table[p.role],side,true,p.base)
			p.uid=uid
		q.board[dst]=p
	q.turn=1-side
	return q
static func _royals(s:Dictionary,side:int)->Array:
	var out:Array=[]
	for i in s.board.size():
		var p=s.board[i]
		if p!=null and p.side==side and p.role in ["K","CP"]:out.append(i)
	return out
static func _check(s:Dictionary,side:int)->bool:
	var rs:=_royals(s,side)
	if rs.is_empty():return true
	for i in s.board.size():
		var p=s.board[i]
		if p==null or p.side==side:continue
		for a in raw(s,i):
			if rs.has(a.to) or rs.has(a.via):return true
	return false
static func _legal(s:Dictionary,side:int,pawn_mate:=true,first_only:=false)->Array:
	var out:Array=[]
	for a in _pseudo(s,side):
		if s.game!="dai_shogi":
			var target=s.board[a.to]
			if target!=null and target.role=="K":continue
			var q:=_put(s,a,side)
			if _check(q,side):continue
			if pawn_mate and a.get("drop","")=="P" and _check(q,1-side) and _legal(q,1-side,false,true).is_empty():continue
		out.append(a)
		if first_only:break
	return out
static func legal_actions(s:Dictionary,seat:int=0)->Array:
	if s.status!="playing" or int(s.turn)!=seat:return []
	var result:=_legal(s,seat)
	for a in result:
		var role:=String(a.get("drop","")) if a.has("drop") else String(s.board[a.from].role)
		a.label=role+" "+("сброс" if a.has("drop") else _coord(s,int(a.from)))+" → "+(_coord(s,int(a.via))+" → " if int(a.get("via",-1))>=0 else "")+_coord(s,int(a.to))+(" 成" if a.get("promote",false) else "")
	if s.game=="shogi" and not s.has("problem") and _impasse_eligible(s):
		if int(s.get("impasse_offer",-1))==1-seat:
			return [{"id":"accept_impasse","type":"accept_impasse","label":"Согласиться на подсчёт","from":-2,"to":-2},{"id":"decline_impasse","type":"decline_impasse","label":"Продолжить игру","from":-2,"to":-2}]
		else:result.append({"id":"offer_impasse","type":"offer_impasse","label":"Предложить дзисёги","from":-2,"to":-2})
	if s.game=="shogi" and not s.has("problem") and _declaration(s,seat)>=24 and s.history.size()<500:
		result.append({"id":"declare_impasse","type":"declare_impasse","label":"Декларация入玉","from":-2,"to":-2})
	return result
static func apply_action(s:Dictionary,a:Dictionary)->Dictionary:
	var chosen:Dictionary={}
	for l in legal_actions(s,int(s.turn)):
		if l.id==a.get("id",""):chosen=l;break
	if chosen.is_empty():return {"ok":false,"state":s,"error":"Недопустимый ход"}
	var side:=int(s.turn)
	if chosen.type=="declare_impasse":
		var declared:=s.duplicate(true);var points:=_declaration(s,side)
		declared.winner=side if points>=31 else -1
		declared.status="draw" if points<31 else ("won" if side==0 else "lost")
		declared.message="Декларация входящего короля: %d очков"%points
		return {"ok":true,"state":declared,"error":""}
	if chosen.type=="offer_impasse":
		var proposal:=s.duplicate(true);proposal.impasse_offer=side;proposal.turn=1-side;proposal.message="Предложен подсчёт дзисёги"
		return {"ok":true,"state":proposal,"error":""}
	if chosen.type=="decline_impasse":
		var declined:=s.duplicate(true);declined.turn=int(s.impasse_offer);declined.impasse_offer=-1;declined.message="Предложение отклонено"
		return {"ok":true,"state":declined,"error":""}
	if chosen.type=="accept_impasse":
		var result:=s.duplicate(true)
		var total:=_impasse_points(s)
		result.winner=0 if total[0]>=24 and total[1]<24 else (1 if total[1]>=24 and total[0]<24 else -1)
		result.status="draw" if result.winner<0 else ("won" if result.winner==0 else "lost")
		result.message="Дзисёги: "+str(total[0])+":"+str(total[1])
		return {"ok":true,"state":result,"error":""}
	var q:=_put(s,chosen,side)
	q.impasse_offer=-1
	var check:bool=_check(q,1-side)
	if s.game=="dai_shogi":check=_can_take_royals(q,side,1-side)
	q.history=s.history.duplicate()
	q.positions=s.positions.duplicate()
	if s.game=="xiangqi":
		# No attack simulation on ordinary moves. Record only the move/check;
		# expensive chase adjudication is deferred until a repeat occurs.
		q.quiet_plies=0 if s.board[chosen.to]!=null else int(s.get("quiet_plies",0))+1
	q.history.append({"action":chosen,"side":side,"check":check,"chase":[]})
	q.positions.append(_key(q))
	if s.has("problem"):
		var correct:bool=chosen.id in s.problem.solutions
		q.status="won" if correct else "lost";q.winner=0 if correct else 1;q.message="Задача решена" if correct else "Неверное решение. Попробуйте снова."
		return {"ok":true,"state":q,"error":""}
	if _royals(q,1-side).is_empty() or _legal(q,1-side,true,true).is_empty():
		q.status="won" if side==0 else "lost";q.winner=side;q.message="Победа"
	elif s.game=="shogi" and q.history.size()>=500 and not check:
		q.status="draw";q.winner=-1;q.message="Дзисёги: 500 ходов"
	elif s.game=="xiangqi" and int(q.quiet_plies)>=100:
		q.status="draw";q.winner=-1;q.message="50 ходов каждой стороны без взятия"
	elif q.positions.count(q.positions.back())>=(3 if s.game=="xiangqi" else 4):
		var n:int=q.positions.count(q.positions.back())
		var ix:int=q.positions.size()-2
		var occurrences:=1
		while ix>=0:
			if q.positions[ix]==q.positions.back():occurrences+=1
			if occurrences==mini(n,4):break
			ix-=1
		var cycle_history:Array=_repeat_chases(q,ix) if q.game=="xiangqi" else q.history
		var violation:=_cycle_class(cycle_history,ix,q.game)
		var offender:=0 if violation[0]>violation[1] else (1 if violation[1]>violation[0] else -1)
		if s.game=="xiangqi" and n==3:
			q.message="Троекратный повтор. "+("Игрок %d должен изменить запрещённую последовательность."%(offender+1) if offender>=0 else "Измените последовательность или будет ничья.")
			q.repetition_warning=offender
		else:
			q.winner=1-offender if offender>=0 else -1
			q.status="draw" if q.winner<0 else ("won" if q.winner==0 else "lost")
			q.message="Повтор позиции"
	else:q.message="Шах" if check else "Следующий ход"
	return {"ok":true,"state":q,"error":""}
static func view(s:Dictionary,seat:int=0)->Dictionary:
	var v:=s.duplicate(true);v.erase("seed");v.seat=seat;v.actions=legal_actions(s,seat);return v
static func validate(s:Dictionary)->bool:
	for k in ["game","variant","w","h","board","hands","turn","status","winner","history","positions","difficulty"]:
		if not s.has(k):return false
	if s.game not in ["shogi","dai_shogi","xiangqi"] or s.status not in ["playing","won","lost","draw"]:return false
	var w:=15 if s.game=="dai_shogi" else 9
	var h:=10 if s.game=="xiangqi" else w
	if int(s.w)!=w or int(s.h)!=h or not s.board is Array or s.board.size()!=w*h or int(s.turn) not in [0,1]:return false
	if not s.hands is Array or s.hands.size()!=2 or not s.history is Array or not s.positions is Array or s.positions.size()!=s.history.size()+1:return false
	var used:={}
	var total:=0
	var roles:Array=["K","G","S","L","N","B","R","P","DH","DK"] if s.game=="shogi" else (["K","A","E","H","R","T","P"] if s.game=="xiangqi" else NAMES.keys())
	for p in s.board:
		if p==null:continue
		if not p is Dictionary or int(p.get("side",-1)) not in [0,1] or not roles.has(p.get("role","")) or not p.get("promoted") is bool or not p.has("uid"):return false
		var uid:=int(p.uid)
		if uid<0 or used.has(uid):return false
		used[uid]=true
		if p.promoted:
			var table:=SP if s.game=="shogi" else PROMO
			if table.get(p.get("base",""),"")!=p.role:return false
		elif p.get("base")!=p.role:return false
		total+=1
	for hand in s.hands:
		if not hand is Dictionary:return false
		for r in hand:
			if s.game!="shogi" or r not in ["R","B","G","S","N","L","P"] or int(hand[r])<0 or int(hand[r])>18:return false
			total+=int(hand[r])
	var capacity:=130 if s.game=="dai_shogi" else (40 if s.game=="shogi" else 32)
	if total>capacity or (s.game=="shogi" and not s.has("problem") and total!=40):return false
	if int(s.get("impasse_offer",-1))<0 and s.positions.back()!=_key(s):return false
	return true

static func _value(r:String)->int:
	return {"K":10000,"CP":5000,"FK":1200,"LN":1500,"HF":1100,"SE":1100,"DK":900,"DH":850,"R":700,"B":650,"T":550,"H":350,"G":320,"S":280,"N":230,"P":90}.get(r,210)
static func _evaluate(s:Dictionary,side:int)->float:
	var score:=0.
	for i in s.board.size():
		var p=s.board[i]
		if p==null:continue
		var position:=_xy(s,i)
		var val:=float(_value(p.role))+float(int(s.h)-1-position.y if p.side==0 else position.y)*1.5
		score+=val if p.side==side else -val
	for p in range(2):
		for r in s.hands[p]:score+=_value(r)*int(s.hands[p][r])*(1 if p==side else -1)
	return score
static func ai_action(observation:Dictionary,seed:int)->Dictionary:
	var s:=observation
	if s.actions.is_empty():return {}
	var side:=int(s.turn)
	var rng:=RandomNumberGenerator.new();rng.seed=seed
	var rated:Array=[]
	for a in s.actions:
		if a.type=="declare_impasse" and _declaration(s,side)>=31:return a
		if a.type=="accept_impasse" and _impasse_points(s)[side]>=24:return a
		if a.type not in ["move","drop"]:continue
		var q:=_put(s,a,side)
		var tactical:=_evaluate(q,side)+rng.randf()*6
		if _royals(q,1-side).is_empty():tactical+=100000.
		if s.game!="dai_shogi" and _check(q,1-side):
			tactical+=20.
			if _legal(q,1-side,true,true).is_empty():tactical+=100000.
		rated.append({"action":a,"s":q,"value":tactical})
	rated.sort_custom(func(a,b):return a.value>b.value)
	if rated.is_empty():return s.actions.back()
	var best:Dictionary=rated[0].action
	var val:=-INF
	for x in rated.slice(0,mini(4+int(s.difficulty)*3,rated.size())):
		var reply:=INF
		if x.value>50000.:return x.action
		if int(s.difficulty)>1:
			for a in _legal(x.s,1-side):
				reply=minf(reply,_evaluate(_put(x.s,a,1-side),side))
		if reply==INF:reply=x.value+100
		var score:float=x.value*.4+reply*.6
		if score>val:val=score;best=x.action
	return best


# Dai has one or two royals; a mere attack on either is not a threat to
# capture BOTH on a single action. Use actual compound routes.
static func _can_take_royals(s:Dictionary,attacker:int,victim:int)->bool:
	var targets:=_royals(s,victim)
	for i in s.board.size():
		if s.board[i]==null or s.board[i].side!=attacker:continue
		for a in raw(s,i):
			var captures:=true
			for r in targets:
				if r!=int(a.to) and r!=int(a.via):captures=false
			if captures:return true
	return false

# Identify persistent concrete victim IDs, not coordinate equality. Captures
# that lose the attacking piece to an immediate lawful recapture are treated
# as exchanges; kings and pawns cannot create forbidden chase; never crossed
# enemy pawns are exempt. Check is tracked independently with higher priority.
static func _can_capture(s:Dictionary,src:int,dst:int,side:int)->bool:
	for a in raw(s,src):
		if int(a.to)==dst and not _check(_put(s,a,side),side):return true
	return false

static func _threats(s:Dictionary,side:int)->Array:
	var out:Array=[]
	for i in s.board.size():
		var p=s.board[i]
		if p==null or int(p.side)!=side:continue
		for a in raw(s,i):
			var victim=s.board[a.to]
			if victim==null or int(victim.side)==side or victim.role=="K":continue
			var y:=_xy(s,int(a.to)).y
			if victim.role=="P" and (y>=5 if int(victim.side)==0 else y<=4):continue
			var continuation:=_put(s,a,side)
			if _check(continuation,side):continue
			var rooted:=false
			# A cancelled attacker's source square must not become a fictitious
			# cannon screen. WXF diagrams 40/41 distinguish the remaining
			# real advisor screen from a rook's blocked line of recapture.
			for j in continuation.board.size():
				var defender=continuation.board[j]
				if defender==null or int(defender.side)==side:continue
				var options:=raw(continuation,j)
				for defend in options:
					if int(defend.to)==int(a.to) and not _check(_put(continuation,defend,1-side),1-side):
						rooted=true;break
				if rooted:break
			var reciprocal:=_can_capture(s,int(a.to),i,1-side) if p.role==victim.role else false
			# More valuable victims are worth taking despite recapture;
			# same-type legal reciprocal exchanges are not a chase.
			var ranks:={"P":1,"A":2,"E":2,"H":4,"T":4,"R":9,"K":99}
			var valuable:bool=int(ranks[victim.role])>int(ranks[p.role])
			var forbidden:bool=p.role not in ["K","P"] and (not rooted or valuable)
			if p.role==victim.role:forbidden=p.role not in ["K","P"] and not reciprocal and not rooted
			# WXF Chapter 5 diagrams 39–41: a chariot occupying the leg
			# of an opposing horse directed at its own general is pinned.
			# Its potential capture of that same horse is not a chase.
			if p.role=="R" and victim.role=="H":
				for king in _royals(s,side):
					var d:=_xy(s,king)-_xy(s,int(a.to))
					if (absi(d.x)==2 and absi(d.y)==1) or (absi(d.x)==1 and absi(d.y)==2):
						var leg:=_xy(s,int(a.to))+Vector2i(signi(d.x),0) if absi(d.x)==2 else _xy(s,int(a.to))+Vector2i(0,signi(d.y))
						if _idx(s,leg)==i:forbidden=false
			out.append({"attacker":int(p.get("uid",i)),"victim":int(victim.get("uid",a.to)),"forbidden":forbidden,"rooted":rooted,"role":p.role,"target_role":victim.role})
	return out

# Independently reconstruct only the reversible loop, using public piece
# identity. A repeated position cannot span an irreversible capture or
# forward soldier advance. Each chase requires a response that actually
# removes the particular legal, profitable capture.
static func _repeat_chases(s:Dictionary,start:int)->Array:
	var history:Array=s.history.duplicate(true)
	var snapshots:Array=[s]
	var cursor:=s.duplicate()
	cursor.board=s.board.duplicate()
	for j in range(history.size()-1,start-1,-1):
		var a:Dictionary=history[j].action
		var prev:=cursor.duplicate()
		prev.board=cursor.board.duplicate()
		prev.board[int(a.from)]=prev.board[int(a.to)]
		prev.board[int(a.to)]=null
		prev.turn=int(history[j].side)
		snapshots.push_front(prev)
		cursor=prev
	var next_round:=_put(s,history[start].action,int(s.turn))
	for j in range(start,history.size()):
		var e:Dictionary=history[j]
		if e.check:continue
		var after_move:Dictionary=snapshots[j-start+1]
		var after_reply:Dictionary=snapshots[j-start+2] if j+1<history.size() else next_round
		var replies:=_threats(after_reply,int(e.side))
		var chased:Array=[]
		for t in _threats(after_move,int(e.side)):
			if not t.forbidden:continue
			var still_available:=replies.any(func(other):return other.attacker==t.attacker and other.victim==t.victim and other.forbidden)
			if not still_available and not chased.has(t.victim):chased.append(t.victim)
		e.chase=chased
	return history

static func _cycle_class(history:Array,start:int,game:String)->Array[int]:
	var all:=[true,true]
	var targets:Array=[null,null]
	for n in range(start,history.size()):
		var e:Dictionary=history[n];var seat:=int(e.side)
		all[seat]=all[seat] and bool(e.check)
		if game!="xiangqi":continue
		var ids:Array=e.get("chase",[])
		if targets[seat]==null:targets[seat]=ids.duplicate()
		else:targets[seat]=targets[seat].filter(func(id):return ids.has(id))
	# All-check > all-chase; alternation, different victims, king/pawn,
	# equal violations and purely idle repeats are allowed/drawn.
	return [2 if all[0] else (1 if targets[0]!=null and not targets[0].is_empty() else 0),2 if all[1] else (1 if targets[1]!=null and not targets[1].is_empty() else 0)]

static func suggest(state:Dictionary,seat:int=0)->Dictionary:
	# Common Work.hint accepts canonical state and seat. The trusted adapter
	# derives the same public observation used by opponent search.
	return ai_action(view(state,seat),int(state.history.size())+137)


# Japan Shogi Association rules article 9, current 31-point declaration:
# king inside enemy camp, no check, >=10 other pieces inside camp;
# only camp pieces + pieces in hand count.
static func _declaration(s:Dictionary,side:int)->int:
	var king:=_royals(s,side)
	if king.size()!=1 or not _zone(s,king[0],side) or _check(s,side):return -1
	var count:=0
	var points:=0
	for i in s.board.size():
		var p=s.board[i]
		if p==null or int(p.side)!=side or p.role=="K" or not _zone(s,i,side):continue
		count+=1;points+=5 if p.base in ["R","B"] else 1
	if count<10:return -1
	for r in s.hands[side]:points+=int(s.hands[side][r])*(5 if r in ["R","B"] else 1)
	return points
static func _problem(s:Dictionary,id:String)->void:
	var setup:Array=[]
	var solution:Dictionary={}
	var text:=""
	if s.game=="shogi" and id=="promote":
		setup=[[76,"K",0],[4,"K",1],[9,"P",0]]
		solution={"from":9,"to":0,"via":-1,"promote":true}
		text="Проведите пешку на последнюю горизонталь: переворот обязателен."
	elif s.game=="dai_shogi" and id=="double_capture":
		setup=[[224,"K",0],[0,"K",1],[112,"LN",0],[97,"P",1],[82,"P",1]]
		solution={"from":112,"to":82,"via":97}
		text="Лев должен взять обе пешки за один ход."
	elif s.game=="dai_shogi" and id=="horned_falcon":
		setup=[[224,"K",0],[0,"K",1],[112,"HF",0,"DH"],[97,"P",1],[82,"P",1]]
		solution={"from":112,"to":82,"via":97}
		text="Рогатый сокол: возьмите обе фигуры прямо вперёд."
	elif s.game=="dai_shogi" and id=="soaring_eagle":
		setup=[[224,"K",0],[0,"K",1],[112,"SE",0,"DK"],[96,"P",1],[80,"P",1]]
		solution={"from":112,"to":80,"via":96}
		text="Парящий орёл: двукратное взятие по передней диагонали."
	elif s.game=="dai_shogi" and id=="prince":
		setup=[[224,"K",0],[0,"K",1],[82,"DE",0]]
		solution={"from":82,"to":67,"via":-1,"promote":true}
		text="Войдите слоном в зону превращения и получите наследного принца."
	elif s.game=="dai_shogi" and id=="royal_finish":
		setup=[[224,"K",0],[0,"K",1],[16,"CP",1,"DE"],[32,"LN",0]]
		solution={"from":32,"to":0,"via":16}
		text="У противника два королевских лица: захватите обоих за один ход."
	elif s.game=="xiangqi" and id=="screen":
		setup=[[85,"K",0],[4,"K",1],[49,"P",0],[45,"T",0],[36,"P",0],[18,"R",1]]
		solution={"from":45,"to":18,"via":-1}
		text="Возьмите вражескую колесницу пушкой через один экран."
	if setup.is_empty():return
	s.board.fill(null)
	s.hands=[{},{}]
	for item in setup:
		var p:=piece(item[1],item[2],item.size()>3,item[3] if item.size()>3 else "");p.uid=item[0];s.board[item[0]]=p
	s.problem={"id":id,"solutions":[_id(solution)]}
	s.message=text


static func _impasse_eligible(s:Dictionary)->bool:
	var entered:=false
	for side in range(2):
		var k:=_royals(s,side)
		if k.size()!=1 or _check(s,side):return false
		if _zone(s,k[0],side):entered=true
	return entered

static func _impasse_points(s:Dictionary)->Array:
	var total:=[0,0]
	for p in s.board:
		if p!=null and p.role!="K":total[int(p.side)]+=5 if p.base in ["R","B"] else 1
	for side in range(2):
		for r in s.hands[side]:
			total[side]+=int(s.hands[side][r])*(5 if r in ["R","B"] else 1)
	return total





static func _coord(s:Dictionary,index:int)->String:
	var p:=_xy(s,index)
	if s.game=="xiangqi":return char(97+p.x)+str(int(s.h)-1-p.y)
	return str(int(s.w)-p.x)+char(97+p.y)
