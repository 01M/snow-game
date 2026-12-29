# Графика и сборка ассетов

[Карта объектов и ID в Studio](studio-world.md) · [Механики и интерфейс](systems.md) · [Правила разработки](../CLAUDE.md)

Здесь собраны исходники и способы их пересборки. Имена моделей и точки привязки сверяйте с нужной картой в Edit. В старых FBX, RBXM и кадрах могут оставаться прежние цвета, цены и варианты геометрии.

## Что менять

| Задача | Источник | Где проверить результат |
| --- | --- | --- |
| Изменить рисунок кнопки, билета или марки | [assets/ui](../assets/ui/) | [Ui](../src/shared/replicated/Ui/init.luau) в обоих местах |
| Заменить иконку инструмента | [tools.cjs](../assets/ui/tools.cjs) | `Ui.Images` и `ServerStorage.SnowTools` в House Map |
| Изменить предмет или декорации | [blender](../blender/) | Меши и точки привязки в соответствующей карте |
| Изменить участок House | [Генератор AlpineEstate](#alpineestate) | [Модели, коллизии и калитки](studio-world.md#alpineestate) в House Map |
| Изменить оформление House Map | [Сборка Homestead](#homestead) | [Установка и откат в House Map](studio-world.md#homestead) |
| Изменить витрину рюкзаков, посадки у калитки или почтовую стойку | [Сборка Alpine Service](#alpine-service) | [Один установщик для обеих карт](studio-world.md#alpine-service) |
| Изменить покрытие двора House Map | [Разбор](house-visual-review.md), [сборка SpringThaw](#springthaw) | [Установка SpringThaw](studio-world.md#springthaw) |
| Изменить окна мастерской, дома или бани | [Сборка окон](#окна-house), [атлас Cedar](../blender/homestead/chalet_texture.py), [разбор фасада](house-visual-review.md#2-вход-и-фасад) | [Установка в House](studio-world.md#окна-house) |
| Настроить каток за домом | [Сравнение ракурсов](house-visual-review.md#3-переход-на-каток), [исходная текстура](../blender/homestead/rink_bake.py) | [Установка Skate](studio-world.md#skate) |
| Изменить северное сияние | [Сборка ночного неба](#сияние-в-house) | [AuroraSky](../src/house/replicated/SnowGame/AuroraSky.luau) во время события на заднем дворе |
| Изменить снег, посадки или машину в House Map | [Сборка Snowline](#snowline) | [Установка Snowline](studio-world.md#snowline), [материалы](studio-world.md#свет-и-материалы) |
| Изменить набережную, лавки, горку или транспорт в Lobby | [Сборка Winter Harbor](#winter-harbor) | `Workspace.WinterHarbor`, очереди и вывески в [Lobby](studio-world.md#lobby) |
| Исправить перевод, цену или состояние на вывеске | [Locale](../src/shared/replicated/Locale/Strings.luau), [Config](../src/house/replicated/SnowGame/Config.luau), [Shop](../src/shared/replicated/Shop/init.luau) и клиентский модуль вывески | Личный `SurfaceGui`, выдача состояния сервером, промпт |
| Найти старый макет и его ракурс | [Экспорты](../blender/exports/) и [альбомы](../blender/renders/) | Датированный JSON или README рядом с файлами |

Rojo переносит игровой код. Графику добавляют в Studio через импорт или сборку из деталей на месте. GitHub Actions проверяет исходники игры и собирает Rojo-проекты. Повторная генерация графики, публикация ассетов и публикация мест в эту проверку не входят.

## Модели

Команды PowerShell выполняются из корня репозитория. Нужен Blender 5.3 с доступной командой `blender`. В примерах отдельный процесс открывает чистую сцену и пишет в новую папку. Сцену с несохранёнными изменениями в Blender оставьте открытой отдельно. Некоторые скрипты вызывают `read_factory_settings` или при отсутствии пути пишут рядом с исходниками.

```powershell
$out = Join-Path $env:TEMP ("snow-art-" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path $out | Out-Null
blender -b --factory-startup --python-exit-code 1 -P blender/day_workshop.py -- "$out/workshop"
blender -b --factory-startup --python-exit-code 1 -P blender/day_fleet.py -- "$out/fleet"
blender -b --factory-startup --python-exit-code 1 -P blender/shovel.py -- "$out/shovel" A
```

`--` отделяет аргументы Blender от параметров генератора. Для лопаты второй параметр — `A`, `B` или `AB`. Дополнительный аргумент `render` после варианта лопаты или каталога мастерской включает контрольные ракурсы. Набор параметров зависит от скрипта.

### Находки

[Сборка](../blender/finds/build.py) объединяет [вязаные вещи и мишку](../blender/finds/wool.py), [металлические предметы](../blender/finds/metal.py), [гнома, лёд и снежинку](../blender/finds/winter.py). В качестве образца используйте [рисунки журнала](../assets/ui/keepsakes.cjs).

```powershell
blender -b --factory-startup -t 2 --python-exit-code 1 -P blender/finds/build.py -- "$out/finds" render
```

Получатся `Finds.glb` с одним встроенным атласом `ChaletFinds.png`, размеры в studs и число треугольников в `Finds.json`. Аргумент `render` добавляет контрольный кадр `Proof.png`. Проверки сборщика останавливают экспорт при открытом контуре или превышении лимита треугольников.

После повторного импорта сверьте 11 имён, ссылки на меши и текстуру в [FindModels.rbxmx](../src/house/replicated/SnowGame/FindModels.rbxmx). В `InitialSize` перенесите `MeshSize` из Studio, в `size` размеры из JSON. Сверьте ориентацию по раструбу трубы справа и большому пальцу варежки слева. Для проверки есть [сценарий в Edit](../scripts/studio-find-models-check.luau).

### Дом, долина и депо

Многие модели используют [modellib.py](../blender/modellib.py). Сохраняйте соседство зависимых скриптов. Положения, группы и масштаб для конкретного импорта сверяйте с JSON из того же запуска.

| Генератор | Результат и особенности |
| --- | --- |
| [house.py](../blender/house.py), [lobby.py](../blender/lobby.py), [town.py](../blender/town.py), [world_kit.py](../blender/world_kit.py) | Базовые наборы геометрии. Ранние FBX хранятся рядом со скриптами. [lobby.json](../blender/lobby.json) и [world_kit.json](../blender/world_kit.json) относятся к этим экспортам. |
| [chalet_detail.py](../blender/chalet_detail.py) | В `chalet_detail.glb` уже учтено смещение дома. Повторное смещение при установке сдвинет отделку. |
| [valley_nature.py](../blender/valley_nature.py), [valley_fences.py](../blender/valley_fences.py) | Для растений JSON даёт опорные точки в осях Roblox. Сегмент ограды содержит левую стойку, начало координат посередине между стойками. |
| [alpine_town.py](../blender/alpine_town.py) | Дальний план. Варианты `compact` и `lite` после каталога вывода уменьшают координаты вершин в восемь раз. Учитывайте масштаб по метаданным. |
| [day_workshop.py](../blender/day_workshop.py) | Дневная мастерская, `day.glb` и `day.json`. Скрипт извлекает части [festival_workshop.py](../blender/festival_workshop.py) по текстовым границам. При изменении исходной версии проверьте обе сборки. В House Map прежние меши AlpineWorkshop скрыты. |
| [day_fleet.py](../blender/day_fleet.py) | Детали машин `truck.glb` и `manifest.json`. Используется часть исходника [lobby.py](../blender/lobby.py). Точка привязки — `Pad.CFrame * CFrame.new(0, -2.47, 0)`. В сцене под `Truck` сосуществуют `ThawFleet` и детали [festival_depot.py](../blender/festival_depot.py). |
| [festival_tree.py](../blender/festival_tree.py), [festival_snowman.py](../blender/festival_snowman.py) | Праздничное оформление. У ели сохраняйте основание, коллизию и свет. У снеговика голова и нос имеют свои центры. Меши снеговиков в дневных сценах скрыты. |

### AlpineEstate

Участок House версии 9 собирается в Blender 5.3.1 и Node.js 22+. Используйте папку `$out` из раздела «Модели». Сначала запустите [surface.py](../blender/estate/surface.py). Следующий скрипт читает `surface.json` из того же каталога.

```powershell
blender -b --factory-startup --python-exit-code 1 -P blender/estate/surface.py -- "$out/estate"
blender -b --factory-startup --python-exit-code 1 -P blender/estate/build.py -- "$out/estate"
node blender/estate/track.mjs "$out/estate"
```

| Источник | Результат |
| --- | --- |
| `surface.py` | `Surface.blend`, `Grounds.glb` с девятью мешами, `surface.json` с центрами и размерами в studs. У каждого меша своя опора в центре. При экспорте используется 0,28 м на stud. Лёд использует `SkateCuts.png` для цвета и `SkateGloss.png` для шероховатости и металличности (каналы G и B). Рисунок камней для снега пишется отдельно в `Paths.png`. |
| [build.py](../blender/estate/build.py) | `Estate.blend` с деталями участка в масштабе 1 единица на stud и `install.luau` из [шаблона](../blender/estate/install.luau). [carpentry.py](../blender/estate/carpentry.py) строит баню и дровяник, [gates.py](../blender/estate/gates.py) — открытые ворота, [drive.py](../blender/estate/drive.py) — отделку гаража, ограждение баков, вешки и слив. |
| [track.mjs](../blender/estate/track.mjs) | `DrivewayTread.png`, отпечаток шин на снегу. Скрипту хватает встроенных модулей Node.js. |

**Установка в House Map.** В Edit проверьте наличие исходного пакета `ServerStorage.SCS Chalet Grounds` и совпадение `MeshId` с таблицей `mesh_ids` в `build.py`. При замене версии сначала проверьте [архив и порядок отката](studio-world.md#alpineestate). Выполните **сгенерированный** `$out/estate/install.luau` с `REMOVE = false`. Установщик клонирует меши, компенсирует разворот импорта на 180° вокруг Y у каждой опоры и уменьшает высоту группы `Garden` до 73% относительно Y = 1. Сохраняйте исходный пакет без правок.

При изменении геометрии `Grounds.glb` сверьте новый импорт с JSON из той же сборки, обновите `mesh_ids` и заново выполните `build.py`. При замене рисунков снега обновите [ID текстур](studio-world.md#свет-и-материалы) в [SnowMeshClient](../src/house/client/SnowMeshClient.client.luau). Изгиб камней и отпечатков в `surface.py` должен совпадать с [Routes](../src/house/replicated/SnowGame/Routes.luau) и профилями `yardProfile` и `sideProfile` в [ZoneConfig](../src/house/replicated/SnowGame/ZoneConfig.luau). Сохраните просвет у третьего люка.

В локальной рабочей папке проекта референсы Flow лежат в `review/estate-8/Flow/Flow`, результаты сборки версии 9 — в `review/estate-9/model`. Эти каталоги находятся за пределами репозитория.

### Homestead

Homestead дополняет участок [AlpineEstate 9](#alpineestate) в House Map. Для [установки в Edit](studio-world.md#homestead) достаточно восьми готовых моделей ниже. Первые пять собираются в Blender 5.3 из корня репозитория. Используйте временный каталог `$out` из раздела [«Модели»](#модели).

```powershell
foreach ($name in 'ground', 'valley', 'chalet', 'rink', 'courtyard') {
    blender -b --factory-startup --python-exit-code 1 -P "blender/homestead/$name.py" -- "$out/homestead/$name"
    if ($LASTEXITCODE) { throw "Failed to build $name" }
}
```

| Экспорт и генератор | Модель в `ServerStorage` House | ID модели | Содержимое |
| --- | --- | --- | --- |
| [Ground.glb](../blender/homestead/ground.py) | `SCS April Frost` | `86179390111748` | Примятая трава, проталины у дорожек и посыпанный солью проезд |
| [SnowBasin.glb](../blender/homestead/valley.py) | `SCS Snow Basin` | `114298240377541` | Склоны, домики, скалы и дальний лес с общим атласом `Frostline` |
| [Chalet.glb](../blender/homestead/chalet.py) | `SCS Cedar House` | `118285023526946` | Окна, кровля, галереи, крыльцо и отделка гаража |
| [Rink.glb](../blender/homestead/rink.py) | `SCS Skating Pond` | `89134616896761` | Лёд, скамьи, хоккейный инвентарь и отделка бани |
| [Courtyard.glb](../blender/homestead/courtyard.py) | `SCS Snowbound Yard` | `124257865604898` | Мастерская, печь, поленница, санки, берёза и осина |
| [Fir.glb](../blender/harbor/conifers.py) | `SCS White Fir` | `130125021103293` | Хвойные деревья и рощи из [Winter Harbor](#winter-harbor) |
| [Village.glb](../blender/harbor/facades.py) | `SCS Alpine Joinery` | `83252305136064` | Дома из Winter Harbor |
| [Crags.glb](../blender/harbor/crags.py) | `SCS Granite Pass` | `128811899860975` | Три формы скал из Winter Harbor |

Для контрольных кадров добавьте `proof` после каталога вывода. У `rink.py` вариант `proof "$out/estate"` добавит баню, ворота, гирлянду и снежную кромку из `Estate.blend` и `Surface.blend`. У `courtyard.py` вариант `proof "$out/workshop/day.glb"` добавит корпус мастерской. Команды сборки этих моделей приведены выше.

Храните каждый GLB с одноимённым JSON. Сверьте имена мешей, центры габаритов и размеры в осях Roblox XYZ в studs с вызовами `kit` в [установщике](../scripts/studio-house-homestead.luau). В `Courtyard.json` шаблоны разнесены для просмотра. При переносе `center` в `kit` вычтите (8.5, 0, 6) у `Toboggan` и (17, 0, 0) у `Aspen`. У `Birch` смещения нет. Оставьте исходники в масштабе импорта. Установщик пересчитывает размеры копий из расчёта 0,28 м на stud и компенсирует разворот на 180° вокруг Y.

Маски свечения загружаются отдельно. При изменении UV-развёртки пересоберите и загрузите соответствующее изображение, затем обновите его ID в установщике и [проверке сцены](../scripts/studio-scene-check.luau). При замене атласа `Frostline` обновите в проверке `TextureID` для `SnowBasin`.

| Изображение | Название и ID | Где применяется |
| --- | --- | --- |
| `CedarGlow.png` | `SCS Cedar Windows` · `83764242186719` | Пять мешей `CedarHouse` и пять окон `Lamplight` |
| `CourtyardGlow.png` | `SCS Workshop Hearth` · `113146020558395` | `Stove`, до установки окон также `WorkshopGlass` |
| `EmissiveMask.png` | `SCS Candlelit Sashes` · `106448291316083` | Дома в `AcrossTheRoad` |

### Окна House

Подготовьте `day.glb` с соседним `day.json` по [инструкции для моделей](#модели) и `Courtyard.glb` из [Homestead](#homestead). Используйте тот же каталог `$out`.

```powershell
python blender/open_workshop.py "$out/workshop/day.glb" "$out/homestead/courtyard/Courtyard.glb" "$out/windows"
blender -b --factory-startup --python-exit-code 1 -P blender/homestead/window_lights.py -- "$out/windows"
```

| Сборка | Исходный пакет | ID модели | Состав |
| --- | --- | --- | --- |
| [Workshop.glb](../blender/open_workshop.py) | `SCS Open Workshop` | `82999979604874` | Восемь мешей корпуса со сквозными проёмами и `WorkshopTrim` |
| [WindowLights.glb](../blender/homestead/window_lights.py) | `SCS Cedar Window Light` | `140381088768462` | Переплёты `Casements` и пять окон с атласом Cedar |

Перед [установкой в House](studio-world.md#окна-house) сверьте центры и размеры из `Workshop.json` и `WindowLights.json` с таблицей `parts` в [установщике](../scripts/studio-house-windows.luau). Он повторно использует материалы сцены.

### Snowline

Пакет для [House Map поверх Homestead](studio-world.md#snowline) включает три модели со встроенными текстурами и четыре отдельных PNG для снега. Для сборки рисунка дорожек нужен `Surface.blend` из [AlpineEstate 9](#alpineestate). Если его нет, выполните команду для `surface.py` выше.

```powershell
foreach ($name in 'bough', 'bramble', 'wagon', 'powder') {
    blender -b --factory-startup --python-exit-code 1 -P "blender/snowline/$name.py" -- "$out/snowline/$name"
    if ($LASTEXITCODE) { throw "Failed to build $name" }
}
blender -b --factory-startup --python-exit-code 1 -P blender/snowline/powder_imprints.py -- "$out/estate/Surface.blend" "$out/snowline/powder"
```

| Экспорт и генератор | Модель в `ServerStorage` House | ID модели | Содержимое |
| --- | --- | --- | --- |
| [Bough.glb](../blender/snowline/bough.py) | `SCS Rime Boughs` | `103412039836423` | `SnowFir`, `SnowSpire`, `SnowBalsam` и облегчённая `SnowTimberline`. Закруглённые снежные шапки и пучки хвои заданы геометрией. |
| [Bramble.glb](../blender/snowline/bramble.py) | `SCS Winter Copse` | `131498534562979` | Три куста с камнями у основания — `Rowan`, `Hazel` и `Juniper`. |
| [Wagon.glb](../blender/snowline/wagon.py) | `SCS Alpine Touring` | `126098509917027` | Кузов, оптика, стёкла, снег, колесо, лыжи и номерные знаки. При смене цвета кузова меняйте только `Paint`. |

Для контрольных кадров трёх моделей добавьте `proof` после каталога вывода. Сохраните JSON рядом с каждым GLB. В нём записаны размеры и центры мешей в осях Roblox в studs. Деревья и кусты в Blender разнесены для просмотра. При установке используйте смещения из JSON. Материал машины собирает [wagon_bake.py](../blender/snowline/wagon_bake.py). Нос направлен вдоль +Z, четыре колеса используют один шаблон `Wheel`.

[powder.py](../blender/snowline/powder.py) создаёт бесшовные `PowderColor.png`, `PowderNormal.png` и `PowderRough.png` по 1024 × 1024 px. При новом импорте обновите ID в [установщике](../scripts/studio-house-snowline.luau). Масштаб `SCS Wind Powder` в Studio должен совпадать с `TILE` в генераторе.

[powder_imprints.py](../blender/snowline/powder_imprints.py) проецирует камни участка и рисует протектор в одном `Imprints.png`. Сохраняйте альфа-канал и прозрачные поля по краям обеих частей. При изменении пропорций атласа обновите [imprintUV](../src/house/replicated/SnowGame/SnowRelief.luau) и [проверку поверхности](../scripts/studio-snow-surface-check.luau). После импорта укажите новый ID в [SnowMeshClient](../src/house/client/SnowMeshClient.client.luau). Прежние `Paths.png` и `DrivewayTread.png` нужны для отката.

### SpringThaw

[Разбор двора](house-visual-review.md) задаёт контрольные ракурсы. [Установщик House](../scripts/studio-house-thaw.luau) добавляет шесть визуальных мешей поверх [Snowline](studio-world.md#springthaw). Все поверхности матовые или влажные за счёт карт материала. В проталинах нет плоскостей с нарисованными отражениями зданий.

Сборка проверена в Blender 5.3.1. Для плит нужен тот же исходный `Surface.blend`, что и для рисунка на снегу. Сначала собери грунт. На его развёртку опирается генератор талой воды. Путь к каталогу `soil` внутри `$thaw` значим. Для контрольных кадров добавь `proof` в конце команды сборки `rills.py`.

```powershell
$thaw = "$out/first-thaw"
blender -b --factory-startup --python-exit-code 1 -P blender/thaw/soil.py -- "$thaw/soil"
blender -b --factory-startup --python-exit-code 1 -P blender/thaw/paving.py -- "$out/estate/Surface.blend" "$thaw/paving"
blender -b --factory-startup --python-exit-code 1 -P blender/thaw/rills.py -- "$thaw"
```

| GLB | Модель в ServerStorage | ID модели | Цвет / нормали / шероховатость / металличность |
| --- | --- | --- | --- |
| [Paving.glb](../blender/thaw/paving.py) | `SCS Valais Flagstones` | `123920641773072` | `137722610183079` / `75452331325997` / `124789663602665` / `118409883767511` |
| [Soil.glb](../blender/thaw/soil.py) | `SCS First Thaw Meadow` | `114360766634418` | `132434833220376` / `132773381321876` / `85514251969202` / `107050247206666` |
| [Rills.glb](../blender/thaw/rills.py) | `SCS Courtyard Runoff` | `103319390292233` | `113936196218306` / `71944884632027` / `81307628802870` / `126967839107945` |

У `Soil` два участка с ячейками по два студа и общей картой 2048 × 2048. На студ приходится 72 пикселя без припусков. Геометрия травинок выше поверхности, поэтому высоту дёрна берём из `TOP` генератора. `Paving` использует исходные контуры 187 плит, [общий каменный материал](../blender/thaw/paving_stone.py) и три окантовки. У `Rills` 25 пятен в одном меше. Высота воды 1.027, по краям её поверхность опускается под грунт.

После новой сборки сравни центры и размеры из JSON с таблицами установщика. Для независимой установки старой версии сохрани вместе три исходных пакета и архив. В Git входят генераторы и установщик. Сами GLB и кадры контроля остаются локально.

### Winter Harbor

В Lobby в режиме Edit устанавливайте пакеты по порядку. Перед следующим этапом сверяйте атрибуты `Workspace.WinterHarbor`.

1. Базовая сцена из четырёх GLB → `Revision = 6`.
2. Машины, скалы и площадь из трёх GLB → `TrimRevision = 1`.
3. Лес, фасады и дальние склоны из четырёх GLB и двух масок → `AlpineRevision = 1`.
4. [Панорама Summit](#панорама-summit) из шести PNG → `SkyRevision = 1`.
5. [Дальний лес High Valley](#дальний-лес-high-valley) из одного GLB → `ValleyRevision = 1`.
6. [Лёд, берега и площадь Lakeside](#лёд-берега-и-площадь-lakeside) из трёх GLB → `LakesideRevision = 3`.

После шестого этапа установите [коллизии](studio-world.md#коллизии-лобби) и [Alpine Service](#alpine-service). Они не повышают `LakesideRevision`.

Для пересборки используйте `$out` из раздела «Модели». [surfaces.py](../blender/harbor/surfaces.py) создаёт исходную площадь и лёд. [build.py](../blender/harbor/build.py) запускайте отдельно для каждого набора объектов. Режимы `detail` и `awards` выбирают разные модели.

```powershell
blender -b --factory-startup --python-exit-code 1 -P blender/harbor/surfaces.py -- "$out/harbor"
blender -b --factory-startup --python-exit-code 1 -P blender/harbor/build.py -- "$out/harbor"
blender -b --factory-startup --python-exit-code 1 -P blender/harbor/build.py -- "$out/harbor" detail
blender -b --factory-startup --python-exit-code 1 -P blender/harbor/build.py -- "$out/harbor" awards
blender -b --factory-startup --python-exit-code 1 -P blender/harbor/grit.py -- "$out/harbor"
```

Для каждого GLB сохраняйте одноимённый JSON из той же сборки. В нём указаны `center` и `size` в осях Roblox и единицах studs, а также число треугольников. Оригиналы пакетов в `ServerStorage` Lobby оставляйте без изменений.

| Экспорт | Пакет и ID в Studio | Содержимое | Текстура оригинала |
| --- | --- | --- | --- |
| `Esplanade.glb` | `SCS Winter Esplanade` · `87082922520992` | 2 меша, площадь с подъёмом и замёрзший залив | Два набора PBR ниже |
| `Lakeside.glb` | `SCS Lakeside Express` · `124605012660123` | 19 мешей, [деревня](../blender/harbor/village.py), [железная и канатная дороги](../blender/harbor/rail.py), [берег](../blender/harbor/shore.py), сугроб, терраса и лестница | `Morning.png` · `137974671227845` |
| `Promenade.glb` | `SCS Harbor Trades` · `138896289166915` | 5 мешей, [лавки](../blender/harbor/market.py), [оснастка машин и дальний берег](../blender/harbor/details.py) | `Ironwood.png` · `107814943150011` |
| `Clubhouse.glb` | `SCS Summit Club` · `112671625197480` | 7 мешей, [клуб](../blender/harbor/honors.py), [награды](../blender/harbor/trophies.py), [старт и сани](../blender/harbor/chute.py), [борта и спуск](../blender/harbor/banks.py) | `Podium.png` · `110915597923903` |

**Площадь и лёд до замены покрытия.** Размеры ниже относятся к установленным копиям. У каждого меша своя развёртка на всю поверхность. Для проверки `SurfaceAppearance` сравните карты после импорта. Генератор пишет PNG с суффиксами `Day`, `Relief` и `Satin` для цвета, нормалей и шероховатости. Отдельный PNG металличности он не создаёт.

| Меш | Размер X × Y × Z, studs | ColorMap | NormalMap | RoughnessMap | MetalnessMap |
| --- | --- | --- | --- | --- | --- |
| `Piazza` | 144 × 7 × 148 | `115649302985680` | `135692460348133` | `120597537000356` | `135746916499958` |
| `Inlet` | 440 × 0,6 × 440 | `105282619370204` | `128714119405374` | `114359985800398` | `84892610432590` |

[grit.py](../blender/harbor/grit.py) собирает `Grit.png` (512 × 512), отдельное изображение `SCS Rime Detail` · `99727011917669`. В базовой сцене текстура повторяется каждые 13 studs на пяти прозрачных плоскостях `Square.Frost`. На льду `Transparency = 0.18`, на площади и спуске — 0.1.

**Свет.** Вместе с `Morning.png` собирается маска `WarmPanes.png` размером 256 × 256. В Studio это отдельное изображение `SCS Morning Window Mask` · `121374159782933`. На копиях с подсветкой окон, фонарей и поезда установщик переносит `TextureID` в `SurfaceAppearance.ColorMap` и задаёт `EmissiveMaskContent`. При изменении порядка цветов в атласе обновите маску вместе с ним. В Edit проверьте, что светятся стёкла, а на дереве и снегу нет свечения.

**Установка и проверка в Lobby.** Перед запуском [studio-harbor.luau](../scripts/studio-harbor.luau) в Edit сверьте четыре имени пакетов, список мешей и таблицу `centers` с JSON. Скрипт расставляет копии, делит исходный размер на 0,28 и компенсирует разворот импорта на 180° вокруг Y. Повторный запуск пропускает установленную сцену с `Revision = 6`. Исходные свойства, ссылки и снятые модели хранятся в `ServerStorage._HarborRollback`. Для полного восстановления используйте сохранённую до миграции копию места.

**Машины, скалы и покрытие площади.** Каждый генератор пишет GLB, JSON и три PNG. В `*ORM.png` зелёный канал задаёт шероховатость, синий — металличность. Для контрольных кадров добавьте `render` после каталога вывода у `crags.py` и `proof` у `paving.py`.

```powershell
blender -b --factory-startup --python-exit-code 1 -P blender/harbor/fleet.py -- "$out/trim"
blender -b --factory-startup --python-exit-code 1 -P blender/harbor/crags.py -- "$out/trim"
blender -b --factory-startup --python-exit-code 1 -P blender/harbor/paving.py -- "$out/trim"
```

| Экспорт и размер карт, px | Пакет и ID в Studio | ColorMap | NormalMap | RoughnessMap | MetalnessMap |
| --- | --- | --- | --- | --- | --- |
| [Fleet.glb](../blender/harbor/fleet.py) · 1536 × 1536 | `SCS Summit Motor Works` · `120564981376177` | `136413965760354` | `133640681067276` | `82080550428719` | `122764907630526` |
| [Crags.glb](../blender/harbor/crags.py) · 1024 × 1024 | `SCS Granite Pass` · `128811899860975` | `126145375956164` | `128196983770374` | `77566134235199` | `73910380469442` |
| [Paving.glb](../blender/harbor/paving.py) · 2048 × 2048 | `SCS Alpine Forecourt` · `80295229345293` | `112875866290333` | `73780919551748` | `127523863110286` | `72962668502657` |

В Lobby в Edit поместите три пакета в `ServerStorage` под именами из таблицы. Сверьте `centers` с `Fleet.json` и выполните [studio-harbor-trim.luau](../scripts/studio-harbor-trim.luau). Оригиналы остаются связанными, в сцену попадают копии мешей без `PackageLink`. Для машин скрипт делит размеры импорта на 0,28 и компенсирует разворот на 180° вокруг Y. Скалы и площадь наследуют размеры и положение прежних объектов.

- У пяти машин общие `RunningGear` (ширина 16,7 studs), `Hauler` и `Moldboard`. Кабины `Spruce` стоят на 01 и 05, `Ochre` — на 02–04. [coachwork.py](../blender/harbor/coachwork.py) собирает для них атлас из 16 полос по 96 px.
- Для 79 исходных скал и 15 дополнительных у виадука и канатки используются `Slate`, `Gneiss` и `Scree`. Исходный размер каждой формы — 19,42832 × 13,86196 × 14,64488 studs.
- `Paving` заменяет `Square.Piazza` под прежним именем и сохраняет размер 144 × 7 × 148 studs. В `paving.py` стоянки расходятся веером с шагом 15°, расстояние между колёсами одной оси равно 14,3 studs. При переносе площадок пересоберите покрытие. Пробная версия `SCS Snowbound Square` · `126888624462600` для установки не нужна.

После установки проверьте `WinterHarbor.TrimRevision = 1` и `ServerStorage._HarborTrimRollback` со снятыми объектами и записями для восстановления. Если есть только один из этих признаков, разберите незавершённую установку. При наличии обоих повторный запуск ничего не меняет.

**Лес, фасады и дальние склоны.** Для контрольных кадров добавьте после каталога вывода `render` у `conifers.py` и `arcade.py`, `proof` у `facades.py`. [joinery.py](../blender/harbor/joinery.py) вызывается из `arcade.py`.

```powershell
blender -b --factory-startup --python-exit-code 1 -P blender/harbor/conifers.py -- "$out/alpenglow"
blender -b --factory-startup --python-exit-code 1 -P blender/harbor/facades.py -- "$out/alpenglow"
blender -b --factory-startup --python-exit-code 1 -P blender/harbor/arcade.py -- "$out/alpenglow"
blender -b --factory-startup --python-exit-code 1 -P blender/harbor/foothills.py -- "$out/alpenglow"
```

| Экспорт и размер карт, px | Пакет и ID в Studio | ColorMap или TextureID | NormalMap | RoughnessMap | MetalnessMap |
| --- | --- | --- | --- | --- | --- |
| [Fir.glb](../blender/harbor/conifers.py) · 1024 × 1024 | `SCS White Fir` · `130125021103293` | `94087763858108` | `72159387125046` | `122367435412704` | `85570459260543` |
| [Village.glb](../blender/harbor/facades.py) · 1728 × 1728 | `SCS Alpine Joinery` · `83252305136064` | `123262856631051` | `71311014641582` | `103162075366409` | `72954743847672` |
| [Arcade.glb](../blender/harbor/arcade.py) · 2048 × 2048 | `SCS Railway Arcade` · `123852358374711` | `117030125850977` | `102302642040994` | `111505983563760` | `133508874353855` |
| [Foothills.glb](../blender/harbor/foothills.py) · 2048 × 1024 | `SCS Hinterland` · `86402921998546` | `TextureID` · `78322095597624` | — | — | — |

- Для проверки масштаба разделите `Size` импортированных мешей на 0,28. В studs ожидаются высота `Fir` 26,12 и ширина по X у `Chalet` 32,413, `Lodge` 25,781 и `Divide` 1189,179. Сверьте таблицу `centers` с JSON, включая отдельные смещения дальних склонов `Moraine` и `Divide`.
- Маски `SurfaceAppearance.EmissiveMaskContent` загружаются отдельно. Для `Chalet`, `Cottage` и `Workshop` используется `EmissiveMask.png` (1728 × 1728) · `SCS Candlelit Sashes` · `106448291316083`. Для `Lodge`, `Outfitter`, `Shop` и `Station` — `ArcadeGlow.png` (256 × 256) · `SCS Arcade Lights` · `128739576584212`.

После `TrimRevision = 1` поместите четыре пакета из таблицы в `ServerStorage`. В Edit выполните [studio-harbor-alpenglow.luau](../scripts/studio-harbor-alpenglow.luau). Скрипт расставляет копии с поправкой на разворот импорта на 180° вокруг Y, сохраняет мировые координаты `Attachment` и настраивает освещение. Он заменяет 233 дерева, 22 рощи и 23 здания, добавляет ещё четыре рощи, 15 скал, два дальних склона и основание верхней станции. В итоговой сцене 26 рощ и 94 скалы. Имена `Pine` и `Copse` сохраняются, вариант меша указан в атрибуте `AlpineSource`. Проверьте `WinterHarbor.AlpineRevision = 1` и наличие `ServerStorage._AlpineRollback`.

**Проверка сцены**

- После установки [Alpine Service](studio-world.md#alpine-service) выполните [studio-scene-check.luau](../scripts/studio-scene-check.luau) в Edit. Коллизии проходов и льда проверяйте отдельно в `WinterHarbor.Walkable`.
- Для движения поезда и двух кабин [PlazaClient](../src/lobby/client/PlazaClient.client.luau) ищет тег `HarborLine` на `MountainLine`. Сохраните на этой модели атрибуты `Rail`, `Lift`, `Guide1…6` и `Sag1…5`, а у `Train`, `Uphill` и `Downhill` — `Mount`. В Play проверьте вход поезда в тоннели и совпадение подвесов с тросами.

**При расширении набережной** собирайте новые участки из повторяемых секций с одинаковым шагом, как пролёты виадука по 32 studs. [Модульная архитектура Roblox](https://create.roblox.com/docs/resources/beyond-the-dark/building-architecture). Клонируйте одинаковые меши с общими ID и материалами, чтобы движок мог объединять их отрисовку. [Оптимизация отрисовки](https://create.roblox.com/docs/performance-optimization/improve). Маску свечения задавайте при сборке в Edit, поскольку запись свойства требует прав плагина. [SurfaceAppearance.EmissiveMaskContent](https://create.roblox.com/docs/reference/engine/classes/SurfaceAppearance#EmissiveMaskContent).

### Alpine Service

[Генератор](../blender/harbor/build.py) собирает `Service.glb` для почтового ящика и посадок и `Saddlery.glb` для мастерской House. Используйте переменную `$out` из раздела «Модели».

```powershell
blender -b --factory-startup --python-exit-code 1 -P blender/harbor/build.py -- "$out/service" service
blender -b --factory-startup --python-exit-code 1 -P blender/harbor/build.py -- "$out/service" canvas
```

- [workbench.py](../blender/harbor/workbench.py) строит мастерскую рюкзаков `Saddlery`, почтовый ящик с посылкой `Parcels` и отдельный флажок `Pennant`. Почта использует `WaxedCanvas.png` (`99197699825543`), новая мастерская с открытой сумкой и подвешенным рюкзаком использует `Oilcloth.png` (`131691541221732`) с матовым `Fabric`. Атласы встроены в модели. Из первого импорта в `ServerStorage` остался пробный меш лавки. Генератор его больше не собирает.
- [surface.py](../blender/estate/surface.py) в режиме `beds(clear_gate=True)` сдвигает и сжимает посадку возле петли садовой калитки. В каждом из четырёх мешей объединены все посадки. Для остальных сохраняется прежний разброс. Обычная сборка `Grounds.glb` по-прежнему даёт исходную геометрию. Установщик переносит материал, цвет, тени и высоту с прежних экземпляров.

Сохраните `Service.json` и `Saddlery.json` рядом с GLB. Для уже загруженных моделей `115506531961292` и `112280896734856` используйте [studio-service.luau](../scripts/studio-service.luau) в каждой карте. [Установка и порядок отката](studio-world.md#alpine-service).

### Техника и снег
- [Лопата](../blender/shovel.py) имеет две [сборки](../blender/exports/shovel/). В игре используется A. Начало координат — середина D-рукоятки. После изменения формы любого инструмента сверьте ширину лезвия или раструба с таблицей `widths` в [ToolClearance](../src/house/replicated/SnowGame/ToolClearance.luau) и положение `Nozzle` относительно `Handle`.
- [Движок](../blender/snow_pusher.py) и [снегоуборщик](../blender/snowblower.py) создают `snow_pusher.glb` и `snowblower.glb` с метаданными. Сохраните `Handle`, `Grip` и `Nozzle`. После правок трубы сверьте её край с `outlet` и `tangent` в [SnowParticles](../src/house/client/SnowParticles.client.luau).
- [snow_pile.py](../blender/snow_pile.py) создаёт [кучу с картами цвета, нормалей и шероховатости](../blender/exports/snow_pile/). Пять [форм комьев](../blender/exports/snow_chunks/) используются отдельно для броска лопатой. [Снимки вариантов](../blender/renders/shovel-fx/) помогают сравнить силуэты.
- [backpack_shop.py](../blender/backpack_shop.py) строит [исходную лавку](../blender/backpack_shop.blend). Текущая витрина входит в [Alpine Service](#alpine-service).

### Плавилки

[snowmelter.py](../blender/snowmelter.py) строит [основную плавилку](../blender/snowmelter.blend). Для отдельной сборки слива и топки используйте режим `drain` и каталог `$out` из раздела «Модели».

```powershell
blender --background --factory-startup --python blender/snowmelter.py -- "$out/melter" drain
```

[melter_drain.py](../blender/melter_drain.py) собирает сосульки, угли, маховик, арматуру медного слива, чугунную чашу и воду. В `DrainWorks.glb` 11 мешей без текстур, 6510 треугольников. В `drain.json` записаны центры и размеры мешей в координатах Roblox. Пакет `SCS Meltwater Works` (`80839807938324`) используется [в обеих плавилках House](studio-world.md#сдача-снега-и-покупки).

[LateDropModel.rbxmx](../src/house/server/SnowGame/LateDropModel.rbxmx) содержит десять мешей боковой плавилки в масштабе 0,39. Сервер добавляет копию `DrainWorks` по бетонному основанию. Начало координат под воронкой, топка обращена вдоль −X, слив вдоль −Z. При изменении модели перенесите в [LateDropClient](../src/house/client/LateDropClient.client.luau) смещения пара и света. [late_drop.blend](../blender/late_drop.blend) хранит прежний вариант.

## Небо и материалы

### Панорама Summit

В Lobby с `AlpineRevision = 1` выполните [studio-harbor-sky.luau](../scripts/studio-harbor-sky.luau) в Edit. Установщик использует готовые [ID граней](studio-world.md#свет-и-материалы). Для установки исходная панорама и повторная загрузка не нужны. В `ServerStorage._HarborSkyRollback` остаются копии `WinterSky` и `Atmosphere`. Для отката запустите тот же файл с `REMOVE = true`. Скрипт проверяет ID, поворот и изменяемые параметры дымки до записи. Если значения разошлись, сначала сверьте ручные правки.

Для пересборки нужен исходный JPEG из Flow размером 2720 × 1530 с окончанием имени `99c3eeb4.jpg`. Файл хранится вне репозитория. [HarborSky.cs](../scripts/HarborSky.cs) проецирует его на шесть граней по 1536 × 1536 пикселей. Это обычная цветная текстура неба. Свет и дымку настраивает Studio. В PowerShell на Windows задайте `$panorama` как полный путь к оригиналу и используйте каталог `$out` из раздела «Модели».

```powershell
$compiler = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
$tool = Join-Path $out 'HarborSky.exe'
& $compiler /nologo /optimize+ /r:System.Drawing.dll /out:$tool scripts\HarborSky.cs
if ($LASTEXITCODE) { throw 'Sky compiler failed' }
& $tool $panorama "$out/Summit" 1536 1074 614
if ($LASTEXITCODE) { throw 'Sky projection failed' }
```

Последние два числа задают пик на исходнике в пикселях от левого верхнего угла. Размер `0` даёт только пробные виды `RawView`, `RawJoin`, `Harbor` и `Join`. Полная сборка сверяет цвета на 12 рёбрах и в 8 углах. Загружайте только `Skybox*.png` по названиям свойств. Код учитывает поворот полярных граней в Studio и разворот неба на −90° вокруг Y. Используйте `SkyboxOrientation = (4, −90, 0)`. Наклон на 4° поднимает хребет над лесом. Для уже загруженных изображений берите ID из таблицы, потому что суффиксы исходных названий четырёх боковых граней в аккаунте соответствуют направлениям до разворота.

В Studio проверьте вершину над поездом с площади, затем поднимите камеру со льда и от павильона наград. Облака должны переходить через верхние углы без цветных клиньев.

### Дальний лес High Valley

После установки Summit (`WinterHarbor.SkyRevision = 1`) проверьте в `ServerStorage` исходный пакет `SCS High Valley` · `136531837337683`. Все пять мешей используют один атлас `PowderPines` размером 2048 × 2048 px, `TextureID` · `107455003650613`. Сохраните исходный пакет. В Lobby в режиме Edit выполните [studio-harbor-valley.luau](../scripts/studio-harbor-valley.luau) и проверьте `WinterHarbor.ValleyRevision = 1`.

Для пересборки запустите [high_valley.py](../blender/harbor/high_valley.py) с каталогом `$out` из раздела «Модели».

```powershell
blender -b --factory-startup --python-exit-code 1 -P blender/harbor/high_valley.py -- "$out/valley"
```

Генератор сохраняет `HighValley.glb`, атлас `PowderPines.png` и `HighValley.json` с центрами, размерами и числом треугольников каждого меша. Два кольца склонов `Foothill` и `Saddle` несут 3 076 объёмных елей. В `Larches` собраны 712 деревьев, в `Treeline` — 804, в `Thicket` — ещё 1 560 небольших елей на обоих склонах. Всего у пяти мешей 65 472 треугольника.

Перед откатом High Valley снимите [Lakeside](#лёд-берега-и-площадь-lakeside), если он установлен. Запустите установщик High Valley в Edit с `REMOVE = true`. Он вернёт `Moraine` и `Divide` из `ServerStorage._ValleyRollback` в `WinterHarbor.Slopes` и восстановит максимальную дистанцию камеры из атрибута архива `CameraMaxZoomDistance` (в исходной сцене 128 studs). Снимайте панораму последней. Установщик High Valley проверяет `SkyRevision = 1` даже при откате. [Стартовый ракурс](studio-world.md#lobby) задаёт клиентский скрипт через Rojo. Откат сцены его не затрагивает.

### Лёд, берега и площадь Lakeside

В Lobby с `WinterHarbor.ValleyRevision = 1` проверьте три исходных пакета в `ServerStorage`. Запустите [studio-harbor-lakeside.luau](../scripts/studio-harbor-lakeside.luau) в Edit с `REMOVE = false`. На версии 1 этот же запуск обновит поезд и освободит проём западного тоннеля. На версии 2 установщик обновит только снег у колёс и последнего вагона, сохранив фары и склон. После установки проверьте `WinterHarbor.LakesideRevision = 3` и архив `ServerStorage._LakesideRollback`. Для возврата к High Valley запустите тот же файл с `REMOVE = true`.

| Экспорт | Пакет и ID в Studio | Где проверить в `WinterHarbor` |
| --- | --- | --- |
| [Glacier.glb](../blender/harbor/glacier.py) | `SCS Glacier Bay` · `136046689315152` | `Waterfront.Inlet` · 440 × 0,6 × 440 studs |
| [Littoral.glb](../blender/harbor/littoral.py) | `SCS Lakeshore` · `84695385486277` | `Lakeside` · кромка снега у воды и русло под виадуком |
| [Promenade.glb](../blender/harbor/promenade.py) | `SCS Winter Promenade` · `71864647597332` | `Square.Piazza` · 144 × 7 × 148 studs |

Для обоих мешей берега установщик берёт исправленную карту цвета `RimeEdge.png` · `109364537719148` из сборки `littoral.py` и карту нормалей `SCS Fresh Powder` · `139382094214409`. На длинном склоне исходный материал давал полосы. Шероховатость и металличность остаются из GLB. На площади и льду отдельный слой инея снят, на улице `Lane` он сохранён.

Держите новую площадь отдельно от базового пакета `SCS Harbor Trades`. Оба генератора пишут файл `Promenade.glb`. Для пересборки используйте `$out` из раздела «Модели».

```powershell
blender -b --factory-startup --python-exit-code 1 -P blender/harbor/glacier.py -- "$out/lakeside/ice"
blender -b --factory-startup --python-exit-code 1 -P blender/harbor/littoral.py -- "$out/lakeside/banks"
blender -b --factory-startup --python-exit-code 1 -P blender/harbor/promenade.py -- "$out/lakeside/square"
```

Для контрольных кадров добавьте `proof` после каталога вывода у `glacier.py` и `promenade.py`. Трещины у свай, тени лодок и силуэт арок на льду запечены в текстуру. При переносе причалов или виадука обновите привязки в `glacier.py`. При переносе стоянок сверьте следы шин с колёсами всех пяти машин в `promenade.py`.

### Дневное небо и материалы

```powershell
blender -b --factory-startup --python-exit-code 1 -P blender/winter_day.py -- "$out/sky" 1536
blender -b --factory-startup --python-exit-code 1 -P blender/winter_materials/build.py -- "$out/surfaces"
```

[winter_day.py](../blender/winter_day.py) строит два комплекта по шесть граней, `clear` и `slate`. [alpine_sky.py](../blender/alpine_sky.py) рассчитывает горы, использует [skybox.py](../blender/skybox.py) и проверяет 12 пар рёбер. В House для дневного варианта до [Homestead](#homestead) боковые грани в Studio меняются местами. Файл `alpine_rt.png` идёт в `SkyboxLf`, а `alpine_lf.png` — в `SkyboxRt`. К граням Summit эта перестановка не применяется.

[build.py](../blender/winter_materials/build.py) также работает с обычным Python и NumPy. Для такого запуска оставьте разделитель `--` перед каталогом вывода.

| Папка | Что получается |
| --- | --- |
| [timber](../blender/winter_materials/timber.py) | Цвет, нормали и шероховатость дерева. Для штукатурки — цвет и нормали. |
| [enamel](../blender/winter_materials/enamel.py), [powder](../blender/winter_materials/powder.py) | Наборы `color`, `normal`, `rough` для эмали и снега. |
| [apron](../blender/winter_materials/apron.py) | Покрытие прежнего депо, `apron.glb` и карты `road_color`, `road_normal`, `road_rough`, `road_orm`. Для этого GLB используется 0,28 м на stud. Площадь [Winter Harbor](#winter-harbor) собирается отдельно. |
| `wet` | Повторный запуск `apron.py` с `--wet` даёт альтернативные цвет и шероховатость на той же развёртке. |

### Сияние в House

В Edit оставьте дневной `WinterSky`. В Play [AuroraSky](../src/house/replicated/SnowGame/AuroraSky.luau) подменяет шесть граней на время события в полном заказе и сохраняет поворот неба House. Новый импорт для установки кода не нужен.

| PNG | ID в Roblox |
| --- | --- |
| `NightFt` | `97770601030833` |
| `NightBk` | `72664863756720` |
| `NightLf` | `82627269483071` |
| `NightRt` | `83518105044614` |
| `NightUp` | `137447964745183` |
| `NightDn` | `80171046406053` |
| `Threads` | `115579687511672` |

Для пересборки укажите в `$panorama` тот же исходный JPEG, что для [Summit](#панорама-summit). [ridge.py](../blender/aurora/ridge.py) использует контур гор именно этого кадра. [curtains.py](../blender/aurora/curtains.py) задаёт десять складок в пространстве и рассчитывает свет вдоль каждого луча. [bake.py](../blender/aurora/bake.py) добавляет звёзды и проецирует результат на куб.

```powershell
blender -b --factory-startup --threads 4 --python-exit-code 1 -P blender/aurora/bake.py -- "$out/aurora" "$panorama" 1536
```

Размер `0` даёт три пробных вида и текстуру движения. При размере `1536` сборка также сверяет 12 рёбер и 8 углов, пишет шесть граней и сохраняет геометрию в `FoldStudy.blend`. При замене ассетов переносите только `Night*.png` и `Threads.png`. У последней размер 512 × 1024, зелёная кромка у левого края. Восемь поверхностей используют одну текстуру. В Play они поворачиваются и плавно смещаются в небе. Проверьте с катка и от калитки, что зелёная кромка внизу, лучи направлены вверх и хребет остаётся на месте при смене неба.

## Иллюстрации интерфейса

Нужны Node.js и пакет `sharp`. В репозитории нет отдельного манифеста npm для генераторов. Если `sharp` не установлен, его можно поставить в выделенную папку из примера выше. Команды используют PowerShell и переменную `$out` из раздела «Модели».

```powershell
New-Item -ItemType Directory -Path "$out/deps" -Force | Out-Null
npm install --prefix "$out/deps" --no-save --no-package-lock sharp
$previousNodePath = $env:NODE_PATH
try {
    $env:NODE_PATH = "$out/deps/node_modules"
    node assets/ui/dispatch.cjs "$out/ui/dispatch.png"
    node assets/ui/postcard.cjs "$out/ui/postcard.png"
    node assets/ui/arrivals.cjs "$out/ui/arrival"
    node assets/ui/interiors.cjs "$out/ui"
    node assets/ui/keepsakes.cjs "$out/ui"
    node assets/ui/tools.cjs "$out/ui"
} finally {
    $env:NODE_PATH = $previousNodePath
}
```

Для [заставок](../src/shared/first/Postcard.luau) запустите [arrivals.cjs](../assets/ui/arrivals.cjs) из команды выше. Он рисует две панорамы из векторных оригиналов. Полные PNG нужны для просмотра. В Roblox загружаются только три части на карту из подкаталога `plates`. Каждая часть шириной 1024 пикселя содержит по четыре запасных пикселя слева и справа для фильтрации на стыках. Отступ по X равен 4, видимая ширина равна 1016.

| Карта | Размер панорамы | ID частей слева направо |
| --- | --- | --- |
| House | 3048 × 828 | `78072205743818`, `97843230953230`, `82214632461672` |
| Lobby | 3048 × 726 | `114362384952689`, `138403568128629`, `88526549089986` |

| Вход | Выход и привязка в [Ui](../src/shared/replicated/Ui/init.luau) |
| --- | --- |
| [dispatch.cjs](../assets/ui/dispatch.cjs) и [dispatch.svg](../assets/ui/dispatch.svg) | Одноцветные значки `Ui.ATLAS`, 1024 × 1024 с шагом 128 px. Порядок соответствует `Ui.Icons`. |
| [postcard.cjs](../assets/ui/postcard.cjs), [stamp-art.cjs](../assets/ui/stamp-art.cjs), [yard-art.cjs](../assets/ui/yard-art.cjs) | `POSTCARD` — марки, билет, рисунки рюкзака и журнала, панорама. |
| [interiors.cjs](../assets/ui/interiors.cjs), [souvenirs.cjs](../assets/ui/souvenirs.cjs), [chalet-mail.cjs](../assets/ui/chalet-mail.cjs) | `souvenirs.png` соответствует `SOUVENIRS`, `winter-press.png` — `STATIONERY`. |
| [keepsakes.cjs](../assets/ui/keepsakes.cjs) | `Keepsakes.png`, четыре колонки, 816 × 1020 px. `proof.png` служит для просмотра. |
| [tools.cjs](../assets/ui/tools.cjs) | Четыре отдельных PNG по игровым ID. `Hand` → `ToolHand`, `Shovel` → `ToolShovel`, `Blower` → `ToolSnowPusher`, `Vacuum` → `ToolSnowblower`. `tools-preview.png` — лист сравнения. |

Сверяйте координаты вырезов и отступы между ячейками с `Ui.setIcon` и `setPrint`. При смене текстуры инструмента поменяйте также `TextureId` у соответствующего Tool в House Map. Проверяйте и штатный рюкзак Roblox, и пиктограмму на кнопке уборки. Цена определяется конфигурацией игры или ответом Marketplace. Строки интерфейса берутся из локализации.

### Предыдущие наборы

[art/icons](../art/icons/) хранит 52 исходных SVG и соответствующие размеры 256 и 512 px. Отдельные изображения, в том числе Robux, по-прежнему выбираются через `Ui.Images`. Для проверки экспорта конкретных старых SVG используйте [render.js](../art/icons/gen/render.js) с `@resvg/resvg-js` и списком имён без расширений. Например, при доступном пакете выполните `node art/icons/gen/render.js art/icons/svg "$out/legacy" sample.png cash,backpack`.

[build.sh](../art/icons/gen/build.sh) объединяет `gen.js` и фрагменты `icons_*.js` в порядке имён. Запускайте из копии `art/icons/gen` с созданным каталогом `out`. Скрипт записывает `all.js` и результаты рядом с собой. [Старый лист](../assets/ui/icons.svg) и [его PNG](../assets/ui/icons.png) предшествуют `dispatch.svg`.

## Паспорта экспортов и архив

Генераторы вывесок пишут в фиксированные каталоги. Скрипты для ценника сарая, лавки рюкзаков, плавилки и стендов ×2 содержат машинозависимые пути в `ROOT`. Проверяйте их до запуска. Для повторной сборки используйте отдельную рабочую копию, сохраните исходный FBX и JSON из одного запуска. RBXM хранит размещённую геометрию и ссылки на меши. Перед восстановлением сравните модель с одноимённым экземпляром в Studio, сохраните действующие якоря, теги и промпты. Проверьте, что после загрузки есть ровно одна рабочая лицевая поверхность для каждой подписи.

| Объект | Где искать |
| --- | --- |
| Три полки инструментов | [Монтаж и резервные версии](../blender/exports/shed_price_plaque/README.md) · [Первая примерка](../blender/renders/shed_price_plaque/ui-refinement/README.md) · [Сетка](../blender/renders/shed_price_plaque/fixed-grid/README.md) · [Все полки](../blender/renders/shed_price_plaque/all-shelves/README.md) |
| Лавка рюкзаков | [Фасад и ярлык](../blender/exports/upgrade_stall_signage/README.md) · [Кадры](../blender/renders/upgrade_stall_signage/README.md) |
| Плавилка и подставки пропусков | [Шильд и первый стенд ×2](../blender/exports/winter_industrial_signs/README.md) · [Auto Sell и VIP](../blender/exports/house_pass_displays/README.md) |
| Стенд ×2 Cash | [Установленный вариант](../blender/exports/x2_cash_stand_integrated/README.md) · [Предыдущая конструкция](../blender/exports/x2_cash_stand_v2/README.md) |
| Депо | [Вывески, рекорды и архив кассет](../blender/exports/lobby_signage/README.md) · [Пробное табло Queue3](../blender/exports/truck_display_inset/README.md) |

Для повторной сборки альбомов ценников с `compose-preview.ps1` потребуются Windows, System.Drawing и Segoe UI. Скопируйте в пустой каталог скрипт с исходными JPEG. Скрипты читают файлы из своей папки и сохраняют готовые листы только под свободными именами.
