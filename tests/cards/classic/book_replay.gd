extends SceneTree
# Regenerates the annotated exercise only; all action IDs replay on real rules.
const P=preload("res://scripts/cards/classic/provider.gd")
func _zone(id:String)->String:
	if id=="stock":return "талон"
	if id=="waste":return "сброс"
	if id=="tableau":return "стол"
	if id.begins_with("t"):return "К"+str(int(id.substr(1))+1)
	if id.begins_with("c"):return "Я"+str(int(id.substr(1))+1)
	return "база "+["♠","♥","♣","♦"][int(id.substr(1))]
func _initialize():
	for info in P.games():
		var v=info.variants[0].id;var path="res://assets/books/cards/"+str(info.id)+".json"
		var b=JSON.parse_string(FileAccess.get_file_as_string(path))
		var s=P.new_game(info.id,v,17,{"mode":"solvable"});var steps=s.certificate.steps
		var chapter={"id":"replay_17","title":"Практикум: одна партия от раздачи до победы","pages":[]}
		var expected=104 if info.id=="spider" else 52
		var intro="Выберите «Решаемый», вариант «%s», номер 17. Это не условная задачка: ниже разобраны все %d действий именно этой партии. Колонны К1, К2… считаются слева; Я — свободная ячейка. Сделайте ход сами, потом сверьтесь с записью. Если ошиблись, вернитесь к предыдущему ходу, не раздавайте новую колоду."%[info.variants[0].title,steps.size()]
		chapter.pages.append({"text":intro,"examples":[]})
		var lines=[];var ex=[];var i=0
		for aid in steps:
			var a={}
			for act in P.legal_actions(s):
				if act.id==aid:a=act;break
			if a.is_empty():push_error("broken exercise "+aid);quit(1);return
			if i%10==0:
				lines.clear();ex=[]
				var zones=[]
				for z in P.view(s).zones:
					if z.id!=a.from and z.id!=a.to:continue
					var cards=z.display_cards.slice(maxi(0,z.cards.size()-8))
					var h=[]
					for j in cards.size():
						if cards[j]<0:h.append(j)
					zones.append({"id":z.id,"label":_zone(z.id),"cards":cards,"face_down":h})
				if not zones.is_empty():ex=[{"title":"Перед ходом "+str(i+1),"zones":zones,"caption":"Доступный край показан последним; в длинных рядах видны последние восемь карт. Рубашка не раскрывает достоинство карты."}]
			match a.type:
				"deal":lines.append("%d. Раздайте по карте на десять занятых колонн."%(i+1))
				"recycle":lines.append("%d. Переверните сброс: %d карт снова в талоне, порядок сохранён."%[i+1,a.count])
				"draw":lines.append("%d. Откройте талон (%d) в сброс."%[i+1,a.count])
				"move":
					var c=P._name(s,a.card)
					lines.append("%d. %s%s: %s → %s."%[i+1,c," с хвостом (%d)"%a.count if a.count>1 else "",_zone(a.from),_zone(a.to)])
			var result=P.apply_action(s,a)
			if not result.ok:quit(1);return
			s=result.state;i+=1
			if i%10==0 or i==steps.size():
				lines.append("Проверка после хода %d: на базах %d из %d."%[i,s.score,expected])
				chapter.pages.append({"text":"\n".join(lines),"examples":ex})
		if s.status!="won":quit(1);return
		for j in range(b.chapters.size()-1,-1,-1):
			if b.chapters[j].id=="replay_17":b.chapters.remove_at(j)
		b.chapters.insert(b.chapters.size()-1,chapter)
		FileAccess.open(path,FileAccess.WRITE).store_string(JSON.stringify(b," ",false)+"\n")
		print(info.id,": ",i," moves, ",chapter.pages.size()," pages")
	quit()

