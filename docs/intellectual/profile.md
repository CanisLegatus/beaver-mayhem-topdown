# Независимый профиль интеллектуальных игр

## Область и методика
- Снимок общего проекта: preview/cards-expansion, commit c3481592b92056d0c852235328380db8d1ca3d77 (локальная независимая копия /tmp/intellectual-profile). Повтор после исправлений в /tmp/int-mech-opt. Не производственная Android-сборка.
- Godot 4.8 official, Linux, AMD EPYC 9V74, процесс видел 9 CPU threads. Другие задачи на хосте могли конкурировать за ядра. Не переносить абсолютные цифры на Poco X7 Pro/Redmi A5.
- Headless: ровно 21 providers, реальные Work.create/resume/apply на фиксированном seed 9027, варианты из registry (максимальные размерности, где поддержаны). n=8 на операцию, actual worker.launch n=4 отдельно (включает копирование аргументов и постановку задачи). Time.get_ticks_usec() monotonic wall-time; реальный host Work выполняется на worker, а show_view — на main. Повтор одной операции из исходного состояния нужен для воспроизводимости. После обновления пула n=32 на mechanical refresh.
- Software GL: Xorg :197 TCP loopback, OpenGL Compatibility, Mesa llvmpipe 25.0.7, окно 1050×760, Engine.max_fps=60. Реальные сцены и кадры, 60 process_frame интервалов на игру, 4 update/render samples. Это **CPU software renderer, не GPU time устройства**; RenderingServer.frame_post_draw — завершение submission, не аппаратный GPU timer. Профиль graphics197 был сделан после keyed reuse, но до объединения одинаковых Shader-ресурсов. Все 21 графические сцены завершились, 0 SCRIPT ERROR.
- RSS/HWM — Linux /proc/<pid>/status в KiB, вне таймированного участка. В headless начальный RSS 86948 KiB, HWM 134996 KiB. Software GL старт 198384 KiB, HWM 675360 KiB (включает ресурсы и Mesa/JIT); это не доказательство утечки и не оценка Android VRAM.
- P50/P95/P99/max по nearest rank. В n=4/8 высокая квантиль совпадает с максимумом; статистическая точность ограничена, особенно n=1 для hint/AI. Не публиковать эти числа как гарантированную производительность. Отдельный P99.9 потребовал бы гораздо больше выборок. Полная 16/24-минутная сторожка не запускалась.
- Операции create/resume/apply здесь включают сериализуемую границу Store/ValueGuard/provider.validate, как в actual host. Surface initial/setup и refresh — реальная геометрия; headless измеряет CPU создание, не графическую компиляцию. Указанные idle_frame intervals не равны чистому CPU/GPU времени.

Воспроизведение:
```sh
godot --headless --path . -s tests/intellectual/shared/profile_games.gd -- --n=8
godot --headless --path . -s tests/intellectual/shared/profile_games.gd -- --group=mechanical --n=32
godot --headless --path . -s tests/intellectual/shared/profile_games.gd -- --hint-only --n=2
godot --headless --path . -s tests/intellectual/shared/profile_games.gd -- --stress --only=digital_electronics --n=6
# Xorg or Xvfb setup varies by runner; real software renderer:
DISPLAY=:99 LIBGL_ALWAYS_SOFTWARE=1 godot --rendering-method gl_compatibility --audio-driver Dummy --path . -s tests/intellectual/shared/profile_games.gd -- --graphics --n=4 --frames=60
```

## 21 модуля: CPU latency baseline
Все числа ms: **P50/P95/P99/max**. Cold = setup + initial_surface (не включает cold script load); State/View = serialized bytes. Dispatch — synchronous enqueue separate, не worker runtime.

| Игра · вариант | Create | Resume | Apply | Dispatch | Main refresh | Cold ms | State/View bytes | RSS after mount KiB |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| rubik · 7x7 | 40.19/82.65/82.65/82.65 | 25.73/34.42/34.42/34.42 | 39.55/63.98/63.98/63.98 | 1.89/3.47/3.47/3.47 | 14.39/27.50/27.50/27.50 | 77.73 | 48152/46540 | 95540 |
| ghost_cube · classic | 8.49/40.55/40.55/40.55 | 5.26/9.66/9.66/9.66 | 5.81/20.55/20.55/20.55 | 0.17/0.35/0.35/0.35 | 0.95/2.04/2.04/2.04 | 15.12 | 11856/9372 | 96528 |
| square1 · classic | 2.35/7.28/7.28/7.28 | 0.88/2.26/2.26/2.26 | 1.67/4.64/4.64/4.64 | 0.07/0.57/0.57/0.57 | 0.46/0.81/0.81/0.81 | 3.61 | 3756/4496 | 96656 |
| hypercube4 · 3x3x3x3 | 32.26/49.21/49.21/49.21 | 10.16/18.54/18.54/18.54 | 22.32/31.62/31.62/31.62 | 0.45/0.78/0.78/0.78 | 4.04/10.80/10.80/10.80 | 17.28 | 23820/32004 | 101476 |
| fifteen · 5x5 | 2.66/3.86/3.86/3.86 | 0.75/3.45/3.45/3.45 | 2.79/7.52/7.52/7.52 | 0.08/1.88/1.88/1.88 | 0.84/8.18/8.18/8.18 | 89.87 | 1372/1740 | 107564 |
| klotski · classic | 0.78/1.60/1.60/1.60 | 0.78/1.20/1.20/1.20 | 1.24/5.22/5.22/5.22 | 0.06/0.12/0.12/0.12 | 0.86/1.19/1.19/1.19 | 13.38 | 1168/1932 | 107620 |
| peg_solitaire · european | 0.84/17.57/17.57/17.57 | 1.90/6.13/6.13/6.13 | 2.90/9.41/9.41/9.41 | 0.06/0.08/0.08/0.08 | 14.49/40.86/40.86/40.86 | 64.20 | 1424/1888 | 108996 |
| hanoi · 8 | 0.23/2.45/2.45/2.45 | 0.19/0.33/0.33/0.33 | 0.35/9.28/9.28/9.28 | 0.05/0.05/0.05/0.05 | 0.52/4.39/4.39/4.39 | 26.12 | 312/752 | 110148 |
| soma · stair | 4.60/15.69/15.69/15.69 | 5.20/22.38/22.38/22.38 | 5.39/9.88/9.88/9.88 | 0.11/0.18/0.18/0.18 | 4.37/10.79/10.79/10.79 | 35.69 | 1768/15036 | 110348 |
| shogi · standard | 11.56/12.15/12.15/12.15 | 11.59/12.68/12.68/12.68 | 13.45/14.22/14.22/14.22 | 0.22/0.78/0.78/0.78 | 0.95/1.93/1.93/1.93 | 91.84 | 6840/11784 | 129688 |
| dai_shogi · hodges | 9.39/11.95/11.95/11.95 | 9.67/15.38/15.38/15.38 | 15.07/16.04/16.04/16.04 | 0.40/0.58/0.58/0.58 | 1.14/1.50/1.50/1.50 | 30.92 | 21176/33128 | 129660 |
| xiangqi · wxf | 16.04/16.53/16.53/16.53 | 16.38/22.50/22.50/22.50 | 17.38/18.46/18.46/18.46 | 0.14/0.23/0.23/0.23 | 0.41/0.51/0.51/0.51 | 14.36 | 5708/12948 | 129916 |
| mastermind · code6 | 0.18/0.75/0.75/0.75 | 0.16/0.34/0.34/0.34 | 0.26/0.45/0.45/0.45 | 0.04/0.06/0.06/0.06 | 2.15/2.99/2.99/2.99 | 5.95 | 420/1420 | 130008 |
| lights_out · 7x7 | 2.07/3.35/3.35/3.35 | 1.31/5.01/5.01/5.01 | 2.08/3.30/3.30/3.30 | 0.37/3.40/3.40/3.40 | 4.06/6.90/6.90/6.90 | 14.58 | 288/7384 | 130076 |
| sprouts · normal | 0.68/0.74/0.74/0.74 | 0.68/0.74/0.74/0.74 | 0.82/0.99/0.99/0.99 | 0.05/1.00/1.00/1.00 | 0.87/0.96/0.96/0.96 | 13.47 | 452/4524 | 130116 |
| ricochet · 12x12 | 36.15/247.55/247.55/247.55 | 1.18/2.04/2.04/2.04 | 1.93/3.87/3.87/3.87 | 0.06/0.08/0.08/0.08 | 3.89/5.93/5.93/5.93 | 11.04 | 1948/3636 | 130116 |
| einstein · hard | 135.26/166.75/166.75/166.75 | 1.00/1.15/1.15/1.15 | 1.51/2.17/2.17/2.17 | 0.06/1.13/1.13/1.13 | 1.40/1.92/1.92/1.92 | 6.06 | 3748/5032 | 130116 |
| digital_electronics · cpu_lab | 25.46/34.38/34.38/34.38 | 21.04/47.29/47.29/47.29 | 112.35/148.44/148.44/148.44 | 0.40/2.73/2.73/2.73 | 9.46/19.09/19.09/19.09 | 37.44 | 18944/27544 | 134408 |
| turing_machine · binary_increment | 0.47/1.97/1.97/1.97 | 0.54/0.86/0.86/0.86 | 1.04/3.18/3.18/3.18 | 0.06/0.17/0.17/0.17 | 0.86/3.01/3.01/3.01 | 20.02 | 1424/2768 | 134416 |
| programmable_robot · custom | 2.72/3.61/3.61/3.61 | 2.05/3.16/3.16/3.16 | 3.99/7.32/7.32/7.32 | 0.13/0.21/0.21/0.21 | 2.87/5.01/5.01/5.01 | 66.54 | 12388/9332 | 134984 |
| domino · all_fives | 0.54/1.21/1.21/1.21 | 0.24/0.92/0.92/0.92 | 0.59/3.45/3.45/3.45 | 0.05/0.06/0.06/0.06 | 2.51/5.89/5.89/5.89 | 3.47 | 1156/888 | 134996 |

## 21 модуль: software GL frame pacing
60 actual frame interval samples per game. Refresh includes actual render submission; not hardware GPU time. Последний столбец: кадры >16.67/>33.33/>50 ms из 60.

| Игра | Idle frame P50/P95/P99/max | Update/render P50/P95/P99/max | Engine CPU process P50/P95/P99/max | Slow frames | RSS mount KiB |
|---|---:|---:|---:|---:|---:|
| rubik | 35.69/62.06/74.03/74.03 | 35.16/37.67/37.67/37.67 | 70.84/90.15/90.15/90.15 | 59/39/13 | 289352 |
| ghost_cube | 20.70/40.16/63.84/63.84 | 35.48/86.83/86.83/86.83 | 105.23/107.30/107.30/107.30 | 48/9/2 | 291504 |
| square1 | 28.53/54.11/72.56/72.56 | 20.40/23.07/23.07/23.07 | 70.14/83.67/83.67/83.67 | 59/24/5 | 291740 |
| hypercube4 | 43.09/95.51/142.80/142.80 | 31.24/50.76/50.76/50.76 | 97.76/249.54/249.54/249.54 | 59/49/24 | 291908 |
| fifteen | 23.30/53.85/101.98/101.98 | 21.97/29.58/29.58/29.58 | 21.61/52.31/52.31/52.31 | 59/9/4 | 649120 |
| klotski | 43.57/88.39/134.97/134.97 | 29.35/42.95/42.95/42.95 | 93.34/509.55/509.55/509.55 | 59/50/21 | 659008 |
| peg_solitaire | 92.19/133.63/161.39/161.39 | 83.20/118.27/118.27/118.27 | 133.64/159.65/302.68/302.68 | 59/59/59 | 662120 |
| hanoi | 31.71/77.85/165.49/165.49 | 25.54/35.37/35.37/35.37 | 49.12/164.20/164.20/164.20 | 59/25/7 | 664952 |
| soma | 62.62/141.56/256.23/256.23 | 58.62/78.27/78.27/78.27 | 137.39/252.85/252.85/252.85 | 59/59/47 | 671116 |
| shogi | 79.72/227.25/451.05/451.05 | 78.30/96.03/96.03/96.03 | 258.36/443.77/443.77/443.77 | 59/59/53 | 671928 |
| dai_shogi | 104.52/258.26/370.25/370.25 | 90.28/109.31/109.31/109.31 | 231.00/356.96/356.96/356.96 | 59/59/59 | 672204 |
| xiangqi | 76.31/161.45/278.63/278.63 | 157.39/331.42/331.42/331.42 | 191.48/274.86/274.86/274.86 | 59/59/52 | 672248 |
| mastermind | 107.80/254.62/312.07/312.07 | 111.99/292.97/292.97/292.97 | 181.56/308.31/308.31/308.31 | 59/59/59 | 672636 |
| lights_out | 76.47/152.94/239.08/239.08 | 91.88/233.06/233.06/233.06 | 147.51/233.80/257.44/257.44 | 59/59/57 | 672764 |
| sprouts | 38.37/76.00/176.69/176.69 | 40.12/57.59/57.59/57.59 | 164.64/192.10/192.10/192.10 | 59/40/17 | 672716 |
| ricochet | 100.37/237.31/544.48/544.48 | 210.75/542.34/542.34/542.34 | 166.57/532.62/538.72/538.72 | 59/59/59 | 672752 |
| einstein | 71.26/171.25/317.69/317.69 | 131.53/202.98/202.98/202.98 | 169.02/308.93/308.93/308.93 | 59/57/51 | 672740 |
| digital_electronics | 97.65/184.01/243.55/243.55 | 94.70/98.72/98.72/98.72 | 158.80/226.98/237.76/237.76 | 59/59/59 | 674924 |
| turing_machine | 51.54/118.65/310.03/310.03 | 90.14/125.82/125.82/125.82 | 90.96/110.55/110.55/110.55 | 59/54/32 | 674808 |
| programmable_robot | 50.54/149.20/300.16/300.16 | 62.05/84.38/84.38/84.38 | 241.01/289.31/289.31/289.31 | 59/56/31 | 675452 |
| domino | 33.23/59.88/177.55/177.55 | 34.54/55.46/55.46/55.46 | 74.36/160.93/160.93/160.93 | 59/30/10 | 675416 |

## Реальные hint/AI WorkerThreadPool
Один вызов на игру. Не выдавать n=1 за устойчивые процентили. No result = пустой подтверждённый ответ, а не зависание. Электроника/Тьюринг не рекламируют suggest.

| Игра | Hint elapsed ms | nonempty | AI elapsed ms | RSS KiB |
|---|---:|---|---:|---:|
| rubik | 20.175 | True | — | 87928 |
| ghost_cube | 5.92 | True | — | 87980 |
| square1 | 3.641 | True | — | 88012 |
| hypercube4 | 9.031 | True | — | 88052 |
| fifteen | 37.838 | True | — | 93260 |
| klotski | 2903.259 | True | — | 149108 |
| peg_solitaire | 7.728 | True | — | 149188 |
| hanoi | 3.076 | True | — | 149564 |
| soma | 332.176 | True | — | 151156 |
| shogi | 1.08 | False | 342.168 | 152984 |
| dai_shogi | 8.245 | False | 517.541 | 153000 |
| xiangqi | 8.24 | False | 340.682 | 153056 |
| mastermind | 408.309 | True | 419.899 | 158488 |
| lights_out | 7.752 | True | — | 158492 |
| sprouts | 0.8 | True | 6.741 | 158572 |
| ricochet | 21.485 | True | — | 158836 |
| einstein | 7.761 | True | — | 158836 |
| digital_electronics | — | False | — | 160528 |
| turing_machine | — | False | — | 160528 |
| programmable_robot | 7.613 | False | — | 160544 |
| domino | 0.91 | False | 7.354 | 160544 |

## Предельные валидные stress fixtures
Синтетические, но штатные движки/валидаторы (не сценарий повседневной игры): цифровая схема 192 nodes/1536 wires, 40Hz, 1 tick; Тьюринг 16 384 nonblank tape cells, 40Hz, 1 tick; custom robot 16×16 с подключённой Digital.cpu, 1 tick. Повтор одинакового состояния 6 раз. Create baseline имеет обычный variant; для stress сравниваем resume/apply/refresh. 
| Сценарий | State/View | Resume P50/P95/P99/max | Tick P50/P95/P99/max | Main refresh P50/P95/P99/max | Dispatch P50/P95/P99/max | Cold surface ms | HWM KiB |
|---|---:|---:|---:|---:|---:|---:|---:|
| digital_electronics | 107436/114872 | 95.36/98.94/98.94/98.94 | 202.54/323.21/323.21/323.21 | 24.32/182.62/182.62/182.62 | 1.21/2.29/2.29/2.29 | 152.92 | 153176 |
| programmable_robot | 31304/9240 | 3.72/4.60/4.60/4.60 | 12.48/13.73/13.73/13.73 | 2.20/3.06/3.06/3.06 | 0.29/0.42/0.42/0.42 | 16.05 | 103360 |
| turing_machine | 420080/420396 | 162.81/172.43/172.43/172.43 | 292.06/327.30/327.30/327.30 | 18.69/25.22/25.22/25.22 | 2.72/4.79/4.79/4.79 | 18.03 | 133648 |

## Исправленные дефекты и повторный профиль mechanical
На базовом снимке быстрые Hanoi/Peg обновления порождали **1228 SCRIPT ERROR** в 32-sample сравнительном прогоне: вызовы лямбды после освобождения captured node, mechanical/surface.gd. Причина — полный rebuild и Tween, привязанный к поверхности, не к движущейся детали. Исправление: один раз создаётся 3D-геометрия для конкретного geometry key (вариант/размер/форма); сохраняются node IDs, материалы, меши; при ревизии обновляются позиции/видимость только нужных деталей. Привязка Tween к конкретной детали и явное kill предыдущей анимации. Peg static perforated board/holes, pooled pieces and discard tray; Soma 27 stable cube meshes, cached normalized rotations and piece revisions; Hanoi moves lift above rod before horizontal transport. No art downscale. Сомнительное старое состояние интеграции также возвращено к последней утверждённой геометрии: real goal cage, two-row Soma tray, real removed peg tray and three-stage lift.
Повтор 32 refresh samples (Soma отдельно после дополнительного кэша). Реальные ноды по instance_id стабильны; число nodes может измениться только при первом снятом колышке, который остаётся переиспользуемым. При повторном нулевом state не выделяются новые mesh resources.
| Игра | Main refresh до P50/P95/P99/max | После P50/P95/P99/max | Unchanged до P95 | После P95 |
|---|---:|---:|---:|---:|
| fifteen | 0.69/1.96/2.07/2.07 | 0.18/0.59/0.99/0.99 | 0.844 | 0.418 |
| klotski | 0.47/5.18/50.54/50.54 | 0.19/0.32/0.35/0.35 | 2.09 | 0.228 |
| peg_solitaire | 11.36/21.43/24.86/24.86 | 0.19/0.50/0.67/0.67 | 15.115 | 1.014 |
| hanoi | 0.74/3.28/4.72/4.72 | 0.16/1.31/2.09/2.09 | 1.779 | 0.409 |
| soma | 2.50/21.61/48.46/48.46 | 0.58/0.93/1.33/1.33 | 8.127 | 0.617 |

Rapid test: 145/145, 64 alternating revisions for each mechanical game; old errors 1228 → new 0. Existing physical gestures/JSON 25/25, full rules 2407/2407, edge 30/30. No logic shortcuts. Exact Klotski canonical 116 single-square movements and 24027 expanded states retained. Solver compaction: 50-bit packed board, PackedInt64Array queue + PackedInt32Array predecessor/move, visited keys integer grouping equal geometries; Soma precomputes orientations once per solve.

| Isolated hint | Before ms/HWM KiB | After ms/HWM KiB |
|---|---:|---:|
| klotski | 3574.025 / 144264 | 1520.116 / 92992 |
| soma | 332.05 / 91748 | 201.082 / 91972 |

A second local shader improvement reuses a single identical wood Shader and a single identical UV-number Shader with individual uniforms, rather than recompiling one Shader resource per tile/color. Allocate 640² ink viewport only for fifteen/Soma; no resolution/mesh/material reduction.

**Isolated real software GL comparison, 5×5, fresh process on identical :198 display** (same 1050×760, 60 frames, n=4 refresh). Before shared shaders/keyed meshes vs after both fixes:
| metric | before | after |
|---|---:|---:|
| Initial surface CPU ms | 46.394 | 4.353 |
| Surface refresh P50/P95/P99/max ms | 1.009/1.276/1.276/1.276 | .360/.485/.485/.485 |
| Idle frame P50/P95/P99/max ms | 31.257/56.711/111.779/111.779 | 22.444/31.784/38.055/38.055 |
| Idle >33.33 / >50 frames | 28/5 | 2/0 |
| Process HWM KiB | 615608 | 283688 |
The HWM drop is ~324 MiB on Mesa software process; no Android VRAM implication. Same shader code and texture resolution. Combined effect of shared shader resources, keyed node refresh and viewport laziness; not claiming each effect isolated.

## Критические рекомендации владельцам
1. **Electronics / Turing — blocker для режима высокой частоты.** Max validated digital tick1 202–323 ms worker и main refresh up to 183 ms. At 40Hz new tick wanted every 25ms; current worker cannot maintain clock. State is validated multiple times (provider validate before, legal_actions validates again, after, Work._result validates, view validates) and input-map/wire paths rebuilt. Keep validation at trust boundary, expose internal trusted transition primitive, precompute pin adjacency and topology revision, apply only dirty signal events. Render persistent wire paths; update changed material/light, not new mesh. Turing 16K: each tick repeats dictionary scans and var serialization, and surface copies/stringifies full tape; send viewport window, current head, changed cells/rule revision, not entire persistent tape. No render-driven simulation. Do not silently lop off valid maximum states; pace clock and surface with actual measured progress.
2. **Strategy / cold entry.** Shogi and Dai heavy first 3D mount, many glyph/mesh objects (187 and 557). Prewarm font/glyph textures, common mesh/material and physical board before first interaction; build initial physical scene during entry loading, chunk main thread allocations over loading frames. Reuse tile labels and only change affected pieces, cache legal-actions projection. AI 340–518ms is okay only async, and user should see real computation status.
3. **Logic.** LightsOut 49 lamps, Mastermind code6 and Ricochet 12×12 full clear/rebuild on show_view; retain invariant board, stable meshes, update emission/occupancy per index, cache path drawing. Einstein hard creates 135–165ms, Ricochet 36–53ms: keep all candidate generation in bounded worker and prefetch next daily/lab fixture. Do not classify timeout as impossible.
4. **Twisty.** Rubik7 220 scene nodes, hypercube4 229. CPU create/apply already worker; initial scene geometry and unchanged refresh still CPU main. Cache exact body/sticker resources and glyphs; compare revision before iterating pieces, animate only affected layer, avoid assigning same material to rest. Cold shader compilation should happen during entry, not first face turn.
5. **Robot/Domino.** Robot custom terrain 16×16 374 nodes, map already topology-hashed; ensure dynamic instruction/equipment controls remain stable and update only changed labels/wheel/arm transforms. CPU-coupled validated stress ~12.5ms worker per tick, target 10Hz feasible in host but Android unmeasured. Domino full stage rebuild each turn; keep chain/hands keyed, append one tile, set visibility for hidden hands, avoid recreating static table and tweens after deletion.
6. **Host/broker.** A single outstanding low-priority worker prevents multiple dependent state writes, but long hints (e.g. original Klotski ~3s) keep all game actions waiting. Retain revision checks; make pure hint cancellable/cooperatively bounded, not an uninterruptible join on main. Dispatch itself small on average but 4.8ms under huge tape due deep copy. Keep physical world responsive while portal/worker busy; publish a UI timing trace with scene/game and current action. Do not lower native resolution, graphics/audio, simulation rules or cap FPS to hide a spike.
7. **Mobile acceptance still outstanding.** Take Android trace on Poco X7 Pro and Redmi A5 (physical device, system perfetto + Godot monitors), record frame pacing with real view resolution, temperature, RSS and GPU timing, including cold entry/first input/first animation, clock running, return to overworld and memory release. Headless/llvmpipe cannot certify 60 FPS or hardware VRAM. All source and timings are QA; no main/release changes.
