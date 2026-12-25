extends RefCounted
## Translation of complete news event templates. Saved event text is never
## altered. Captured entity IDs, names, locations and quantities stay intact.
const FACTIONS={"beaver":"Бобры","redneck":"Лесорубы","spacex":"SpaceX","outcast":"Изгои","neutral":"Нейтралы","player":"Игрок","bandits":"Бандиты"}
const TREATIES={"Non-Aggression":"договор о ненападении","Trade":"торговое соглашение","Military Access":"договор о проходе","Alliance":"союз","Joint Operation":"договор о совместной операции","Ceasefire":"перемирие"}
const BUILDINGS={"fort":"укрепление","barracks":"казармы","workshop":"мастерскую","resource":"добывающий комплекс","technology":"лабораторию"}
const CONTRACTS={"defend":"защита района","recover":"возвращение района","repair":"ремонт","build":"стройка","sabotage":"диверсия","supply":"снабжение","witness":"поиск свидетеля"}
const VEHICLES={"Logging supply truck":"лесовоз снабжения","Lumberjack troop truck":"транспорт лесорубов","Timber supply truck":"грузовик снабжения","Beaver log armored carrier":"броневик бобров"}
const OUTCOMES={"Defenders held":"защитники удержали позиции","Army lost in transit":"войско потеряно в пути","Territory captured":"район захвачен","Reinforced friendly territory":"союзный район усилен","Convoy escaped":"конвой ушёл","Reinforcement route timed out":"время маршрута подкрепления истекло","Reserves delivered":"резервы доставлены","Reserves recalled":"резервы отозваны","Convoy defended":"конвой защищён","Custody seized":"цель взята под контроль","Camp lost":"лагерь потерян","Retreat lost":"отряд потерян при отходе"}
const LEADERS={"musk":"Маск","elder":"Старейшина","raskolnikov":"Раскольников","outcast_leader":"Предводитель изгоев","keeper":"Хранитель","Trump":"Трамп"}
const SERVICES={"tavern":"таверна","armory":"оружейная","workshop":"мастерская","shop":"магазин"}
const FIXED={
 "The Roadster returned: more woodland paperwork is required.":"Родстер вернулся: нужны дополнительные документы.",
 "The Roadster deal was completed. The sandbox continues.":"Сделка с Родстером завершена. Свободная игра продолжается.",
 "Legacy supply convoy has no permitted route":"У старого конвоя нет разрешённого маршрута.",
 "Convoy aborted: no permitted road remains":"Конвой отменён: доступных дорог нет.",
 "Supply delivery aborted: recipient changed allegiance":"Доставка прервана: район сменил владельца.",
 "Legacy custody transport has no available asset; target and escorts remain at saved position":"Транспорт для перевозки недоступен. Цель и сопровождающие на сохранённой позиции.",
 "Great Beaver Dam completed.":"Великая бобровая плотина построена.",
 "Save migrated to 3x3 provinces; surviving forces and permanent progress retained.":"Сохранение перенесено на районы размером 3×3 сектора; уцелевшие войска и постоянный прогресс сохранены."
}
# Each expression consumes the entire source sentence. Arguments in captions
# are fed through only the field's own dictionary, never word replacement.
const RULES=[
 ["([0-9]+) provinces established\\. Each province contains ([0-9]+)x([0-9]+) chunks and a central headquarters\\.","Создано районов: %s. В каждом — %s×%s секторов и центральный штаб.",["","",""]],
 ["Player signed (.+) with (.+)","Игрок заключил %s · фракция «%s».",["treaty","faction"]],
 ["(.+) repaired a fort at (.+)","«%s»: отремонтировано укрепление · %s.",["faction","place"]],
 ["(.+) prepares an assault on (.+)","«%s»: подготовка штурма · %s.",["faction","place"]],
 ["(.+) completed (.+) at (.+)","«%s» построили %s · %s.",["faction","building","place"]],
 ["(.+) lost an army in transit","«%s»: войско потеряно в пути.",["faction"]],
 ["(.+) attacks (.+)","«%s» атакуют · %s.",["faction","place"]],
 ["(.+): (.+) at (.+)","«%s»: %s · %s.",["faction","outcome","place"]],
 ["(.+) captured (.+) from (.+)","%s захватили %s у %s.",["faction","place","faction"]],
 ["(.+) reached technology ([0-9]+)","«%s»: достигнут уровень технологий %s.",["faction",""]],
 ["(.+) and (.+) signed (.+)","«%s» и «%s» заключили %s.",["faction","faction","treaty"]],
 ["(.+) delivered Trump to (.+)","«%s»: Трамп доставлен в район %s.",["faction","place"]],
 ["(.+) begins a protected Trump convoy to (.+)","«%s»: конвой с Трампом под охраной отправился в %s.",["faction","place"]],
 ["(.+) requests reserves at (.+)","«%s»: запрошены резервы · %s.",["faction","place"]],
 ["(.+) sends ([0-9]+) soldiers by truck from (.+) to (.+)","«%s» отправляют бойцов на транспорте: %s. Маршрут: %s → %s.",["faction","","place","place"]],
 ["(.+) recalled delayed reserves for (.+)","«%s»: отозваны задержавшиеся резервы · %s.",["faction","place"]],
 ["(.+) delivered ([0-9]+) reserves at the edge of (.+)","«%s»: доставлено бойцов к границе района — %s · %s.",["faction","","place"]],
 ["(.+) secured (.+)","«%s» закрепились в районе %s.",["faction","place"]],
 ["(.+) dispatched supplies to (.+)","«%s»: направлен конвой снабжения · %s.",["faction","place"]],
 ["A supply convoy was seized by (.+) in (.+)","Конвой снабжения захвачен фракцией «%s» · %s.",["faction","place"]],
 ["Supplies lost after occupation of (.+)","Припасы потеряны после оккупации района %s.",["place"]],
 ["(.+) delivered supplies to (.+)","«%s»: припасы доставлены · %s.",["faction","place"]],
 ["(.+) accepted a temporary ceasefire under pressure","«%s» согласились на временное перемирие под давлением.",["faction"]],
 ["Infrastructure sabotaged at (.+)","Инфраструктура выведена из строя · %s.",["place"]],
 ["(.+) sends a road interception force against Trump's convoy","«%s»: отправлен отряд для перехвата конвоя Трампа.",["faction"]],
 ["(.+) failed to intercept the convoy","«%s» не смогли перехватить конвой.",["faction"]],
 ["(.+) intercepted the convoy and took custody of Trump","«%s» перехватили конвой; Трамп взят под контроль.",["faction"]],
 ["Player attacks the headquarters of (.+)","Игрок атакует штаб · %s.",["place"]],
 ["(.+) took custody of Trump at (.+)","«%s»: Трамп взят под контроль · %s.",["faction","place"]],
 ["(.+) now works at (.+) ([a-z_]+)","%s теперь работает: %s · %s.",["","place","service"]],
 ["Fort breached at (.+)","Прорыв укрепления · %s.",["place"]],
 ["(.+) delivered Trump by existing fleet vehicle","«%s»: Трамп доставлен на имеющемся транспорте.",["faction"]],
 ["(.+) could not find an exit; remaining passengers are returning","Транспорт %s не нашёл выезда; оставшиеся пассажиры возвращаются.",[""]],
 ["([a-z]+) (.+) destroyed; shipment lost","«%s»: транспорт %s уничтожен; груз потерян.",["faction","vehicle"]],
 ["(.+) marches with (.+) toward (.+)","%s идёт с войском фракции «%s» к району %s.",["leader","faction","place"]],
 ["Residents evacuated from (.+) to (.+)","Жители эвакуированы: %s → %s.",["place","place"]],
 ["(.+) registered at the refugee quarters of (.+)","%s зарегистрирован в пункте для беженцев · %s.",["","place"]],
 ["(.+) launches a custody operation at (.+)","«%s»: начата операция по захвату цели · %s.",["faction","place"]],
 ["Contract completed: (.+) at (.+)","Поручение выполнено: %s · %s.",["contract","place"]]
]
static var _compiled:Array[RegEx]=[]
static var _cache:Dictionary={}

static func _field(value:String,kind:String)->String:
 match kind:
  "faction":return FACTIONS.get(value,value)
  "treaty":return TREATIES.get(value,value)
  "building":return BUILDINGS.get(value,value)
  "contract":return CONTRACTS.get(value,value)
  "vehicle":return VEHICLES.get(value,value)
  "outcome":return OUTCOMES.get(value,value)
  "leader":return LEADERS.get(value,value)
  "service":return SERVICES.get(value,value)
  "place":return value.replace(" · province "," · район ") if value!="Border wilderness" else "Нейтральное кольцо"
 return value

static func translate(value:String)->String:
 if FIXED.has(value):return FIXED[value]
 if _cache.has(value):return _cache[value]
 if _compiled.is_empty():
  for rule in RULES:
   var pattern:=RegEx.new()
   pattern.compile("^"+str(rule[0])+"$")
   _compiled.append(pattern)
 var localized:=value
 for i in RULES.size():
  var match_result:=_compiled[i].search(value)
  if match_result==null:continue
  var args:Array[String]=[]
  var types:Array=RULES[i][2]
  # Bare faction templates only apply to known factions. Unknown sentences
  # must remain intact rather than acquiring mixed-language substitutions.
  var valid:=true
  for j in types.size():
   var source:=match_result.get_string(j+1)
   if (types[j]=="faction" and not FACTIONS.has(source)) or (types[j]=="outcome" and not OUTCOMES.has(source)):valid=false;break
   args.append(_field(source,types[j]))
  if not valid:continue
  localized=str(RULES[i][1])%args
  break
 if _cache.size()>=256:_cache.clear()
 _cache[value]=localized
 return localized
