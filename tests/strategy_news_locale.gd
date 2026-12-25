extends SceneTree
const Locale=preload("res://scripts/strategy/news_locale.gd")
const SAMPLES={
 "49 provinces established. Each province contains 3x3 chunks and a central headquarters.":"Создано районов: 49. В каждом — 3×3 секторов и центральный штаб.",
 "Player signed Alliance with spacex":"Игрок заключил союз · фракция «SpaceX».",
 "beaver repaired a fort at zone-1-2":"«Бобры»: отремонтировано укрепление · zone-1-2.",
 "redneck prepares an assault on zone-1-2":"«Лесорубы»: подготовка штурма · zone-1-2.",
 "beaver completed fort at Beaver Hill · province 2/3":"«Бобры» построили укрепление · Beaver Hill · район 2/3.",
 "redneck lost an army in transit":"«Лесорубы»: войско потеряно в пути.",
 "spacex attacks Solar Park · province 1/2":"«SpaceX» атакуют · Solar Park · район 1/2.",
 "beaver: Defenders held at zone-1-2":"«Бобры»: защитники удержали позиции · zone-1-2.",
 "beaver captured Hollow · province 1/2 from spacex":"Бобры захватили Hollow · район 1/2 у SpaceX.",
 "spacex reached technology 3":"«SpaceX»: достигнут уровень технологий 3.",
 "beaver and spacex signed Trade":"«Бобры» и «SpaceX» заключили торговое соглашение.",
 "beaver delivered Trump to zone-2-2":"«Бобры»: Трамп доставлен в район zone-2-2.",
 "beaver begins a protected Trump convoy to Elm · province 1/2":"«Бобры»: конвой с Трампом под охраной отправился в Elm · район 1/2.",
 "outcast requests reserves at Elm · province 1/2":"«Изгои»: запрошены резервы · Elm · район 1/2.",
 "beaver sends 14 soldiers by truck from Lake · province 2/3 to Elm · province 1/2":"«Бобры» отправляют бойцов на транспорте: 14. Маршрут: Lake · район 2/3 → Elm · район 1/2.",
 "beaver recalled delayed reserves for zone-2-1":"«Бобры»: отозваны задержавшиеся резервы · zone-2-1.",
 "spacex delivered 3 reserves at the edge of zone-5-7":"«SpaceX»: доставлено бойцов к границе района — 3 · zone-5-7.",
 "redneck secured zone-2-4":"«Лесорубы» закрепились в районе zone-2-4.",
 "beaver dispatched supplies to zone-2-4":"«Бобры»: направлен конвой снабжения · zone-2-4.",
 "A supply convoy was seized by beaver in zone-2-4":"Конвой снабжения захвачен фракцией «Бобры» · zone-2-4.",
 "Supplies lost after occupation of zone-2-4":"Припасы потеряны после оккупации района zone-2-4.",
 "beaver delivered supplies to zone-2-4":"«Бобры»: припасы доставлены · zone-2-4.",
 "outcast accepted a temporary ceasefire under pressure":"«Изгои» согласились на временное перемирие под давлением.",
 "Infrastructure sabotaged at zone-2-4":"Инфраструктура выведена из строя · zone-2-4.",
 "beaver sends a road interception force against Trump's convoy":"«Бобры»: отправлен отряд для перехвата конвоя Трампа.",
 "beaver failed to intercept the convoy":"«Бобры» не смогли перехватить конвой.",
 "redneck intercepted the convoy and took custody of Trump":"«Лесорубы» перехватили конвой; Трамп взят под контроль.",
 "Player attacks the headquarters of zone-2-4":"Игрок атакует штаб · zone-2-4.",
 "redneck took custody of Trump at zone-2-4":"«Лесорубы»: Трамп взят под контроль · zone-2-4.",
 "Андрей Петров now works at Maple Street · province 1/2 tavern":"Андрей Петров теперь работает: Maple Street · район 1/2 · таверна.",
 "Fort breached at zone-2-4":"Прорыв укрепления · zone-2-4.",
 "beaver delivered Trump by existing fleet vehicle":"«Бобры»: Трамп доставлен на имеющемся транспорте.",
 "vehicle-123 could not find an exit; remaining passengers are returning":"Транспорт vehicle-123 не нашёл выезда; оставшиеся пассажиры возвращаются.",
 "beaver Beaver log armored carrier destroyed; shipment lost":"«Бобры»: транспорт броневик бобров уничтожен; груз потерян.",
 "musk marches with spacex toward zone-2-4":"Маск идёт с войском фракции «SpaceX» к району zone-2-4.",
 "Residents evacuated from Oak · province 1/2 to Dam · province 2/2":"Жители эвакуированы: Oak · район 1/2 → Dam · район 2/2.",
 "Алиса registered at the refugee quarters of Oak · province 1/2":"Алиса зарегистрирован в пункте для беженцев · Oak · район 1/2.",
 "beaver launches a custody operation at zone-2-4":"«Бобры»: начата операция по захвату цели · zone-2-4.",
 "Contract completed: defend at zone-2-4":"Поручение выполнено: защита района · zone-2-4.",
 "Неизвестный event with beaver-province":"Неизвестный event with beaver-province",
 "unknown captured province from unknown":"unknown captured province from unknown",
 "Изгои появились на нейтральном фронтире.":"Изгои появились на нейтральном фронтире.",
 "Полиция: экипаж из 2 сотрудников выехал на вызов.":"Полиция: экипаж из 2 сотрудников выехал на вызов.",
 "Метро: объявлен розыск, станции фракции приведены в готовность.":"Метро: объявлен розыск, станции фракции приведены в готовность."
}
func _initialize()->void:
 var failures=0
 var count=0
 for value:String in SAMPLES:
  count+=1
  if Locale.translate(value)!=SAMPLES[value]:
   failures+=1;printerr("FAIL NEWS: ",value," → ",Locale.translate(value))
 for key in Locale.FIXED:
  count+=1
  if Locale.translate(key)!=Locale.FIXED[key]:failures+=1
 print("Strategy news exact templates: ",count-failures,"/",count)
 quit(int(failures>0))
