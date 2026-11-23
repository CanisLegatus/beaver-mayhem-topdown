# Beaver Mayhem 0.10.0 — Изгои

## Игровые изменения

- Бобр разгоняется, тормозит и сохраняет часть скорости при смене направления. Пробел и кнопка «Уворот» запускают рывок по направлению ввода или последнему направлению движения. Физическое тело останавливается у стен. Стамина отображается под HP.
- Вес и модификатор грузоподъёмности принимает `player.locomotion`. При длительной ходьбе под нагрузкой усталость растёт, а на отдыхе спадает. Метод `spend()` позволяет другим действиям расходовать стамину.
- Снаряды проверяют отдельные зоны попадания и ближайшее препятствие вдоль своего пути. Физические тела отвечают за движение. Ближний бой проверяет сектор замаха и видимость. F3 показывает голубые физические контуры, розовые зоны попадания и траектории снарядов.
- Лесорубы получили 150 максимальных HP. У части бойцов с низким здоровьем один раз за жизнь срабатывает «Ярость». После заметного замаха здоровье падает до 15 HP или остаётся ниже. Затем идут красная вспышка, короткая неуязвимость, шквал топоров и постепенное лечение.
- Изгои используют постоянные гарнизоны, дипломатические отношения и операции мира. Рядовые бойцы обходят цель стаей, бьют когтями по сектору и фазируют сквозь стены. Во время фазирования они сохраняют курс. Река, границы мира и выгруженные области ограничивают проход. Если выхода нет, боец возвращается к точке входа.
- Лидер Изгоев держит дистанцию, готовит туманные сгустки и ослепляет на 1,5 секунды. Повторное попадание обновляет таймер. Туман рисуется под HUD и оставляет управление доступным. Засада фиксирует точку за спиной цели перед исчезновением. Кольцо показывает радиус и время до удара. Урон получают враждебные цели внутри кольца с открытым путём от его центра. Лидер возвращается рядом с ловушкой после проверки позиции.
- Старейшина и Раскольников быстрее сближаются и чаще атакуют. Здоровье и урон прежних мировых боссов сохранены. Подходящий босс может сопровождать собственную атакующую армию. Он идёт по дорогам, сохраняет ID и текущие HP и вступает в бой после прибытия. Босс занимает обычное физическое место в волне, а пехотные тикеты и условия захвата принадлежат армии. Илон Маск сохраняет прежние параметры и исключён из этого механизма.
- Новая кампания снова использует 16×16 чанков по 800 единиц, 25 полных провинций и нейтральный внешний ряд и столбец. Изгои начинают в одной из 25 провинций. Сохранённые кампании сохраняют свою геометрию и границы. При переносе сохранения, созданного до появления фракции, отряд и лидер появляются на нейтральном фронтире.
- Режим мобильной графики по умолчанию использует логическое разрешение 960×540, максимум три постоянных динамических фонаря, ограниченный дождь и эффекты, а также отсечение отрисовки удалённых бойцов. Мир продолжает их симуляцию. Рядовые Изгои дополнительно ограничены 12 появившимися бойцами вне активных боевых слотов. Боевые бюджеты 12 на сторону, 24 на бой и 40 на физические бои сохраняются.

## Баланс

| Механика | Начальные параметры |
|---|---|
| Движение | 230 ед./с без нагрузки, 1750 ед./с² разгон, 2100 ед./с² торможение, 1380 ед./с² при развороте |
| Груз | Базовая грузоподъёмность 25, полная усталость примерно за 22 с ходьбы при максимальном перегрузе, восстановление примерно за 8 с отдыха |
| Уворот | До 132 ед. за 0,24 с, неуязвимость первые 0,145 с, перезарядка 0,55 с после рывка, расход от 29 |
| Стамина | 100 максимум, регенерация 24 ед./с без нагрузки после задержки 0,65 с |
| Хитбоксы | Радиус зоны попадания бобра 23, лесоруба 26, инженера 22, Маска 24, Старейшины 45, Раскольникова 43, Изгоя 20 и лидера 29 |
| Ближний бой | Сектор лесоруба до 54 ед., Изгоя до 46 ед. |
| Ярость | 3% бойцов при ≤65 HP, замах 0,72 с, шквал 2,6 с, топор каждые 0,27 с, лечение 3 HP каждые 0,25 с |
| Изгой | 42 HP, 285 ед./с, 9 урона, замах 0,23 с, фазирование 310 ед./с |
| Стая и операция | 18 бойцов базового гарнизона, 12 бойцов в атаке |
| Лидер | 480 HP, скорость 173 ед./с, сгусток 19 урона, ослепление 1,5 с, замах 0,38 с, перезарядка 1,65 с |
| Засада | Растворение 0,38 с, предупреждение 0,92 с, радиус 93 ед., урон 68, перезарядка 10 с |
| Рейд босса | 36% при живом боссе с ≥45% HP в провинции отправления, армии от 6 бойцов и доступном маршруте. Переназначение через 210 с |
| Старейшина и Раскольников | Боевая скорость 190 и 205 ед./с. Касты 0,46 и 0,72 с. Перезарядка способностей 3–8,7 с |

## Ассеты ImageGen

Использован встроенный ImageGen с прозрачным фоном. Изображения обрезаны и уменьшены до 96–192 px. Все 19 PNG подключены в игре.

- `assets/outcast_0.png`–`outcast_5.png` — покой, два шага, подготовка когтей, удар и фазирование.
- `assets/outcast_leader_0.png`–`outcast_leader_5.png` — покой, два шага, подготовка сгустка, бросок и растворение.
- `assets/projectile_mist.png`, `assets/fx_mist_trap.png`, `assets/fx_mist_blast.png`, `assets/fx_blind.png` — сгусток, предупреждение, взрыв и пелена ослепления.
- `assets/fx_rage.png`, `assets/fx_dodge.png`, `assets/ui/outcast.png` — вспышка ярости, след уворота и герб Изгоев.

Недостающих изображений нет. Использованные промпты сохранены для повторной генерации.

```text
Asset sheet, 3 columns × 2 rows, equally spaced cells, centered sprites with 20 percent padding. Transparent background. Six isolated sprites of the SAME Outcast scout for Beaver Mayhem, gritty painted comic top-down shooter, 3/4 overhead all facing right. Human-wolf-spider hybrid, charcoal body, crooked elongated claw limbs, hunched wolf snout, dim pale turquoise eyes, skeletal pale highlights, no gore. Row 1 idle, run stride A, run stride B. Row 2 claw windup, claw strike, thinning ghostly phasing pose with turquoise vapor. Fixed scale and consistent anchor throughout. No text, grid lines, ground, UI, or background. Make silhouettes readable at 45 px.

Asset sheet, 3 columns × 2 rows, equal cells with 20 percent padding, transparent background, six isolated sprites of the SAME Outcast leader of a gritty hand-painted comic 3/4 overhead shooter, all facing right. Tall bent wolf-spider humanoid in torn black plum mantle, pale bone crown, teal eyes and mist coils around long hands. Row 1 idle, stride A, stride B. Row 2 arms wound up around glowing fog orb, forward throw, body dissolving into twisting mist. Fixed camera scale and anchor. No text, dividing lines, background, or ground.

Transparent PNG atlas, 3 columns × 2 rows, equal cells and separated silhouettes, each centered with generous transparent margins. Six isolated game effects in weathered painted comic style, no text, glyphs or solid background. Row 1: compact right-facing teal mist projectile, quiet teal vortex seen from straight above used as circular ground trap, expanding circular purple-teal fog blast overhead. Row 2: lone soft-edged translucent wisp cloud for screen blindness, ruby vapor slash with glowing embers for berserk, clearly readable turquoise faction crest with a wolf mask and angular spider legs. Each cell separated completely by transparent space.

Stylized painted comic video-game game effect for Beaver Mayhem, single isolated rightward swipe of sharp amber and grey dust arcs indicating a quick ground dodge by a top-down beaver, small flecks, transparent background in all corners and gaps, no character no text no ground. Compact readable silhouette centered with transparent padding.

Stylized painted comic enemy sprite for Beaver Mayhem, exact 3/4 top-down view, facing to the right, single isolated dry charcoal wolf-human-spider hybrid with four long curved limbs, hunched elongated wolf head, and pale teal eyes. Creature is lunging right with two long forward claws, distinct from the faint wispy turquoise ghost trail behind it. For a small top-down shooter character. Transparent background, no ground or text, preserve entire figure with ample padding.
```

## Изменённые файлы

- Бой и движение — `scripts/actor.gd`, `scripts/balance.gd`, `scripts/game.gd`, `scripts/projectile.gd`, `scripts/combat/{contact,player_motion,status_effects,rage,outcast_abilities,boss_abilities,field_object,pursuit,tactics}.gd`.
- Постоянный мир — `scripts/strategy/{outcasts,boss_raids,battle_ai,battle_tickets,fleet,interface,leaders,live_map,runtime,security,war_balance,world_state}.gd`, `scripts/investigation/save_store.gd`.
- Отрисовка и генерация — `scripts/systems/{asset_bank,atmosphere,field_hud}.gd`, `scripts/world/{chunk,terrain,world_data}.gd`, PNG и их файлы импорта из раздела об ассетах.
- Сборка и QA — `project.godot`, `export_presets.cfg`, `tests/{outcast_combat,release_profile,run}.gd`, `tools/check.sh`. Новые скрипты сопровождаются файлами Godot UID.

## Проверки

- 43/43 проверок `tests/outcast_combat.gd`. В тестах задействованы реальные физические тела, экранная кнопка с двумя занятыми стиками, движущийся снаряд, засада, рейд и запись сохранения.
- 9/9 пробных генераций новой кампании. Каждая содержит 256 чанков, 25 полных провинций, один нейтральный фронтир, крепость Изгоев, одного лидера и валидные записи расследования.
- 26 из 28 сценариев набора `tools/check.sh` прошли с повторным прогоном исправленного физического шаблона `run` (52/52). Среди прошедших — ввод, оружие, расследование и сохранение, живой мир, стриминг, конвои, захват, путешествие за уликами и завершение с Roadster.
- В `pursuit` остались четыре сбоя, воспроизведённые на исходном коммите `283a9d9`. В `tactical` на обеих версиях падают проверки уязвимости после отражения, передачи удара второму бойцу и веера инженера. Старый сценарий затем останавливается на обращении к отсутствующему снаряду.
- Экспортированная Linux x86_64 сборка запустилась в headless и в X11 с отрисовкой Compatibility. Прохождения проверены на исходном проекте через Godot.

## Производительность

Сценарий `tests/release_profile.gd -- --seed=42 --outcast-night --mobile-visuals` запускался на Linux при 960×540, с AMD Radeon Renoir, Mesa и Compatibility. В ночном сценарии добавлялась стая с лидером поверх обычной симуляции провинции.

| Сценарий | Кадров | Медиана, мс | p95, мс | p99, мс |
|---|---:|---:|---:|---:|
| Подгрузка при движении | 683 | 7,23 | 10,94 | 27,02 |
| Ночной бой с Изгоями | 214 | 23,46 | 34,07 | 49,34 |
| Живая карта | 539 | 9,85 | 13,18 | 18,53 |

В тесте пересечено семь чанков. Максимальный срез подгрузки занял 2,73 мс. Ночной стресс-сценарий превысил бюджет 16,7 мс. Установка, управление, нагрев, потребление энергии и FPS на физическом Android-устройстве остаются непроверенными.

## Сборки

- `builds/beaver-mayhem-v0.10.0-arm64.apk` — release APK, versionCode 23, Android API 24+, только ARM64, без INTERNET. ZIP, выравнивание 16 КиБ и подпись проверены. Сертификат совпадает с v0.9.8.
- `builds/outcasts/linux/BeaverMayhem.x86_64` — Linux x86_64 с вшитым пакетом Godot.
- `builds/outcasts/SHA256SUMS.txt` — SHA-256 финального APK.
- `builds/outcasts/verified/` — Android-метаданные, профили, запуск Linux и часть результатов QA. Остальные прогоны находятся в `builds/outcasts/qa/`, `builds/outcasts/retest/` и `builds/outcasts/baseline-results/`.

v0.10.0 предназначена для проверки в черновике GitHub Releases. Последняя стабильная версия — v0.9.8.
