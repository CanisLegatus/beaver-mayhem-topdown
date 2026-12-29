# v0.10.7 — Performance Update

## 0.40.0 · Игры разума

- 17 карточных игр и 18 книг: классические и дополнительные пасьянсы, вист, бридж, преферанс, покер и разновидности дурака. Карты на физических столах, партии и позиция чтения сохраняются.
- 21 интеллектуальная и инженерная игра: пространственные кубики, механические и логические головоломки, сёги, дай сёги, сянци, цифровая электроника, машина Тьюринга, программируемый робот и домино. Физические объекты и 21 учебник доступны из шкафа сторожки; игры можно отложить и продолжить.
- Книги можно осматривать, брать и перелистывать жестами; новые учебники содержат проверяемые интерактивные упражнения и иллюстрации. Сохранены существующая 24-минутная смена и базовые механики сторожки.
- Android ARM64 включает YaneuraOu и Fairy-Stockfish с открытыми классическими оценками, а также существующие Stockfish, KataGo и FoolFish. Архивы GPL-исходников прилагаются для соблюдения лицензий; скачивать их для игры не нужно.
- 11 финальных Godot QA jobs и отдельный ARM64 preview export прошли перед релизной интеграцией. Физические Android-устройства ещё не проверены; частота кадров и звук требуют плейтеста.

## 0.39.0 · Долгая вахта

- Новая смена сторожки длится 24 минуты активной игры, с 20:00 до 09:00. Интенсивность сохраняется: скрытые типы ночи теперь дают 3–6, 8–12, 14–18 и 20–24 воров включая волну. Ночь по-прежнему завершается только ручным чек-аутом. Усталость пропорционально растянута, ранее сохранённые смены и Копатель 2000 сохраняют старую длительность.
- Корректно сохраняются поздние доставки, радиоволны, расчёты P.E.S.T. и начисления за перехват; границы сохранения обновлены для 24 минут.
- Автовыбегание Жучки от 90% сытости, нижние пороги сохранены. Исправлена геометрия головы Жучки и закрыты щели между брёвнами стен.
- Кнопка фонаря компактная, круглая, с изображением и зарядом; скрывается в карточных играх без выключения света. Прогрев охватывает включённые и выключенные внешние/внутренние фонари, ночные и влажные ракурсы.
- Убраны лишние синхронизации, обновления неподвижной камеры и геометрические подмеши фонаря объединены без изменения треугольников, UV, материалов и отдельных прозрачных линз. Нативное разрешение, свет и тени сохранены. Фризы на физическом Poco требуют повторного плейтеста.
- Проверены 10 000 расписаний с новыми бюджетами, точный таймер и сохранение, поздняя волна, выплаты и заказы. APK выпускается в быстром профиле smoke.

## 0.38.0 · Свет в ночи

- Добавлен физический фонарь TAIGA с направленным светом и настоящими тенями. Заряд на 60 секунд фактического света, до трёх запасных аккумуляторов на полке, ручная замена без суммирования заряда. Фонарь и ружьё взаимоисключающие.
- Заказ аккумуляторов у курьера, осмотр, доставка и претензии работают с существующей системой снабжения. Максимальный заказ вмещает 44 предмета.
- Исправлено застревание после ремонта электросети: игрок возвращается к прежней физической позиции и взгляду, а не к столу.
- Новый полноэкранный анимированный экран подготовки смены по авторскому референсу. Процент — реальные завершённые проходы прогрева, без искусственной задержки.
- Расширен прогрев ночных ракурсов, включая все фонари, дождь, мокрые поверхности, грозу, фонарик, енотов, P.E.S.T. и аккумуляторы. Звуковые ресурсы загружены заранее. Нативное разрешение, освещение, материалы и тени не ухудшены.
- Оптимизированы отдельные операции общего мира, маршрутизации NPC, войн и снабжения, карты, метро и Копателя 2000, а также обработка и интерфейс сторожки. Камера машины отдаляется значительно сильнее с ростом скорости.
- R27–R30 проверены точечными тестами; восстановленный экран прогрева повторно прошёл 504/504 на чистом GitHub Actions. Отсутствие микрофризов и стабильность FPS на реальном Android ещё не подтверждены.
- Для личных тестовых APK оставлены быстрые проверки реальных входов и свежих регрессий, полный набор сохранён в профиле full; подписанный APK, ARM64, экспорт и packed boot проверяются как раньше.

## 0.37.0 · Под капотом

- Переработаны затратные коллизии сторожки без упрощения видимых моделей; подготовка фигур не делает повторный обход треугольников. Сохранены маршруты, контакты, двери и доступ к предметам.
- Во время смены глобальный город не обрабатывает и не отрисовывает невидимую сцену; городские аудиоконтроллеры и указатель работы приостановлены. Состояние мира и прежние режимы восстанавливаются при выходе.
- Убраны лишние обновления HUD, холодного пара, отключённых звуков, дождя, света и скрытых енотов. Точные исходные меши объединены инстансингом с сохранением теней и материалов.
- Вода и струя переиспользуют вычисления; физические карты, карточный интерфейс и ведомость не строятся заново на каждом взаимодействии. Расширен предварительный прогрев реальных материалов, света, дождя, мокрых поверхностей и эффектов нашествия.
- Исправлен полный пересчёт облачного атласа при плавном переходе ясной погоды в грозу в закрытом обзоре. Сохранены размеры, шаги шейдера, научная модель, погодное расписание и нативное разрешение.
- Исправлено сохранение длинной ночи: действительная активная смена с более чем шестью визитами и оплаченной доставкой больше не отбрасывается при загрузке.
- В серии R22–R26 проверены реальные игровые входы, маршруты, снабжение, карты, свет, погода, оплата, возврат в глобальный мир и повторная загрузка. Устойчивое улучшение общего времени кадра и отсутствие микрофризов на физическом Android ещё не подтверждены. Никаких измерителей, запускающихся по умолчанию в игре, не добавлено; профилирование доступно отдельными тестами.

## 0.36.0 · Енотовый апокалипсис

- Еноты двигаются по индивидуальным маршрутам с плавной анимацией, исследуют двор и интерьер, панически разбегаются и перелезают через разные участки забора. Попадание отпугивает конкретного енота до конца смены. Драка с Жучкой — отдельная мультяшная сцена с записанным рычанием и звуками.
- P.E.S.T.: прибывает фургон и пять анимированных сотрудников, динамичная комедийная зачистка с перемещениями, перекатами, дымом и визуальными событиями, синхронизированными с лицензированными реальными записями. Добавлены вариативные возгласы, радио, звуки попаданий и взрывов; при редком поражении большой стаи бригада отступает, еноты лезут на крышу и получают трофейные каски.
- При большой инфестации животные 10–30 секунд стучат и скребут дверь или окно и могут открыть створку. Стекло и деревянные двери имеют разные банки реальных звуков. Редкое 30-секундное разграбление мешка превращает его в физическую кучу мусора и учитывается как потеря.
- После успешной зачистки сотрудник входит в сторожку и получает $2 за прогнанного енота. При нехватке средств конфискуются наличные и все расходные запасы по закупочной стоимости, остаток удерживается из зарплаты. Неудачный отлов не оплачивается. Счёт отражён в ведомости; состояние и оплата сохраняются без повторного списания.
- Прежние возможности сторожки сохранены. Новые модели предзагружаются, добавлены smoke-проверки состояния, маршрутов, звуков, вызова, оплаты и чек-аута. Изменения проверены в Godot, физическое Android-устройство ещё требует плейтеста.

## 0.35.0 · Полосатая инфестация

- Отдельное случайное событие сторожки: около 18% смен с енотами. Обычно 2–8, редкие массовые 15–25; каждый зверь выбирает собственные маршруты, скорость и остановки, обнюхивает двор, перелезает ограду и исследует мусорные контейнеры.
- Открытая дверь или окно дают енотам реальный путь внутрь; закрытый проём их блокирует. Еноты растаскивают чай, кофе, корм и патроны. Жучка временно занята дракой, выстрел отпугивает зверей.
- Вызов службы отлова по телефону: 180–300 секунд до прибытия машины, затем очистка. Запертые внутри животные не исчезают сквозь стену: служба ждёт открытия выхода. Отдельный анимированный сотрудник службы пока не добавлен.
- Оригинальные rigged 3D-модели с пятью анимациями, близкая детализация 24 994 и дальняя 7 498 треугольников, настоящий нормал-мап меха, пять лицензированных записей настоящих енотов. Состояние события и запасы сохраняются.

## 0.34.0 · Под напряжением

- Смена длится 16 минут с более длинной тёмной частью; усталость накапливается немного быстрее. Скрытые профили ночи: тихая 2–4 (30%), обычная 5–8 (50%), беспокойная 9–12 (17%), кошмарная 13–16 (3%). Волны входят в общий бюджет.
- Thrashers Radio: 30 атмосферных разговоров, 1–2 неповторяющихся случайных эфира за смену, ответ через 3,2 секунды, приоритет предупреждения о настоящем налёте.
- Девять независимых ручных световых линий. Начинаем с выключенных ламп, перегрузка зависит от суммарной мощности, ремонт сети не включает свет автоматически. Исправлена засветка потолочных балок от уличного света.
- 384 проверенных раскладки пасьянса трёх сложностей; незаконченная раздача не заменяется новой. При взгляде в окно карточный интерфейс скрывается без перемещения игрока.
- Уточнены зоны взаимодействия дверей и стула; исправлен ритм шагов. Реальные записи для дверей, выключателей, мебели, телефона и других взаимодействий. Статус Жучки объясняет недоступность команды.
- Чай и кофе: плавный подъём кружки, наклон, глоток и возвращение (3,68 с), три варианта настоящего звука питья. Уровень напитка меняется по мере употребления.

## 0.33.0 · За закрытыми дверями

- Переработано расписание смены: 2–6 обычных визитов воров, первый запланирован через 2–4 минуты; радиоволны остаются отдельными событиями.
- Передняя дверь и обе оконные створки открываются и закрываются физически. Уличный звук реагирует на открытые проёмы.
- Свободный взгляд за карточным столом больше не переносит игрока к окну: сохраняются посадка, текущая рука и ставка.
- Устранены пересечения покрытия, исправлены выключатель и этикетки банок, оформлена задняя стена. Забор сплошной, воры перелезают через него, курьер пользуется автомобильными воротами.
- Консервативное отсечение закрытой геометрии и менее частое обновление невидимого облачного атласа. Полное научное небо и нативное разрешение сохранены. Из экспорта исключены 40 неиспользуемых ресурсов.
- Проверены игровая логика, маршруты, взаимодействия и сцены в Godot, включая графические проверки дверей и карт 36/36. Измерений FPS на физическом Android ещё нет.

## 0.32.0 · Тёплый свет

- Сторожка охранника: перепланированная комната 5,3 × 3,46 м с отдельными рабочими зонами, чайным углом, Жучкиным столиком, свободными проходами, новыми деревянными материалами, крышей, фасадом, чердачным окном, лестницей и закрытым люком. Существующие рабочие взаимодействия, чек-ин/чек-аут, запасы и доставка сохранены.
- Новый карточный коврик с фактурой ткани, сохраняющий размеры и читаемость всех карт; часы, бытовые предметы, инструменты, рация, телефон и светильники переработаны. Круглый HUD справа с новыми иконками ImageGen; свободное движение и реальные коллизии сохранены.
- Оба двора: физическая калитка, раздельные контейнерные площадки, детализированные мешки с тем же хватом у воров, мастерская с двумя моделями велосипедов и инструментом, новые фасады окружающих домов, растительность и материалы бетона, асфальта и окрашенной стали. Уличный свет реагирует на сумерки и дождь, мокрое покрытие — на освещение; при отключении электричества локальные источники гаснут.
- Дождь: более тонкие пространственные капли с эмпирической скоростью падения и изменяемым направлением ветра, в штиль почти вертикально. Сохранены предзагрузка, расписание погоды и нативное разрешение. Жучка автоматически выбегает за ворами при сытости от 80% включительно; остальные уровни и зависимость перезарядки от сытости сохранены.
- Проверено на Godot 4.7.2: физические маршруты двора, сцена сторожки, взаимодействия, мешки, волны, снабжение, освещение/отключение, карты и погодное движение; реальные игровые кадры R13 сняты в GL Compatibility. Производительность на физическом Android требует плейтеста.

## 0.31.0 · Ночная вахта

- Сторожка: полная 16-минутная смена с физическим входом и выходом через калитку, ручным check-in/check-out, телефонным расчётом и однократной выплатой. Базовая ставка $50, премии за отбитых воров и завершённые расклады, штраф 1/6 начисленного за каждый потерянный мешок. Расходы и результаты игры с Жучкой показаны без повторного списания.
- Пасьянс: пустой стол, выбор трёх сложностей (4 ячейки, 3 ячейки, Baker’s Game по масти), гарантированно решаемые раздачи, премии за завершённые партии и запрет сброса незаконченной. Контекстный круговой HUD и свободное прицеливание с реальными игровыми попаданиями, перезарядкой и расходом патронов; в переднем дворе присутствие сторожа отпугивает воров.
- Жучка гуляет, нюхает, возвращается к миске и подходит к карточному столику; сытость отображается, голова в карьере восстановлена. Настоящие записи свиста, дифференцированных ответов, телефонного звонка и голоса; пространственное аудио. Летний астрономический закат, индивидуальное освещение окон и исправленные позиции домов у дороги.
- «Копатель 2000»: 16 минут, ручной чек-аут, три формы нетронутого грунта, более быстрый проходимый мини-экскаватор с увеличенным рабочим диапазоном, электрический бур с отдельной геометрией и записью звука. Прежняя экономика сдачи руды сохранена.
- Автомобили: девять независимых профилей предельной скорости вместо общей привязки к автобусам; сохранены ручник, управляемость, столкновения и камера.
- Предзагрузка карьера и подвала: реальные графические прогревы, все пять составов, оружие, эффекты и звуки до начала управления. Нативное разрешение сохранено; проверен экспортированный пакет и целевые сценарии Godot 4.7.2. Физический Android и производительность на устройстве ещё требуют плейтеста.

## 0.30.0 · Вольный ход

- «Копатель 2000» теперь работает как платный наряд: $36 за 12 минут, до физического check-in можно осмотреть участок без отсчёта времени. 100 м³ добычи, заранее распределённые залежи золотой породы, направленный радар, лопата, дизельный мини-экскаватор по мотивам Kubota K008-5, физическая приёмка руды и итоговая выручка за вычетом затрат. Переиспользованы курьерская доставка, научная атмосфера и механика Жучки; налётчики могут унести канистры с дизелем. В меню испытаний используется учебный кошелёк, вход из живой кампании использует её средства.
- Сторожка: приход с улицы, физический табельный терминал, свободная ходьба и осмотр до отметки; время суток, усталость и рабочие события начинаются после неё. Плавающий стик, прямой обзор, перенесённый карточный стол и Жучка, которая подходит по запросу.
- Автомобиль: независимая arcade-настройка по наблюдаемому поведению классических GTA 1/London/2. Более отзывчивый поворот на скорости, мощное торможение, управляемый занос (газ+тормоз на телефоне, пробел на ПК) и возврат сцепления. Сохранены физический импакт и геометрия кузова; усилено световое пятно фар.
- Порт: переработаны вход, первый этаж и фасад, настоящий причал сохраняется при переходе на судно, устранён клин при отходе, швартовы и ход разделены. Общее управление от первого лица; восемь этажей остаются доступными.
- Модный показ: пять раундов с работающими мобильными QTE, явным временем подготовки и дисквалификацией. Моделированные зал, подиум, стулья, 24 зрителя и три судьи, реакции на выступления, гардероб и зеркало.
- Метро и открытый мир: устранены найденные синхронные узкие места стратегической экономики и подготовки залов, индексы NPC и ресурсы прогреваются заранее. Выход на фронтир не помещает игрока в мгновенную засаду; участие в активном бою за территорию по выбранной стороне не создаёт новый гражданский розыск за атаку военного противника. Нарушения против мирных и полиции по-прежнему учитываются.
- Подвал: новый лабиринт при каждом спуске, резервирование генерации до открытия лифта; поезд и его ресурсы подготовлены заранее. Оптимизированы отдельные игровые активности и геометрия вокселей без снижения качества изображения.
- Нативное разрешение и прежняя политика подписания APK сохранены. Проверки игрового процесса пройдены в Godot; производительность на физическом Android ещё требует плейтеста.

## 0.29.0 · Северная гавань

- Северное побережье мегаполиса: океаническая полоса до 21,04 км от главного причала, пять портовых точек с отдельными подъездами, новая карта. Исходная география V7 и 41 552 жителя сохранены; отдельный слот сохранений 0.29 не перезаписывает прежний V7.
- Главный порт: восьмиэтажный интерактивный терминал, лифты, рыбный рынок, верфь, топливо, морское оборудование, контракты и связь грузового терминала с экономикой города. В цоколе — шесть помещений и восемь обитателей местной цивилизации. Малые порты пока являются доступными пешком точками карты, полноценные независимые морские услуги появятся отдельно.
- Рыболовное судно от первого лица: рубка, палуба, приборы, морская карта и координаты, волны, глубины, течения, ловушки, лебёдка, улов, топливо и ремонт. Океаническая область 20 км к северу и до 20 км по обе стороны от главного причала; физический маршрут 40 км туда и обратно проверен симуляцией без телепортации.
- Моделированное морское дно с потоковой загрузкой не более девяти участков и по одному новому участку за обновление. Настоящие лицензированные записи двигателя, волн, порта, снастей и управления. В магазине продаётся оригинальное руководство «Основы мореплавания» с закладкой.
- Тесты интеграции карты, порта, судна, возвращения, навигации, звука, книги и потоковой загрузки. Нативное разрешение сохранено. Производительность конкретных Android-устройств требует плейтеста.

## 0.28.0 · Небо, земля и подиум

- Реальная просторная сторожка с отдельным стулом, проходимым полом, свободной ходьбой и возможностью выйти на улицу, сохраняя наблюдение из-за двери, партию в карты и ход смены. Новые улицы, дома и случайные прохожие с записанным окружением.
- Рабочая рация Thrashers Radio: три варианта настоящих переговоров Apollo без повторения подряд. Рация и часы разнесены; бодрость рассчитана на 6:30 от полного восстановления до сна, первая зевота приблизительно через 4:25.
- Небо на основе астрономических эфемерид, каталога звёзд и атмосферного рассеяния; непрерывный горизонт, объёмные облака, рассвет/закат, дождь, мокрые поверхности и вспышки грозы. Оптический кеш не снижает нативное разрешение сцены.
- Тестовая профессия «Копатель 2000»: физическая лопата, проходимая бытовка, терминал с виртуальной файловой системой, гладкое объёмное воксельное копание и туннели с настоящей коллизией. Вертикальный объём 31,2 м, открытая чаша до 7 м; скрытые чанки не строят геометрию заранее.
- Тестовый «Модный показ»: гримёрка с пятью физическими модульными категориями одежды, осмотр модели в зеркале, пять соперников и пять раундов, ритмическая ходьба, позы, уклонения и попадания помидоров, оценка судей. Три свободные CC0 музыкальные петли и записанные реакции публики.
- Сохранены нативное разрешение, Android ARM64 и прежняя политика подписания APK. Производительность на физическом Android ещё не измерялась.

## 0.27.0 · Ночная вахта

- Свободный поворот головы жестами вместо цепочек меню, контекстное взаимодействие с предметами; карты, партия с Жучкой и кофе сохраняют удобные рабочие ракурсы.
- Действия со сторожевым снаряжением и вызов Жучки доступны без путешествия по меню; осмотр пустого двора расходует обычный запас сил и время её восстановления.
- Усталость нарастает медленнее, кипячёная вода остаётся доступной втрое дольше. Убран совет по пасьянсу в сторожке, но не в отдельном домашнем пасьянсе.
- При выглядывании за дверь можно естественно наклониться и посмотреть по сторонам. Доработаны задние улицы и двор, дверь и чайный шкафчик получили натуральные тёплые текстуры дуба.
- Новая полнообъёмная модель курьера с исходными материалами, доработанной походкой, устойчивыми стопами и синхронизированным движением при приёмке. Курьер отступает при открывании двери, сохраняет дистанцию обзора; настоящий учёт товаров и доставка не изменены.
- Нативное разрешение и предыдущая политика подписания APK сохранены; производительность на физическом Android ещё не измерена.

## 0.26.0 · Город на смене

- V7: внутренняя уличная сеть и разнообразная застройка 49 районов, промышленные дворы, жилые кварталы и более редкие сельские поселения. Новый мир включён по умолчанию; старый файл сохранения V3 не перезаписывается.
- Сторожка: воду, чай, кофе, корм Жучки и игровые расходники можно закупать с доставкой. Остатки сохраняются между сменами. Физический осмотр ресурсов, курьер, проверка недостач и претензии.
- Голод Жучки меняет её поведение; добавлены Thrashers Radio и одновременные волны воров. Расходники и пополнение связаны с реальным течением смены.
- Полировка моделей, прозрачной жидкости, курьера, фургона и заднего двора; настоящие открыто лицензированные записи звуков.
- Убраны лишние теневые проходы на задних ракурсах сторожки без изменения нативного разрешения, сглаживания и проверенных кадров.

## 0.25.0 · Полевой блокнот

- Единый полевой блокнот: инвентарь, экипировка и быстрые слоты, состояние героя, отношения с фракциями, дипломатия, журнал, сведения о гарнизонах и подкреплениях.
- Переработаны главное меню, пауза, настройки, выбор жилья, рабочие объявления, торговля и карта метро с поиском станций. Игровые данные и существующие механики сохранены.
- В 3D-сценах по умолчанию нативное разрешение экрана; доступны режимы 720p и 540p. Улучшена читаемость карт и деталей.
- Улучшена отзывчивость и манёвренность автомобиля на малой скорости, сохранены скоростное сцепление, торможение и динамическая камера.
- Перепланировка внутренних улиц и районов остаётся отдельной незавершённой задачей и в этот релиз не входит.

## 0.24.3 · Бодрость и электричество

- Улучшены читаемость физических карт пасьянса, угол камеры и локальное освещение стола без изменения управления.
- В сторожке появились отдельные реальные звуки отключения и восстановления питания.
- Добавлен платный дрип-кофе: заваривание с тремя плавными четырёхсекундными круговыми проливами и паузами на фильтрацию; ошибка портит напиток. Полная чашка восстанавливает 100% бодрости, обычный чай остаётся прежним.
- Новые объёмные модели эмалированного чайника, чашки, фильтра, красной подсветки рабочего индикатора и физические анимации воды.

## 0.21.0 · Metro Ring

- Ride a bidirectional central ring and connecting branches in World Edition. Shared stations have separate platforms and signed walkable transfers. One fare covers the underground journey.
- SpaceX runs Aurora, the Beavers run Zapruda, and the Lumberjacks run Kedr. Each operator announces its first stop beyond its territory and turns back. Alight and board the next operator to continue in the same direction.
- Toggle zones, battles, bus routes and metro independently on the world map. The same city optimization work reduces repeated minimap, bus bounds and terrain work without changing local simulation rules.
- The former cross-territory express has been replaced by territorial services. Walking was faster on all three measured routes; for example, Sosnovaya to South Depot took 155 seconds on foot and 252–275 seconds by metro, depending on connections.

## 0.18.0 · Family Life: Civic districts & Jigota

- Inhabited sectors generate police, hospital and administration interiors with access from the street. Administration is the entry point for strategy orders; the map stays available for inspection.
- Local ambient pedestrians spawn outside view, head indoors in the evening, and do not create persistent actors. Vendors follow shop schedules.
- Sector defense draws from a finite station reserve and limits deployments to the size of the invading wave. Faction standing and warrants are separate; revival chooses the nearest permitted hospital outside a battle.
- Enterable 2D rooms use the same field scale, walking response and contextual action placement as outdoors. Interior doors swing away and wait for a clear path before closing. Visible enemies with a walkable approach can follow into the room without spawning duplicate actors.
- Home and its activities keep aggregate wars and supply going without running the exterior actors.
- Jigota throws charge while held and launch on release. The bell is farther across the lake; aim and strength both determine a hit. The three swans flap asynchronously.
- Jigota’s bell races along four paths on oversized gates. Hits layer the scream, barking, blast and gongs with fast rotation. Three misses accelerate the rewind and throw the player into a real obstacle at home.
- Billiards frames the whole table in overhead view. Opponents step away during the player’s turn.
- Police vehicle dispatch and the arrest dialogue are not connected in this iteration.

## 0.17.0 · Family Life: Public transit

### Interiors, character scale and transport

- Generated buildings have separate seeded rooms, stable entrances and type-specific floor plans and furnishings. The player’s editable home still pauses the campaign.
- Residents become occupancy records when indoors, then use the same doorway and character ID to walk out or travel to a nearby visit.
- Visible sizes for standard characters now match the original hero silhouette, including civilians and alternate outfits. World bosses retain their original sizes and combat collision is unchanged. Generated furniture uses human-sized footprints; beds, couches, tables and counters reserve more room.
- Generated bus stations sit at connected through roads. Pick a line and direction instead of bouncing across unrelated routes. Wide through-roads have opposed right-hand lanes sized for the full bus; narrow neighborhood streets remain local. The bus now stops at each listed station even when its line retraces a section of road.
- Local, draw-only road traffic spawns around the viewport. Bus services follow the real streamed roads with the usual top-down camera. The sparser metro has a walkable 3D ticket hall, fare gates, escalator, platform, train and return to the street. Geographical distance sets 34–78 second runs per leg, plus intermediate station stops. Curving tunnels, beaver passengers and credited real-world positional recordings make waiting, departure and arrival audible.

- Larger glazed surface metro pavilions reserve their full footprints outside the drivable road network, including at intersections. Bus shelters remain smaller and separate from the carriageway.

### Table game review and touch controls

- The tap fills cookware gradually, stops at the selected volume or capacity, and sends the stream to the sink if the vessel is removed. Tilt-pouring works in either direction and stops at capacity. The touch dock leaves the aiming area clear; secondary actions open separately.
- Billiards uses a larger, fixed touch strike control that captures power on finger-down without handling the same tap twice. The movement pad no longer competes with the aim.
- Chess captures have distinct force by captured piece, contact lighting, debris and short camera kick. Added an algebraic move journal, read-only replay on the real board, board flip and PGN copy.
- Go shows the move number/pass and supports read-only move review and standard SGF export while preserving the original KataGo match.

## 0.16.0 · Kitchen and billiards polish, books and loading

- Kitchen focus follows the cursor or the mobile reticle without grabbing anything. Take and carry props separately, adjust distance/tilt, see the placement target and watch the stream when pouring.
- Billiards separates lining up from striking: optional overhead view, first-contact guide, desired-power slider and a timed stroke. The released power drives the existing ball simulation and free-pyramid rules.
- Both activities now output positional effects to the sound mixer and render without the former half-resolution mobile viewport. Smoothed geometry, material and lighting updates keep utensils, balls and the cue readable.

- An animated loading veil shows before house activities and while native chess and Go engines prepare; it clears when ready or on exit.
- Three original stories by the author of the game, individually copyedited and bound: the Tale of Zamshel, the Great Censer and the Lost Thimble. Take each from the home bookcase, inspect it in 3D and swipe real leaves with paper sound. Individual bookmarks follow the inventory and save.

## 0.15.0 · Family Life kitchen and billiards

- First-person cooking from the kitchen work surface: scales and tare, eggs, tilt pouring, heat, recipe book, pancakes and chicken noodle soup.
- First-person Russian free-pyramid billiards with cue controls, six physical pockets, AI opponents, and stakes in campaign money only.
- Captured chess pieces now fly and tumble after contact, with separate sound for movement, the strike and landing.
- Both features share one home and preserve chess, Go, Russian «21», the Jigota room and existing campaign furniture.

## 0.14.0 · Family Life board games

- Fix Android native engine discovery; Stockfish and KataGo resolve installed executables through the shared Android launcher.
- Play Go on 9×9, 13×13 or 19×19 boards against offline KataGo, without handicap, with adjustable strength and 3D camera.
- Play Russian «21» with 36 cards, three dealers and a 3D salon. Stakes in all three games use only in-game money.
- All four tables remain movable; only the domino table is decorative.

## 0.13.0 · Game tables

- Four distinct game tables start as movable home furniture. Rotate, relocate, or store them, and preserve the layout in saves. No table purchases yet.
- Play first-person 3D chess at the chess table against the real offline Stockfish 19 engine. Choose Elo 1320–3190, side, move time, and clocks; ask Stockfish for a hint.
- Five original beaver opponents use different minimum wagers from in-game cash. The camera moves from the seated angle to directly overhead.
- Go, dominoes and 21 have furnishings only; those games are not enabled in this build.

## 0.12.1 · House movement

- A following camera, outdoor-scale beaver sprites and the outdoor walking model inside the player home. The furniture editor retains its full floor plan.
- Solid walls and furniture slide and recover rather than trapping the player. Bedroom, office, pantry, workshop and porch doors swing away from the approaching player and close when clear.

## 0.12.0 · Jigota

- The workshop door leads to a freshly generated first-person maze and an eerie lake with a bell. Three misses trigger a rewind; a hit returns the beaver with thirty minutes of real-time Jigota.
- Every 9×9 layout passes a minimum for route length, bends, junctions and dead ends. Three loops add wrong turns, and the light reaches 2.5 times farther. You navigate manually.


## 0.11.0 · Family Life

- The new-game roulette draws one of 27 cosmetic looks with painted portraits, rail sparks, motion smear, an electric motor and a heavy final latch. The chosen overhead look follows the save through loading and respawn. Existing saves keep the classic beaver.
- Six-room personal house in a seeded Beaver territory, a PC shop with furnishing and floor catalogs, and a collision-aware editor. The outdoor simulation pauses indoors; the chosen plot and furnishing are stored with the campaign.
- Remodeled the interior into an asymmetrical home with a porch, shared kitchen and living area, and a private section. Older furnishings and floor choices migrate with the save.


- Filter projectile near misses by distance and use a live spatial index for sustained fire in crowded scenes. Preserve collisions, sight checks, and squad response.
- Reuse the drawing for moving logs, mist bolts and rockets before ignition; keep reflection and animated exhaust intact.
- Share escape corridors between nearby civilians, while retaining personal clearances and destinations.
- Share one time budget across deferred strategic queues. Preserve live combat, world ticks, and complete saves.
- Update static investigation signs only when evidence or its prompt changes. Avoid rebuilding the idle effects canvas.

# v0.10.6 — Province simulation

- Model distant provinces, battles and convoys without stepping every offscreen resident, patrol or vehicle through waypoints.
- Bring residents, vendors and troops into the nearby world without losing identities, casualties or wounds.
- Reuse local routes, invalidate only changed geometry, and index local obstacles and combat targets.
- Build Linux x86_64 and Android ARM64 on GitHub Actions. If the historic signing key is not configured, Android is a separate Performance Preview and will not replace 0.10.5.

# v0.9.8 — Districts and reinforcements

- Connect neighboring headquarters within their provinces, finish road joins, and reroute blocked convoys. Reserves retain their passenger records and run toward the battle after disembarking.
- Give infantry more options for detours and looking for a target behind cover.
- Give Beaver wetlands, Lumberjack suburbs and SpaceX campuses distinct outdoor layouts. Add a new transparent four-prop SpaceX atlas.
- Signed Android ARM64 release, versionCode 22.

# v0.9.7 — Road atlas

- Start new campaigns beside a tavern on the neutral frontier. Existing campaigns retain their world generation.
- Generate fields, woodland, villages and farmsteads with main roads, local streets, access lanes and river crossings.
- Keep map icons at a fixed screen size. Show province resources, garrison, technology, supply and battles beside the map, with a separate symbol legend.
- Fade nearby lamps without dynamic shadows. Engineers use consistent single throws and lumberjacks throw axes more often while closing for melee.
- Signed Android ARM64 release, versionCode 21.

# v0.9.6 — Expanded world

- New campaigns explore a 23×23 world with 49 provinces, seeded faction borders and a neutral perimeter with services and roaming bandits. Original campaigns keep their existing geography.
- Curving roads connect across chunks and carry civilian and military traffic. Seeded rivers have bridges linked to the road network.
- Pan and pinch-zoom the live map, recenter on the player, and track battles and reserves while the world runs.
- Move the reinforcement notice beside the minimap, add real day and night lighting with occasional rain, and let ordinary enemy projectiles travel across the view.
- Distinguish heavy melee lumberjacks, evasive beavers and SpaceX engineers limited to one deployed device. Make both sides reevaluate reinforcement needs after significant threats.
- Reduce repeated combat, routing, map drawing and simulation work. Android ARM64 release, versionCode 20, with the existing signing certificate.

# v0.9.5 — Landscape

- Run in landscape on Android and open by default in a wide window on Linux.
- Pin the minimap and navigation to the upper-right, health to the upper-left, and battle and reinforcement indicators to the top. Center the quick slots between the two thumbsticks.
- Show the entire live world map beside the legend and news. Reflow command, inventory, shops, investigation, pause and comic screens into landscape layouts.
- Adjust the camera for wide displays, preserve loaded world coverage, and follow the Roadster through takeoff.
- Android ARM64 release, versionCode 19, with the existing signing certificate.

# v0.9.4 — Live capture, staffed shops and fleet speed

- Synchronize 09:00–21:00 service shifts on a 12-minute day. Show sellers and shop status, and recruit a resident after a three-day vacancy.
- Prevent peacetime cross-border garrison fire. Allow bounded reciprocal fights with the player and prevent collateral hits from provoking another garrison.
- Increase road cruising speeds, keep physical detours and turning limits, and finish reinforcement trips when wounded survivors arrive on foot.
- Retry defense dispatch when the first attempt has no available transport. Keep local alarms and organized battles consistent during capture.
- Keep capture and other live activity running on the map. Show remaining holding time, capture blockers, siege windows, troops, tickets, waves and transport phases.
- Android ARM64 release, versionCode 18, with the existing signing certificate.

# v0.9.3 — Final HUD, priority traffic and smooth streaming

- Include the completed compact HUD, matching faction badges, faction-specific support vehicles, spacing and stick refinements.
- Add animated attack/defense map roles and real reinforcement road signals.
- Let vehicles pass each other, clear small deployed blockers and shove people aside; preserve HP and static-world collision with detours.
- Stream chunks/navigation incrementally, stagger presentation/AI work and budget physical/abstract route planning.
- Preserve prior combat, persistent identities, live map, saves and Test Options.
- Signed ARM64 release, versionCode 17. No additional gameplay tests for final packaging, as explicitly requested; only export and artifact/publication checks.

# v0.9.2 — Complete concept HUD

- Include all pending concept HUD code and generated assets: faction/battle banner, reinforcement information, circular minimap, quick items and weapon/inventory controls.
- Apply the dark metal/gold theme to existing menus; preserve pause, journal, map, inventory and test options.
- Retain the immortality indicator and prevent million-cash/armor overlap.
- Scale the HUD and input hit testing for portrait and landscape viewports; preserve twin-stick and mouse firing.
- Keep every v0.9.1 simulation fix, signing identity and format-4 save compatibility. ARM64 release, versionCode 16.

# v0.9.1 — Persistent movement and playtest fixes

- Fix accumulating log knockback and class movement/dodge timing; restore provincial lumberjack charges.
- Keep nearby soldiers, vehicles and combat alive in map/command panels; restore the same positions, wounds and motor state after streaming.
- Keep reserve bodies visible; transfer surviving soldier records without cloning; wait for physical boarding and safe unload exits.
- Assign residential homes and interior home/work/service slots; make combatants and residents urgently yield to traffic along reachable routes.
- Lead moving targets using observed velocity; mix aimed, short and long throws with finite landing distances.
- Add Test Options to main/pause menus: toggle immortality and set cash to $1,000,000; save both with optional format-4 fields.
- Android ARM64 release, versionCode 15. Only focused regressions and artifact checks; no physical-phone claim.

# v0.9.0 — Living World Intelligence

- Move warning/hostility memory to factions while retaining local permits. Visual detection, a single approaching guard, escorting and an unchanged cross-province deadline replace entry-triggered dialogue. Compliant departure ends enforcement; suspicion fades over time.
- Separate territorial movement from attack selection. Guards retain cross-border fire within weapon range and line of sight; missiles also respect cover.
- Generate persistent civilian identities, homes/workplaces and staggered schedules before streaming. Sellers must actually be at work. Preserve investigation/refugee identities, redundant documents and safe service-door approaches.
- Add a spatial traffic index, stable shoulder decisions, queued vehicle waiting, pedestrian-aware braking and bounded recovery. Enlarge each vehicle class, align bays and road lanes, and route around parked vehicles.
- Add carried full healing, running tonics and automatic five-second Resurrection; permanent armor raises maximum HP. Tavern/workshop/armory catalogs retain the existing currency and weapon upgrades, with individual limits and no payment on failure.
- Integrate 47 prepared sprites/tiles plus menu key art from six ImageGen outputs, with exact prompts and originals. Add faction-specific architecture, surfaces, roads, decorations and civilians. Convert captured territory in bounded edge-to-center batches without rebuilding collisions.
- Give Musk, the ancient mega-beaver and Raskolnikov independent unique persistent records. Keep original Musk identity/wounds/abilities; prevent leader transport/offensive dispatch and regeneration after death. Add telegraphed blue fire, seismic strikes, moving underground attacks, axes, slowing depression and reversible book confusion.
- Refresh HUD/inventory/shop/status panels and main menu. Keep twin-stick movement orientation independent of weapon aim, and resync civilians after live map/command simulation.
- Extend atomic format-4 saves with optional civilian, memory, appearance, leader, inventory and effect state; retain v1/v2/v3 migration and first-overwrite backups.
- Export signed offline Android ARM64 release APK, versionCode 14, same package/signing certificate. Validation, Linux profiling, publication and physical-device limitations are documented in REPORT-v090. Earlier release reports remain historical.

# v0.8.0 — Wheels of War

- Replace temporary military cars with province-owned persistent fleets: unique IDs, faction models, HP, home bays, routes, cargo, passenger references, operation states and funded purchases/replacements.
- Integrate six transparent top-down ImageGen vehicle sprites with recorded prompts and original sources: Tesla Semi and Cybertruck, logging supply/troop trucks, beaver supply/armored carrier. Supply and infantry roles remain separate.
- Reserve three accessible physical bays and wide driveways at all 25 central headquarters; widen roads to 160 units and keep generated homes/props clear. Preserve the full world and compact rare mansions.
- Add local deduplicated battle tickets and bounded reinforcement waves: 12 per side, 24 per battle, 40 across physical battles. Actual delivered survivors add tickets; transport loss disrupts supply and reinforcement. Allied reserves retain their faction.
- Keep the 30-second reserve delay and donor floor; require actual seating and road access. Reuse returning vehicles, cancel blocked deliveries safely, and preserve original passengers through capture/access changes. Trump custody and older pursuit transports also use real fleet assets.
- Add territorial guard warnings, negotiation, $35/300-second local permits, compact persistent memory, immediate response to first attacks and treaty-aware pursuit boundaries. Android command dialogues keep world time running.
- Add two-way lane acquisition, deterministic yielding and stuck recovery; share local pedestrian avoidance and route recovery with civilians. Separate actual body motion from weapon aim.
- Add configurable simulation LOD (1000/1700-unit ranges), 0.25-second medium AI and 0.5-second strategic updates. Synchronize only physical soldier presentations each frame; fix a strategic reference cycle and bound ended battle history.
- Add atomic save format 4 with v1/v2/v3 migration, legacy backups, malformed fleet rejection and active transport/leased pursuit restoration without free duplicate cars.
- Adapt regression fixtures to the current province model; add fleet loss/return, allied tickets, custody, save migration, two-way physical traffic/pedestrian and state endurance checks. Preserve investigation, trade, comics, Roadster, fort repair, capture and persistent-world death.
- Android ARM64 debug/test APK, versionName 0.8.0, versionCode 13, same package/certificate and offline permissions. Post-implementation automated checks and Linux profiling are documented in REPORT-v080; no Android device FPS/thermal claims. Prior release evidence is unchanged.

# v0.7.2 — Street patrols and motorized defense (NO-TEST build)

- Stop occupation-driven civilian evacuation; retain existing refugee IDs and physical archive/forwarding evidence.
- Residents walk provincial streets, flee local gunfire and resume walking after the alarm fades. Merchants remain available at their shops.
- Guards tour both street arms in all nine chunks and converge on local fighting. Newly materialized guards enter outside the camera view; truck passengers visibly disembark.
- Start a persistent 30-second defense alarm on hostile gunfire/damage or an arriving faction assault. Up to two other friendly provinces send trucks carrying 50–75% of their available soldiers, preserving at least 25% of normal capacity at home. Donors are not restricted to the nearest provinces; connected friendly/access roads are required.
- Physical trucks carry existing roster IDs/wounds and unload on approach roads at the province edge. A destroyed truck releases its surviving passengers at the wreck.
- Android ARM64 debug APK, same package/signing configuration, versionCode 12. No tests, gameplay runs, device checks or performance measurements; resource import/compilation and APK export only.

# v0.7.1 — Refugee interaction follow-up (NO-TEST build)

- Assign separate refugee camp positions around HQs, avoiding occupied positions, homes and blocking scenery; persist the actual destination chunk/address.
- Interact with the closest reachable NPC so a nearby resident does not permanently mask another dialogue.
- Android versionCode 11; resource compilation/export only, no tests or device runs.

# v0.7.0 — Living Provinces (NO-TEST build)

- Replace chunk-level conquest with 25 full 3x3-chunk provinces and central physical HQ computers, retaining the full world and neutral fringe.
- Live omniscient map, red battle deadlines, complete faction/economic information and capture news.
- Finite roaming beaver/engineer/Musk/lumberjack defenders, faction-targeted special abilities, defensive reserves and road logistics.
- Supply trucks, construction/supply/sabotage/refugee contracts, civilian evacuation, physical archive forwarding and funded target raids/interception.
- Negotiated diplomacy with fear; persistent fort wall-section destruction/repair; offscreen escort continuation.
- Save format 3 and legacy migration/backup implementation; Android versionCode 10.
- User explicitly requested NO TESTS. Only resource import/compilation/export performed; no gameplay, migration, device or performance validation. Prior v0.6 test results do not apply to v0.7.

# v0.6.0 — Faction Wars: The Living World

- Preserve the 16×16 world; add persistent territory control, three faction treasuries, upkeep, construction, technology and autonomous road-connected operations.
- Share soldier identities/HP/losses between strategic and physical combat; add finite garrisons, 75-second flag capture and paid 3/6/10-soldier assaults.
- Add physical, destructible/reparable fort cover, distinct infrastructure art, reputation/trust, expiring agreements, intelligence and bounded world news.
- Add state-backed defense/repair contracts, long-term construction/coalition/technology rewards and unique Trump escort/convoy custody.
- Preserve investigation evidence, trade, rich patrol abilities, pursuit, comic and Roadster; continue the same sandbox after the Roadster reward.
- Death respawns without resetting geography, upgrades, investigation, wars or diplomacy; lose half carried money.
- Save format 2 adds atomic strategic persistence, structural validation and version-1 migration.
- Keep working input-to-log damage and fix faction attribution of reflected projectiles. Reuse existing art for infrastructure.
- Add 100-seed strategic/extended validation, physical faction scenarios, convoy interception/migration tests and a real-input capture playthrough. Extend the required check script.
- Android remains a debug/test APK; no phone measurements. Software-rendered Linux performance does not establish the 60 FPS target. See the delivery report for actual checks and compact-simulation limitations.

# v0.5.1 — Projectile viewport coordinates

- Fix immediate log removal under viewport stretching: camera-edge clipping now uses the canvas-to-logical-viewport transform, matching get_viewport_rect(), rather than the embedder/stretch transform.
- Android versionCode 8. Tests and tools/check.sh deliberately skipped at the user’s explicit request; no device-performance claim.

# v0.5.0 — The Hunt for Trump (2026-11-12)

- Capture gameplay pointer input before GUI propagation; use event coordinates for mouse aim. Verify actual log movement/damage, two-thumb movement/fire and UI round trips.
- Deterministic named 2×2 districts, physical lot signs and a four-sheet geographic atlas without player location, live markers or automatic navigation.
- Named persistent witnesses, resident identities, offline topic dialogues, roadside evidence and a journal containing learned facts only.
- Alternative witness/document routes to the existing physical Trump location; discovery preserves the comic and jet Roadster finale.
- Delayed betrayal support arriving by road in a Cybertruck; defeat and escape outcomes keep alternative evidence available.
- Configurable group sizes 1–3 / 4–7 / 8–12, quieter routes and eventual disengagement after prolonged lost contact and exhausted transport.
- Atomic versioned save/load for player, upgrades, NPCs, evidence, groups, vehicles, projectiles and active fields; unknown save versions leave the live session intact.
- 100-seed topology checks, critical-case tests and a physical input hunt route; ARM64 versionCode 7. Android-device performance remains unmeasured.

# v0.4.1 — Squad awareness correction (2026-11-12)

- Share sighting/damage/projectile awareness only within the affected squad; nearby independent squads receive neither contact nor access to the player trail.
- Remove player projectiles at the actual camera boundary in the same physics step; clip collision and near-miss checks to the visible part of their trajectory.
- Add squad-isolation and projectile-boundary regression checks; align the tactical fixture camera after its player teleport.
- Android versionCode 6; prior releases and signing identity preserved. No physical-device performance measurement.

# v0.4.0 — The Pursuit (2026-11-12)

- Persistent squads survive streaming with identity, health, hostility and finite ability budgets; returning chunks cannot regenerate killed enemies.
- Screen-distance sprint closure with close-combat recovery, confirmed-contact trail tracking and two Cybertruck rides per existing squad.
- Shared cross-chunk routes, clearance, stuck detection, reserved transport capacity and checked attack lanes.
- Damage/near-miss awareness without hidden-player position leaks, immediate local alarm sharing and squad formation patrols.
- Four civilian identities, home routines, shelter and separate civilian conversations.
- Original imagegen dirt/gravel roads, crossroads, cook and farmer source art.
- Ranged squad windups are spaced by 0.30 seconds; ordinary player hits have 0.18 seconds of grace, with lethal melee/charges and vehicles bypassing it.
- Android versionCode 5; earlier releases preserved. Device testing remains unmeasured.

# v0.3.1 — Illustrated World (2026-11-12)

- Complete the interrupted imagegen art refresh with production props, trees, roof/floor materials, projectiles, effects and distinct resident/worker poses.
- Match canopy anchors and prop proportions to the overhead camera; keep collision and navigation separate from art dimensions.
- Preserve tactical combat, trading, seeded world, Trump quest, comic and Roadster finale.
- Add source prompts, alpha/coverage audit and runtime asset verification.
- Android versionCode 4 supports updating the previous signed debug build.
- Physical Android performance and ergonomics remain unmeasured.

# v0.3.0 — Tactical Mayhem & Living World (2026-11-12)

- Heavy log launcher, recoil, knockback and bounded chain-collision damage.
- Tactical flanking/evasion, probabilistic log counters and warned lethal charges.
- Engineer blueprint fan, turrets, support/electric drones, temporary fire and shields.
- Musk radio convoys with four engineers per car, three orbital patterns and area protection.
- Continuous terrain, measured 3.6× biome scale, original varied props and five building forms including mansions.
- Inhabited interiors, doorway selection, partial room dividers and navigation-driven choke repair.
- Wider camera, LOW/HIGH visuals, preserved trading/quest/comic/Roadster/reset loop.
- Expanded CLI/seed/graphical verification, Android ARM64 and Linux x86_64 delivery.
- Phone FPS and physical touchscreen testing remain unverified without a device.

# Changelog

## 0.2.0 — 2026-11-12

- Fixed Android left-stick firing through emulated mouse events; added GUI/cancel/focus regression coverage.
- Strengthened all enemies; lumberjack melee is lethal. Rockets have detailed art, compact launch geometry, bounded homing, scenery-independent collision and real engine/explosion light.
- Added a seeded square world, four complete first-level biomes, safe river spawn, bridges, streamed chunks and bounded returning enemy populations.
- Added FOV/LOS and permanent hostility with last-seen memory, entered procedural rooms and hysteretic roof fading.
- Added animated neutral merchants, physical loot, healing and real weapon upgrades; death resets the whole run.
- Added variable weather, original rain ambience, real pooled 2D lighting and occluders.
- Replaced kill-all victory with unique Trump interaction, four illustrated comic scripts and animated rocket Roadster boarding/takeoff.
- Passed input, combat, acceptance, seed reachability, streaming and full normal quest checks; inspected graphical output and profiled 48-enemy Linux load.

## 0.1.0 — 2026-11-12

- Original three-yard log-launcher prototype, generated original characters/props, synthesized audio, 37 checks and first ARM64 APK.
