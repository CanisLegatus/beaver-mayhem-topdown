extends RefCounted
const Book=preload("res://scripts/dossier/shell.gd")
const Jobs=preload("res://scripts/jobs/catalog.gd")
const TABS={"stories":"Разговоры","assignments":"Поручения","work":"Работа","case":"Расследование"}
const KINDS={"defend":"Защитить район","recover":"Помочь вернуть район","sabotage":"Вывести штаб из строя","repair":"Починить укрепление","build":"Помочь со стройкой","supply":"Сопроводить груз","witness":"Разыскать свидетеля"}
static func build(view)->void:
 var g=view.game
 var page:String=view.dossier_state.get("journal_section","stories")
 # Retain old saves with meaningful case notes. An empty retired lead system
 # must not advertise a new quest to every Metropolis player.
 var sections:Array=TABS.keys()
 var visible_case:bool=g.level.model.investigation.journal.keys().any(func(id):return not str(id).begins_with("paper-"))
 if not visible_case:sections.erase("case")
 if not sections.has(page):page="stories"
 view.title("Журнал")
 var index=0
 var step:=int(912/sections.size())
 for key:String in sections:
  var btn=view.button(view.panel,TABS[key],Vector2(28+index*step,70),Vector2(step-10,47),func():
   view.dossier_state.journal_section=key;view.journal())
  btn.name="Journal_"+key
  if page==key:btn.add_theme_stylebox_override("normal",Book.box(Color("34473d"),Book.GOLD))
  index+=1
 var list=view.scroll_column(Rect2(28,140,902,311),12)
 match page:
  "stories":
   var s=g.social_dialogue;var seen:Dictionary={}
   for i in range(s.order.size()-1,-1,-1):
    var row:Array=s.history.get(s.order[i],[])
    for j in range(row.size()-1,-1,-1):
     if seen.has(row[j]) or not s.replies.has(row[j]):continue
     seen[row[j]]=true
     var r:Dictionary=s.replies[row[j]]
     var heading=view.scroll_text(list,str(r.get("prompt_ru",s.topics.get(r.topic_id,{}).get("label_ru","Разговор"))),20);heading.modulate=Book.GOLD
     view.scroll_text(list,r.text_ru,18)
   if not s.read.is_empty():
    for zone in s.district_rows.values():
     for id in zone:
      if not s.read.has(id):continue
      var row:Dictionary=zone[id]
      var heading=view.scroll_text(list,row.title,20);heading.modulate=Book.GOLD
      view.scroll_text(list,row.speaker_name,16)
      view.scroll_text(list,row.text,18)
   if seen.is_empty() and s.read.is_empty():view.scroll_text(list,"Вы пока ни о чём не расспрашивали жителей. Услышанные ответы появятся здесь.")
  "assignments":
   var s=g.strategy.state
   var any:=false
   for id in s.contracts.accepted:
    var job=s.contracts.accepted[id]
    if s.rewards.has("contract-"+id):continue
    any=true
    view.scroll_text(list,"%s · %s"%[KINDS.get(job.kind,"Поручение"),s.place(job.territory)],21)
    view.scroll_text(list,"Оплата после выполнения: $%d"%job.reward,17)
   if not any:view.scroll_text(list,"Активных поручений нет. Их выдают в администрации района.")
   view.button(view.panel,"Карта районов",Vector2(28,470),Vector2(228,50),view.strategy_menu.bind("territory"))
  "work":
   var b=g.work_board
   var id:String=b.contract.get("id",b.offer)
   if id.is_empty():view.scroll_text(list,"Вы пока не выбрали работу. На доске объявлений указаны условия и ближайшая станция метро.")
   else:
    view.scroll_text(list,Jobs.title(id),24)
    view.scroll_text(list,"Смена началась" if not b.contract.is_empty() else "Вакансия выбрана: доберитесь до рабочего места.",18)
   view.button(view.panel,"Открыть доску",Vector2(28,470),Vector2(228,50),func():g.mode="paused";b.open())
  "case":
   var data=g.level.model.investigation
   var any:=false
   for id:String in data.journal:
    if id.begins_with("paper-"):continue
    any=true;var e:Dictionary=data.journal[id]
    view.scroll_text(list,e.text,19)
   if not any:view.scroll_text(list,"Записей нет.")
 view.return_button()
