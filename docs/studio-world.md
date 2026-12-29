# Мир в Roblox Studio

House Map и Lobby входят в один experience `10769386775`. Параметры ниже относятся к картам в режиме **Edit**. Изменения во время матча описаны отдельно в [механиках игры](systems.md).

| Задача | Где искать |
| --- | --- |
| Перенести точку сдачи, лавку или калитку | [Участок House Map](#house-map) |
| Установить или откатить оформление House Map | [Homestead](#homestead), [Snowline](#snowline), [SpringThaw](#springthaw), [Lamplight](#lamplight), [Skate](#skate), [Alpine Service](#alpine-service), [окна House](#окна-house). Откат в обратном порядке. |
| Сопоставить инструмент, витрину и иконку | [Инструменты](#инструменты) |
| Найти номер грузовика, площадку очереди и табло | [Депо Lobby](#lobby) |
| Восстановить освещение или проверить покрытие | [Свет и материалы](#свет-и-материалы) |
| Найти шаблоны и импортированные модели | [Пакеты и старые копии](#пакеты-и-старые-копии) и [источники графики](art.md) |

## Где хранится мир

Rojo управляет деревьями скриптов из [house.project.json](../house.project.json) и [lobby.project.json](../lobby.project.json). Сборка в CI не содержит расстановку из `Workspace`, свет, материалы, экземпляры в `ServerStorage` или свойства камеры игрока. Для их восстановления нужна копия соответствующего места. Олег делает резервные копии и публикует обе карты.

При переносе старой сцены запускай файлы по одному в Edit после подключения Rojo. В House с AlpineEstate 9 сначала подготовь [двор и выезд](../scripts/studio-house-world.luau) и [вывески и шаблоны инструментов](../scripts/studio-house-signs.luau). Затем установи [Homestead](#homestead), [Snowline](#snowline), [SpringThaw](#springthaw), [Lamplight](#lamplight), [Skate](#skate), [Alpine Service](#alpine-service) и [окна House](#окна-house).

В Lobby сначала подготовь [грузовики и указатели](../scripts/studio-lobby-signs.luau) и [рекорды и маркер награды](../scripts/studio-lobby-extras.luau). Сверь [пакеты Winter Harbor](art.md#winter-harbor) и продолжи с нужного этапа.

| Текущее состояние | Что установить |
| --- | --- |
| Старое депо | Четыре пакета и две текстуры, затем [Winter Harbor](../scripts/studio-harbor.luau) |
| `Revision = 6` | Три пакета и [обновление машин, скал и площади](../scripts/studio-harbor-trim.luau) |
| `TrimRevision = 1` | Четыре пакета, две маски окон и [обновление леса, фасадов и света](../scripts/studio-harbor-alpenglow.luau) |
| `AlpineRevision = 1` | [Панорама Summit](art.md#панорама-summit) |
| `SkyRevision = 1` | [Дальний лес High Valley](art.md#дальний-лес-high-valley) |
| `ValleyRevision = 1` | [Лёд, берега и площадь Lakeside](art.md#лёд-берега-и-площадь-lakeside) |
| `LakesideRevision = 3` | [Коллизии лобби](#коллизии-лобби) |
| `HarborCollisions.Revision = 2` | [Alpine Service](#alpine-service) |

Каждый скрипт проверяет место и структуру объектов. На подготовленных картах повторный запуск оставляет их без изменений. В каждой карте запусти [проверку сцены](../scripts/studio-scene-check.luau) в Edit, затем проверь в Play оба места по отдельности с [TestSave](../CLAUDE.md#saves-and-testsave).

На обеих картах в Edit включён стриминг с радиусами `64 / 1024` studs (`StreamingMinRadius / StreamingTargetRadius`). В House модель `Homestead.SnowBasin` использует `ModelStreamingMode.Persistent`. В Lobby старый город хранится в архиве, а для `WinterHarbor.MountainLine` выбран `Atomic`. На клиенте проверяй наличие отдельных витрин и подписей при подгрузке. Пустой `StarterGui` здесь нормален. Окна создаются клиентскими скриптами.

Далее пути к объектам начинаются от `Workspace`, если служба не указана. Координаты даны в studs в порядке X, Y, Z. В таблицах размеры перечислены в том же порядке.

## Alpine Service

В каждой карте после её основных этапов помести один и тот же [пакет](art.md#alpine-service) `SCS Alpine Service` (модель `115506531961292`) в `ServerStorage`. В House дополнительно помести туда `SCS Canvas Workshop` (`112280896734856`). Оставь исходники и их связи с пакетами нетронутыми. В Edit запусти [studio-service.luau](../scripts/studio-service.luau) с `undo = false`. Установщик сверяет ID мешей и текстуру почты `99197699825543` или мастерской `131691541221732`, затем ставит копии без коллизий. Новая модель и папка `ServerStorage._BeforeService` получают одинаковый `SourceId`. При повторном запуске на готовой карте скрипт проверяет состояние и возвращает `Service already installed`.

| Карта | В мире | В `_BeforeService` |
| --- | --- | --- |
| House | `Thaw.Supplies.Saddlery` с подвесным светильником и четыре меша в `AlpineEstate.Garden`. Камни, снег, ветки и стебли у садовой калитки сдвинуты к западу от петли. | Прежняя модель `Supplies` и четыре исходных меша сада |
| Lobby | `WinterHarbor.Square.CalendarPost` с ящиком `Parcels` и флажком `Pennant`. [Подготовка рекордов](../scripts/studio-lobby-extras.luau) распознаёт стойку и пропускает создание старого маркера. | Прежний `DailyMarker` с дочерним `Gift` без активного тега |

**Откат и повторная установка.** Запусти тот же файл с `undo = true` в нужной карте. Он возвращает исходные экземпляры и в Lobby восстанавливает тег на `Gift`. Для повторной установки или повторного импорта той же модели используй этот же скрипт с `undo = false`. При смене ID сверь исходник, установщик и [проверку сцены](../scripts/studio-scene-check.luau). В House выполни итоговую проверку после [установки окон](#окна-house).

- В House сначала сними [окна House](#окна-house), затем Alpine Service до отката AlpineEstate и расстановки лавки. Их архивы ссылаются на прежние экземпляры. При полном откате следуй [порядку снятия оформления](#alpineestate).
- В Lobby при полном откате сначала сними Alpine Service, затем [коллизии](#коллизии-лобби), Lakeside, High Valley и Summit. Верни старый маркер до замены `Lodge`. Если оставляешь прежний календарь, синхронизируй совместимую версию `LobbyHudClient` через Rojo. Текущий клиент меняет видимость флажка и не перекрашивает `Gift`.

## House Map

Камера `StarterPlayer.CameraMode = LockFirstPerson`, минимальная и максимальная дистанции 0,5. Старт игрока — `SpawnLocation` в `(0, 1.5, 37)`. Журнал и магазин освобождают курсор на время работы с окном.

### Homestead

Устанавливай Homestead в **House Map** (`77433112786408`) в режиме **Edit** поверх [AlpineEstate 9](#alpineestate). При переносе старой сцены сначала выполни [studio-house-world.luau](../scripts/studio-house-world.luau). Ему нужна исходная модель `Blockout.Neighborhood`.

1. Помести [восемь исходных моделей](art.md#homestead) непосредственно в `ServerStorage` House под именами из таблицы. Установщик находит меши по имени и назначает маски свечения копиям. Сохрани исходники без изменений.
2. Выполни [studio-house-homestead.luau](../scripts/studio-house-homestead.luau) с `REMOVE = false`. Ожидаются 178 деталей, атрибут `Revision = 1` на `Workspace.Homestead` и архив `ServerStorage._HomesteadRollback`. Повторный запуск возвращает `Already installed`. Место публикует только Олег.
3. После установки всех слоёв до [окон House](#окна-house) включительно в Edit запусти [проверку сцены](../scripts/studio-scene-check.luau) и [проверку участка](../scripts/studio-lot-check.luau). В Play с [TestSave](../CLAUDE.md#saves-and-testsave) проверь подсказки магазинов, расчищенные дорожки, лёд, подсветку зон и вид через дорогу.

| Внутри `Workspace.Homestead` | Что проверить |
| --- | --- |
| `SnowBasin`, `AcrossTheRoad`, `Woodland` | У горного фона режим `Persistent`. Препятствиями остаются три исходных ствола `Blockout.Trees.Pine.TrunkCollision`. |
| `GardenFirs` | 38 хвойных деревьев на местах стволов из `AlpineLight.DwarfPines` и `AlpineEstate.Needles`. Обе исходные группы хранятся в архиве. |
| `FirstThaw` | `YardThaw` и `SideThaw` повторяют изгибы дорожек. В `SaltedDrive` оставлен вырез для решётки при Z = 8. Плиты и игровые поля снега сохранены. |
| `CedarHouse`, `Workshop` | Отделка совмещена с прежними корпусами дома и мастерской. Подсказки и цены полок остаются в `ToolShop`. |
| `Rink`, `Toboggans` | `PondGlass` повторяет форму скрытого `AlpineEstate.Pond.Lake`. Сохранены `Floe`, `Goal`, `Festoon` и коллизии скамеек при X = ±8, Z = −97. Шаблон `Toboggan` заменяет три модели санок. |

У всех новых мешей включён `Anchored` и выключены `CanCollide`, `CanQuery` и `CanTouch`. У моделей `FirstThaw`, `CedarHouse`, `Workshop` и `Rink` режим стриминга `Atomic`.

**Откат.** В архиве каждая запись `Park` хранит снятый объект и ссылку на его прежнего родителя. Там находятся `Blockout.Town`, `Blockout.Neighborhood`, `AlpineLight.FirLine`, снятые деревья, детали скамеек, санки и соседние проезды. В `Properties` сохранены прежние настройки освещения и прозрачность льда, в дочерних `Installed` — значения после установки.

Перед откатом Homestead сними [окна House](#окна-house), [Alpine Service](#alpine-service), [Skate](#skate), [Lamplight](#lamplight), [SpringThaw](#springthaw) и [Snowline](#snowline). Затем запусти установщик Homestead с `REMOVE = true` и проверь ответ `Restored original House scene`. При расхождении числа записей архива (`Count`), числа потомков сцены (`SceneSize`) или значений `Installed` сначала сверь ручные правки. Удаление папки `Homestead` вручную оставит прежние объекты в архиве и изменённый свет в сцене.

### Snowline

1. В House Map в **Edit** проверь атрибут `Revision = 1` у `Workspace.Homestead`. Помести [три модели Snowline](art.md#snowline) в `ServerStorage` под именами из таблицы.
2. Запусти [studio-house-snowline.luau](../scripts/studio-house-snowline.luau) с `REMOVE = false`. Проверь атрибут `SnowlineRevision = 1` у `Workspace.Homestead`, архив `ServerStorage._SnowlineRollback` и [вариант снега](#свет-и-материалы) в `MaterialService`.
3. Установи [SpringThaw](#springthaw), [Lamplight](#lamplight), [Skate](#skate), [Alpine Service](#alpine-service) и [окна House](#окна-house) перед общей проверкой сцены. В Edit выполни [проверку участка](../scripts/studio-lot-check.luau), [проверку поверхности](../scripts/studio-snow-surface-check.luau) и [проверку зазоров при выезде](../scripts/studio-clearance-check.luau). Осмотри вход со спавна и из двора. Фонари должны стоять отдельно от ограды и створок.
4. В Play с [TestSave](../CLAUDE.md#saves-and-testsave) запусти на сервере [проверку маршрутов и поворота колёс](../scripts/studio-route-check.luau). На клиенте проверь следы под ногами и кромку свежего среза. Расчисти колеи и проследи за открытием ворот и поворотом машины на улицу. Лыжи есть только у выезжающей машины. Три припаркованные машины остаются на месте.

| Где проверить | Ожидаемый результат в Edit |
| --- | --- |
| `Homestead.GardenFirs`, `Homestead.Woodland` | Заменены 96 хвойных деревьев. Восемь сдвинуты от ограды, бани, поленницы, гаража и вешки. Три ствола с коллизией остались на месте. |
| `Blockout.Props.Bush` | Восемь посадок с камнями используют `Rowan`, `Hazel` и `Juniper`. Сохранены исходные `Collision`. |
| `Blockout.Props.GardenLamp` | Два входных фонаря Yard с `Order` 1 и 2 стоят при X = ±9,3 и Z = 28,52. Вместе с ними сдвинуты четыре области затемнения в `YardSnowContacts`. |
| `Workspace.RewardLights`, `Homestead.Toboggans` | В `YardSnowContacts` у восьми фонарей вдоль проезда и боковой дорожки пятое число равно 2,52, у трёх санок 0,69. Оно ограничивает видимую высоту наноса в центре пятна. Количество снега для уборки сохраняется. |
| `AlpineEstate.GardenGate`, `Thaw.ServiceDrop`, `Homestead.Toboggans` | Створка садовой калитки повёрнута вокруг петель. Столб стоит внутри ограды, провода остались на изоляторах. Западные санки сдвинуты с камней на снег. |
| `Blockout.Props.Car`, `Blockout.ParkedCars` | У четырёх моделей выставлены атрибут `AlpineTouring = true` и режим стриминга `Atomic`. `PrimaryPart` у каждой машины указывает на `Collision`. Привязка машины во дворе — `(42.5, 1, -28)`. Колёса хранят локальные положения в атрибуте `Rest`. На улице оставь свободную полосу между припаркованными машинами и четырьмя сугробами `RoadBank`. |

**Откат.** Сначала сними [окна House](#окна-house), [Alpine Service](#alpine-service), [Skate](#skate), [Lamplight](#lamplight) и [SpringThaw](#springthaw). В Edit запусти установщик Snowline с `REMOVE = true` и проверь ответ `Restored Homestead`. До отката сохрани архив. В нём `Original` хранит снятый объект и ссылку на его родителя, `Added` — ссылку на новую копию, `Property` — значения до и после изменения. При расхождениях проверь ручные правки и сравни `YardSnowContacts` с `InstalledContacts` в архиве. После отката при следующем запуске без `SCS Wind Powder` клиент вернётся к прежнему материалу и раздельным рисункам дорожек и колей.

### SpringThaw

1. После Snowline в Edit добавь в `ServerStorage` [три пакета с материалами](art.md#springthaw) под именами из таблицы. Запусти [studio-house-thaw.luau](../scripts/studio-house-thaw.luau) с `REMOVE = false`. Ответ при первой установке — `SpringThaw installed`. При повторной — `Already installed`.
2. В `Workspace.SpringThaw` проверь шесть закреплённых декоративных MeshPart. У `YardSoil` и `SideSoil` рабочая плоскость на Y = 1.017. `CourtFlags` и `WestFlags` лежат по контуру оригинальной кладки. `DrainCollars` охватывает три люка. `Rills` добавляет влажные участки. Объекты внутри пакетов остаются без изменений. Установщик приводит копии в сцене к игровому масштабу и поворачивает их на 180° вокруг Y.
3. Старые плиты дёрна, три меша дорожек и `WetRing` первых трёх люков остаются прозрачными. У четвёртого люка окружение не меняется. Все четыре `Lid` остаются основными частями своих моделей. После установки [Lamplight](#lamplight), [Skate](#skate), [Alpine Service](#alpine-service) и [окна House](#окна-house) проверь [сцену](../scripts/studio-scene-check.luau), [участок](../scripts/studio-lot-check.luau), [зазоры](../scripts/studio-clearance-check.luau) и [срез](../scripts/studio-snow-surface-check.luau).
4. В Play с TestSave проверь [ракурсы двора](house-visual-review.md) и `LocalSnow`. В детальном режиме у `Snow_Yard` и `Snow_SideYard` появляется по одной [влажной кромке](systems.md). На проезде и во дворе у катка её нет. При снятом `Workspace.ThawSurfaceY` эффект отключён.

**Откат.** Сними [окна House](#окна-house), [Alpine Service](#alpine-service), [Skate](#skate) и [Lamplight](#lamplight). В Edit запусти установщик SpringThaw с `REMOVE = true`. Ожидается `Restored Snowline`. Храни `ServerStorage._ThawRollback` до отката. Скрипт сверит количество объектов, ссылки и установленные значения света и прозрачности, затем вернёт исходные значения, снимет `ThawSurfaceY` и уберёт созданную группу. Если свет меняли вручную, сначала сравни текущее значение c `Installed` и `Old` у соответствующего ObjectValue. При обновлении исходных пакетов повтори установку после отката.

### Lamplight

1. В Edit после [SpringThaw](#springthaw) запусти [studio-house-lamplight.luau](../scripts/studio-house-lamplight.luau) с `REMOVE = false`. Первый запуск возвращает `Lamplight installed`, повторный — `Already installed`. Пакет использует уже загруженный атлас Cedar из Homestead. Новых загрузок нет.
2. В `Workspace.Lamplight` три группы с режимом `Atomic`. В `Porch` четыре окна над входом, подвесной светильник, балки, накладки двери и коврик. В `Workshop` свет над тремя инструментами, накладки вывески и фонарей. В `Sauna` освещённое окно, фурнитура двери и фонарь. На этом этапе у пяти окон ещё есть `SurfaceGui`. [Последний слой](#окна-house) заменяет их отдельными мешами.
3. Установи [Skate](#skate), [Alpine Service](#alpine-service) и [окна House](#окна-house), затем выполни [проверку сцены](../scripts/studio-scene-check.luau). Проверь с улицы, что подсвеченная штора выделяется среди холодных окон. На крыльце осмотри фонарь снизу. В Play проверь цены и доступ к инструментам, замок со стороны подхода и чтение прогресса на двух языках. Верхние фрамуги и свет гаража остаются под управлением игры.

**Откат.** Сначала сними [окна House](#окна-house), [Alpine Service](#alpine-service), [Skate](#skate). В Edit запусти тот же файл с `REMOVE = true` до снятия SpringThaw. При успехе получишь `Restored SpringThaw`. Сохраняй `ServerStorage._LamplightRollback`. Он хранит ссылки и значения изменённых свойств. Если вручную меняли яркость или цвет, сначала сверь их с `Installed` и `Old`. Клиентские подсказки и следы полозьев приходят с Rojo и работают независимо от оформления.

### Skate

1. После Lamplight в House Edit выполни [studio-house-skate.luau](../scripts/studio-house-skate.luau) с `REMOVE = false`. Ответы — `Skate installed` и `Already installed` при повторе. Скрипт создаёт только `Workspace.Skate`. Чертёж настила и рисунок льда воспроизводятся без загрузки ассетов.
2. Модель загружается целиком. Для покрытия `Wash` скопирован контур `Homestead.Rink.PondGlass`, верх на Y = 1,128. Снизу виден исходный PBR. Девять досок из `SCS Valley Pine` доходят до снежного берега и оставляют место двум шайбам справа. Это декор без коллизий. За высоту находок на досках и льду отвечает [FindVisuals](../src/house/replicated/SnowGame/FindVisuals.luau).
3. После [установки окон](#окна-house) в Edit выполни [проверку сцены](../scripts/studio-scene-check.luau), [размещения находок](../scripts/studio-find-models-check.luau) и [проходов](../scripts/studio-lot-check.luau). В Play расчисти у лавок и перед воротами. Пока Backyard открыт, блики гирлянды выключены. После завершения посмотри от лавок и от ворот. Подсветку включает клиент [RinkGlints](../src/house/client/RinkGlints.client.luau) по тегам `SkateWash` и `RewardLight`.

**Откат.** Сначала сними [окна House](#окна-house) и [Alpine Service](#alpine-service). В Edit запусти тот же файл с `REMOVE = true`. Скрипт проверяет версию и количество потомков, снимает слой и возвращает `Restored Lamplight`. Ручные правки внутри модели сохрани отдельно до отката. Исходный лёд, лавки, шайбы, гирлянда и коллизии остаются на месте. Если слоя нет, клиент не строит блики.

### Окна House

1. После [Alpine Service](#alpine-service) помести в `ServerStorage` оба [исходных пакета](art.md#окна-house). Сохрани связи с пакетами и не меняй их содержимое. В House Edit выполни [studio-house-windows.luau](../scripts/studio-house-windows.luau) с `REMOVE = false`. Ожидается `Installed House windows`, при повторе — `Already installed`.
2. Проверь атрибут `Workspace.Lamplight.WindowRevision = 1` и запусти [проверку сцены](../scripts/studio-scene-check.luau). В `Homestead` осталось 177 мешей после снятия `WorkshopGlass`, в `ToolShop.Structure.DayWorkshop` — 19. Проверь два окна на фасаде мастерской и два на правой стене. Через `Day_Glass` изнутри видно двор, снаружи — прилавки.
3. В Play проверь переплёты вблизи и при отдалении. В доме и бане пять мешей `Lamplight` имитируют комнаты. При первом начислении очков в зоне [HouseLife](../src/house/client/HouseLife.client.luau) зажигает свет в соответствующем окне. Для Yard это `Landing`, для Shed — `Library`, для Veranda — `Balcony`, для Backyard — `ReadingLamp` в бане. У `Curtain` свет постоянный.

**Откат.** Сними окна первыми, до Alpine Service. Сохрани все 16 записей `ServerStorage._WindowsRollback`. Запусти установщик с `REMOVE = true` и проверь ответ `Restored Lamplight windows`. До запуска Play верни через Rojo версию `HouseLife` из коммита `1b15bdc`.

### Снег и проходы

В Edit у `SnowYard` есть `Score`, `YardPlatform`, `Manholes`, `Snowmelter` и `UpgradeShop`. Папки шести игровых зон и их состояния создаёт [BlowServer](../src/house/server/SnowGame/BlowServer.server.luau) при старте. Границы снега задаёт [ZoneConfig](../src/house/replicated/SnowGame/ZoneConfig.luau). Размеры плит ниже нужны для совмещения декора и земли. Менять контур уборки следует в конфигурации полей.

| Плита в Edit | Центр | Размер |
| --- | --- | --- |
| `SnowYard.YardPlatform` | `0, 0.5, 0` | `60 × 1 × 60` |
| `Blockout.Zones.Zone2_Driveway` | `42.5, 0.5, -9.5` | `19 × 1 × 81` |
| `Blockout.Zones.Zone3_SideYard` | `-46.5, 0.5, -26.5` | `27 × 1 × 115` |
| `Blockout.Zones.Zone4_Backyard` | `0, 0.5, -113` | `120 × 1 × 54` |

- Веранда и сарай относятся к первому этапу. Для настила веранды смотри `Blockout.PorchHub.PorchGround`, для мастерской — `ToolShop.Structure`. Условия раннего открытия проезда и остановки на 99% описаны в [механиках матча](systems.md#house-map-and-stage-gates).
- Под `Blockout.Fences` находятся `Gate_Driveway`, `Gate_SideYard` и `Gate_Backyard`. У каждого есть `GateModel`. [GateSignClient](../src/house/client/GateSignClient.client.luau) создаёт на закрытых воротах локальную модель `GateLock` без коллизии. Замок обращён к подходу, его высоту задаёт верх `GateModel.Snow`. Подсказка `BillboardGui` в `PlayerGui` появляется над створками, когда персонаж подходит к центру меша на 13 студов, и гаснет за 16 студов или при открытом окне. [Условие и процент](systems.md#full-cleanup) зависят от заказа. Сервер открывает вместе с воротами калитку `Shortcut_<зона>` в той же папке и скрывает `Blockout.SnowCaps.Gate_<зона>_Snow`. У калитки есть своя секция `Picket`. При переносе проверь проход через обе коллизии.
- [DrivewayExit](../src/house/server/SnowGame/DrivewayExit.luau) сдвигает единственную секцию `Blockout.FenceModel.Picket` с тегом `DrivewayGate` при расчистке колей. `Blockout.Props.Car` загружается целиком (`Atomic`). Через две секунды после сигнала отключается `Car.Collision`. Соседние секции и декор уже стоят за пределами проезда в Edit.
- Атрибут `YardSnowContacts` на `Workspace` хранит JSON со списком областей `[X, Z, радиус, сила затемнения]`. [SnowMeshClient](../src/house/client/SnowMeshClient.client.luau) применяет их ко всем полям с `GroundTopY = 1`. После переноса столбов, лавок или плавилки проверь примыкание снега. Игровую маску задают `Cuts` и детали с атрибутом `SnowBlock`.
- Тег `RewardLight` связывает детали с [подсветкой зон](../src/house/client/RewardLightsClient.client.luau). У четырёх фонарей Driveway по порядку `Order` проставлены маски `RequiredRouteMask` со значениями 2, 1, 7 и 7. Распределение по `Zone` — Yard 6, Veranda 15, Shed 18, Driveway 4, SideYard 4, Backyard 22. В Backyard к четырём фонарям добавлены три пролёта по шесть ламп `AlpineEstate.Festoon.Filament`. У них `Order` от 5 до 22 и `OnColor = RGB(255, 218, 164)`. Шесть ламп несут `PointLight`, изначально выключенные. Свет окна бани и фонаря дровяника включён независимо от наград.

### AlpineEstate

В House Map в Edit установлена версия 9. Проверь атрибут `LayoutVersion` папки `Workspace.AlpineEstate`. Размеры ниже даны в плоскости XZ. [Генератор](art.md#alpineestate) также меняет отдельные объекты за пределами этой папки.

| Место | Модели и привязки |
| --- | --- |
| Yard, Veranda | `ArrivalGate` — открытые створки на столбах (±8, 27). В `Porch` собраны почтовый ящик и лыжи. Старый `Blockout.Decor.FrontPath` скрыт. От входа до ступеней снег тоньше в пределах 3 studs от изгиба [Routes.offset](../src/house/replicated/SnowGame/Routes.luau). Шесть фонарей Yard расставлены вдоль пути. |
| Driveway | `MotorCourt` — гараж, водосток, ограждение баков, слив и вешки (36, 17.25) и (50.8, 17.25). Полоса X от 38 до 47 включает обе колеи по X = 40,5 и 44,5. Восточная граница `Perimeter_DrivewayE` проходит при X = 53. |
| SideYard | `Cordwood` — дровяник с открытым торцом и колодой у поленницы. Вырез в поле X от −60 до −53, Z от −29 до −12. Вдоль тропы шириной 9 studs уложены камни с просветом у третьего люка. |
| Backyard | Открытая калитка `GardenGate` при Z = −88 стоит за игровыми воротами `Gate_Backyard`. У `ArrivalGate` и `GardenGate` коллизии выключены. `Bathhouse` — баня с вырезом X от −47 до −31, Z от −140 до −129. Дым из трубы использует копию `SnowYard.Manholes.Manhole1.Lid.Steam`. |
| Лёд | `Pond.Lake` с неровным краем и снежным обрамлением `Floe`. Габариты льда около 42,42 × 23,77, верх при Y = 1,117. В `backyardProfile` участок более тонкого снега над прудом занимает 40 × 22 с центром (−4, −115). Снег входит в объём уборки. `Goal` и `Festoon` — хоккейные ворота и гирлянда. |
| Дорожки и посадки | `Paving` — камни из трёх мешей `PathShale`, `PathSandstone` и `PathGranite`. `Footpaths` — плиты у коротких проходов и скамья за льдом. В `Garden` входят валуны `Erratics`, снег `RockCaps`, ветки `Willow` и стебли `Rush`. |
| По периметру | До установки [Homestead](#homestead) в `Needles` находятся копии мешей ели из `Blockout.Trees` без коллизий. |

В моделях `Pond`, `Paving` и `Garden` с режимом стриминга `Atomic` находятся девять MeshPart. Два меша льда и три меша дорожек взяты из `SCS Chalet Grounds`, четыре меша посадок заменяет [Alpine Service](#alpine-service). Все закреплены, с выключенными `CanCollide`, `CanQuery` и `CanTouch`. При замене проверь совмещение камней с [рисунком снега](#свет-и-материалы) и высоту посадок у дровяника.

У бани и дровяника невидимые основания `Footprint` с `SnowBlock` удерживают игрока и кучи снаружи. Тег `SnowPileBarrier` для расчёта [движения куч](systems.md#piles-deposits-and-credit) назначает сервер при запуске. Для проверки проходов от спавна используй [проверку участка](../scripts/studio-lot-check.luau) в Edit или в начале TestSave. Она применяет сетку с шагом один stud без прыжков.

Перед откатом участка сними [окна House](#окна-house), затем [Alpine Service](#alpine-service), [Skate](#skate), [Lamplight](#lamplight), [SpringThaw](#springthaw), [Snowline](#snowline) и [Homestead](#homestead). Сохрани `ServerStorage.AlpineEstateUndo`. В нём лежат ссылки `Original` с прежними свойствами и родителями, ссылки `Added` на добавленные объекты и прежний JSON `OldContacts`. У изменённых плит имя прежнего материала записано в атрибуте `SurfaceMaterial` на ссылке `Original`.

Повторная установка поверх существующей возвращает `Already installed` даже при смене версии. Сначала сверь правки, сделанные после установки. Запусти сгенерированный установщик в Edit с `REMOVE = true` и проверь результат `Restored` перед [новой установкой](art.md#alpineestate). Простое удаление `AlpineEstate` оставит изменения оград, люков, фонарей и покрытия. При возврате старой карты отдельно согласуй версии `ZoneConfig`, `Routes` и `SnowMeshClient` в Rojo.

### Сдача снега и покупки

| Узел | Привязка |
| --- | --- |
| Основная плавилка | `SnowYard.Snowmelter.SellZone`, центр `17, 4.5, -38`, размер `14 × 8 × 14`. У невидимой зоны выключены `CanCollide`, `CanTouch` и `CanQuery`. Сервер проверяет положение игрока относительно зоны. Под `SellZone` находится `IndustrialNameplate.Melter_Enamel.MelterNameplatePrint`. `Snowmelter` загружается вместе с надписью в режиме `Atomic`. |
| Вторая плавилка | При `SideYard.State = active` или `finished` [MelterServer](../src/house/server/SnowGame/MelterServer.server.luau) создаёт `SnowYard.LateSnowDrop`. Центр зоны `-39, 4.5, -76`, размер `8 × 8 × 8`. К десяти мешам [LateDropModel.rbxmx](../src/house/server/SnowGame/LateDropModel.rbxmx) сервер добавляет копию `DrainWorks`, совмещая основания `Melter_Concrete` в масштабе 39%. Смещения печи и проталины задаёт [LateDrop](../src/house/replicated/SnowGame/LateDrop.luau). [LateDropClient](../src/house/client/LateDropClient.client.luau) привязывает пар к трубе и свет к топке. Коллизию задаёт `ReceiverBody`. |
| Люки | В `SnowYard.Manholes` находятся четыре модели. В Yard — `Manhole1` (−14, 1.09, 8) и `Manhole2` (11, 1.09, −12), в SideYard — `Manhole3` (−46, 1.09, −24), в Backyard — `Manhole4` (30, 1.09, −114). У каждой сохрани `Lid` как `PrimaryPart`, а также `Rim` и `WetRing`. Указатель выбирает люк в открытой зоне кучи. Расчёт за кучу описан в [экономике](progression.md#cash-payouts). |
| Рюкзак | Витрина — `Thaw.Supplies.Saddlery`, коллизия — `Blockout.BackpackShop.CollisionSlab`. Якорь — `SnowYard.UpgradeShop` в `-23.60, 4.40, -25.50`. Там находятся `CounterPlaque` и `UpgradePrompt` с дистанцией 12. |

В House после синхронизации Rojo запусти [скрипт вывесок](../scripts/studio-house-signs.luau) в Edit. Сначала проверь отчёт с `dryRun = true`, затем примени с `dryRun = false`. Скрипт обновляет тёмно-зелёную эмаль и латунную окантовку трёх ценников мастерской, прилавка рюкзаков и таблички основной плавилки. Он также меняет окраску котла, надпись и подачу пара. Сохрани имена мешей `Plaque_CreamEnamel` и `Counter_CreamEnamel`. В Play к ним привязываются [персональные цены](systems.md#localization).

Для слива и топки оставь [исходный пакет](art.md#плавилки) `SCS Meltwater Works` прямо в `ServerStorage`. Запусти [studio-house-drain.luau](../scripts/studio-house-drain.luau) в House Edit с `REMOVE = false`. Установщик собирает `SnowYard.Snowmelter.DrainWorks` из 11 мешей. Сосульки, тлеющие угли и чугунная чаша под медной трубой видны в Edit. Маховик, струя, блики, круги на воде и последние капли оживают [при сдаче снега](systems.md#piles-deposits-and-credit). Для отката запусти тот же файл с `REMOVE = true`. Из `ServerStorage._DrainRollback` вернутся прежний `Melter_Ice`, цвет и материал `Melter_Fire`.

Все четыре пропуска доступны в окне магазина. Во дворе нет активных `ShopPass`. Резервные витрины с промптами и оформлением лежат в `ServerStorage._BeforeCrewYard.PassShowcase`. Восстановление архивной расстановки потребует соответствующей версии кода.

[Скрипт расстановки](../scripts/studio-crew-yard.luau) запускается только в Edit на House. Он переносит лавку `Thaw.Supplies`, коллизии и прилавок к западной ограде, подводит дорожку к ступеням и обновляет примыкания снега. Повторный запуск оставляет готовую сцену на месте. Если возвращаешь обе расстановки, сначала сними [окна House](#окна-house), затем [Alpine Service](#alpine-service) и откати [AlpineEstate](#alpineestate), затем выполни скрипт лавки с `undo = true`. Оба меняют `YardSnowContacts`. Для проверки подойди к прилавку лицом на запад. Проверь цену на эмали, покупку за Cash и свободный проход к инструментам.

### Инструменты

У четырёх шаблонов `ServerStorage.SnowTools` значения `Tool.TextureId` совпали с картинками в [Shared.Ui](../src/shared/replicated/Ui/init.luau). Ключом служит `SnowToolId`. Видимое название можно переводить отдельно.

| Шаблон | ID в коде | TextureId без префикса | Модель и витрина |
| --- | --- | --- | --- |
| Рука | `Hand` | `133350080758733` | Базовое действие без экипированного Tool. Шаблон сохранён в хранилище. |
| Лопата | `Shovel` | `93930405189267` | Четыре MeshPart, витрина `ShovelA` |
| Движок | `Blower` | `109010347686270` | Пять MeshPart, `SCS Snow Pusher` |
| Снегоуборщик | `Vacuum` | `78468385581161` | Семь MeshPart, `SCS Snowblower` |

Все три полки `ToolShop.Shelves.Shelf_<ID>` используют `ShedPricePlaque_ArtPrototype` из пяти мешей. Якорь `PromptAnchor` хранит `ShopToolId` и `BuyPrompt` с дистанцией 7. [ToolShopClient](../src/house/client/ToolShopClient.client.luau) выводит цену и доступность на эмали. Тег `PricePrompt` нужен на трёх `BuyPrompt` и на `UpgradePrompt` у прилавка рюкзаков. Эффекты на соплах даёт [SnowParticles](../src/house/client/SnowParticles.client.luau) по фактическим срезам, звук ведёт [ToolSfxClient](../src/house/client/ToolSfxClient.client.luau). После замены витрины проверь привязку цены и фактическую покупку. Цены определяет [Config](../src/house/replicated/SnowGame/Config.luau).

Находки приходят через Rojo в [ReplicatedStorage.SnowGame.FindModels](../src/house/replicated/SnowGame/FindModels.rbxmx). Модель-источник `116643640593117`, общий атлас `113147526348162`. В папке 11 шаблонов MeshPart с отключёнными столкновениями, касаниями и запросами. В матче [FindServer](../src/house/server/SnowGame/FindServer.luau) создаёт экземпляры в `Workspace.SnowYard.Finds`. Для установки достаточно синхронизации, добавлять импортированный пакет на карту вручную не нужно.

Пять шаблонов комьев лежат в `Workspace.ShovelChunkTemplates` с режимом `Persistent`. Меш кучи синхронизируется через [PileMound.rbxmx](../src/house/replicated/SnowGame/PileMound.rbxmx). Для снегоуборщика важны локальные координаты выходной трубы относительно `Handle` в [SnowParticles](../src/house/client/SnowParticles.client.luau).

## Lobby

`SpawnLocation` в `(0, 6.51, 34)`. Настройки очереди и ссылка на House лежат в [Lobby.Maps](../src/lobby/replicated/Lobby/Maps.luau). Доступна одна карта.

При `WinterHarbor.ValleyRevision = 1` в Lobby используется камера `Classic` с дистанцией от 0,5 до 22 studs. Установщик High Valley меняет `StarterPlayer.CameraMaxZoomDistance` с 128 на 22. Значение `CameraMinZoomDistance` остаётся равным 0,5.

[ArrivalView](../src/lobby/client/ArrivalView.client.luau) при входе один раз направляет стандартную камеру на ближайший просвет слева или справа от грузовика №03. На экранах с отношением ширины к высоте меньше 1,7 скрипт всегда выбирает просвет между №02 и №03, чтобы оставить место для поезда слева. Наклон зависит от точки появления и положения вершины на панораме. Скрипт сохраняет дистанцию и поле зрения, оставляет управление игроку и не повторяет настройку при возрождении. Он синхронизируется через Rojo независимо от [установки и отката леса](art.md#дальний-лес-high-valley) в Edit.

У 24 елей по краю площадки включены `CanCollide` и `CanQuery`. Штатная камера приближается при перекрытии обзора, а снежки могут попадать в деревья. Меши остальных елей и дальних склонов остаются проходимыми. Установщик High Valley сохраняет исходные позиции в `ValleyOrigin` и при откате возвращает их вместе с прежними настройками коллизий. После переноса проверь лестницу и верхнюю площадку горки, проход за лавкой и обзор с края льда.

### Коллизии лобби

После Lakeside 3 запусти [studio-lobby-collisions.luau](../scripts/studio-lobby-collisions.luau) в Edit с `REMOVE = false`. В `WinterHarbor.Walkable.HarborCollisions` появятся 46 невидимых деталей. Исходные размеры и положения изменённых препятствий хранятся в `ServerStorage._HarborCollisionsRollback`. Повторный запуск возвращает `Already installed`. Перед откатом Lakeside запусти установщик коллизий с `REMOVE = true`.

- На площади у шести елей физическим препятствием служит ствол. У 44 сугробов включены `CanCollide` и `CanQuery`. Для снежного склона горки используется тот же меш с более точной коллизией на 0,22 studs ниже видимой поверхности. Лёд остаётся сверху.
- Лестница у причала ведёт до площадки перед коттеджем. На оба пирса можно запрыгнуть со льда.
- В мастерской `Revision = 2` освобождает стену с лопатами и вход. Край склона укорочен со стороны здания, скала смещена вместе с коллизией, фонарь стоит у левой створки, сугроб у правой. Если на `HarborCollisions` стоит `Revision = 1`, запусти тот же установщик без отката. Он обновит только мастерскую.
- Верх бортов кузова в коллизии находится на Y = 5,9. При высоте видимого борта 2,5 studs персонаж мог перешагнуть его и случайно покинуть очередь. Площадки и трапы сохраняют прежнюю форму.

Установи [Alpine Service](#alpine-service) и в Edit выполни [проверку сцены](../scripts/studio-scene-check.luau). В Play пройди за лавками и павильоном, зайди в мастерскую, поднимись по обеим лестницам, скатись по жёлобу, вернись со льда и пройди по каждому трапу в обе стороны.

### Грузовики

Пять узлов `Blockout.QueuePads.Queue1` … `Queue5` состоят из четырёх частей. При переносе меняй положение всей группы. До запуска матча каждому грузовику нужен собственный `Pad.QueueIndex` от 1 до 5.

| Часть | Назначение и контрольные значения в Edit |
| --- | --- |
| `Pad` | Игровая площадка размером `12 × 0.3 × 12`. Пять машин стоят на дуге радиусом 72 с центром `(0, 2.47, 49)`. Поворот по Y от №01 до №05 равен 30°, 15°, 0°, −15°, −30°. Середина №03 в `(0, 2.47, −23)`. `Pad` остаётся невидимым с `CanCollide = true`, индекс хранится в `QueueIndex`. |
| `Sign` | Верхнее табло размером `6.8 × 3.4 × 0.16`, Y = 8,7. На `BoardGui.Board` находятся тег `QueueBoard` и тот же `QueueIndex`, что на площадке. [LobbySignsClient](../src/lobby/client/LobbySignsClient.client.luau) обновляет `Main`, `QueueStatus`, `QueueCount`, `ServiceLine` и добавляет `SeatCaption` при загрузке табло. Число свободных мест рассчитывается по данным [QueueFeed](../src/lobby/replicated/Lobby/QueueFeed.luau). |
| `Truck` | В `Metal` собраны шасси, настил и трап. В `ThawFleet.Presswork` находятся `Body` (кабина), `Rack` (кузов) и `Yellow` (отвал). `FleetPlate.Fleet.Number` в этой же папке хранит видимый в Edit номер 01–05. Рабочий свет собран в `ThawFleet.WorkLamp`. |
| `TruckCollision` | Отдельные детали кузова, кабины, бортиков, колёс и трапа `Ramp`. При визуальной тряске машины игрок стоит на этой геометрии. |

В Play [подробную подпись](systems.md#lobby-and-departure) показывает только ближайший трап. Порог — 27 studs от `Camera.Focus.Position` до `Sign`. У выбранной машины преимущество в 3 studs при сравнении расстояний. На пустой машине появляются «Выбери карту» и «Зайди в кузов», на занятой к заказу добавляется название карты. Проверь переход между соседними трапами и приближение камеры на месте. Само изменение масштаба не должно переключать табло.

На телефоне в альбомной ориентации проверь номера 01 и 03 со спавна и с трапа. На невысоком экране четыре марки занимают один ряд между верхней панелью Roblox и кошельком. При зазоре меньше 228 пикселей ряд опускается под панель. Минимальный размер кнопки — 54 × 54 пикселя. В портретной ориентации марки расположены над билетом. Проверь доступ к джойстику и броску снежка.

У `Truck.Beacon.PointLight` и `Truck.Metal.Exhaust.ParticleEmitter` начальное состояние выключено. В ожидании освещён кузов №03. Вход на площадку включает рабочий свет своей машины. При отсчёте запускается `Truck.Metal.Motor.Ignition` (`AudioPlayer`, `9125350177`). При выходе игрок оказывается на 15 studs по локальной оси +Z от центра площадки. Эффектами отправления управляет [LobbyTruckClient](../src/lobby/client/LobbyTruckClient.client.luau). Старые кассеты и врезной экран третьего грузовика хранятся в `ServerStorage._LobbySignsRollback.RetiredTruckDisplays`.

### Площадь

От спавна прямо ведёт спуск к машинам, слева находятся павильон рекордов и горка, справа — две лавки. С двух пирсов можно выйти на скользкий лёд. На фоне по виадуку идёт поезд, между станциями ходят две кабины. Это декорации. [PlazaClient](../src/lobby/client/PlazaClient.client.luau) рассчитывает положение трёх мешей по общему времени сервера.

В Lakeside 3 у `MountainLine.Train` в Edit выключены свет и шесть эмиттеров снега. В Play перед выходом кабины из западного тоннеля `HeadlightSpill.Reflection` освещает арку и рельсы. На первых 16 studs передняя тележка поднимает плотную пыль. На открытом мосту `BogieLeft` и `BogieRight` дают по 9 частиц `Powder` в секунду. На выходе и у трёх наносов в координатах пути X = −61, −8 и 68 добавляется крупка `Grains`.

У последнего вагона `WakeLeft` и `WakeRight` дают слабые завихрения. Проверьте в Play, что после входа локомотива в восточный тоннель снег ещё летит из-под последнего вагона, пока тот не скроется сам. В паузе между рейсами мост пуст. При откате Lakeside исходные позиции трёх деталей склона восстанавливаются из `_LakesideRollback.Poses`, поезд продолжает движение без этих эффектов.

Пути в таблице начинаются с `Blockout`, кроме календаря. В трёх точках взаимодействия дистанция равна 10, удержание не требуется.

| Объект | Привязка |
| --- | --- |
| Магазин | `LeftStalls.ShopStall.ShopPromptAttachment.ShopPrompt` в `39, 9.4, 35` |
| Улучшения | `LeftStalls.UpgradeStall.StatsPromptAttachment.StatsPrompt` в `39, 9.4, 49` |
| Календарь | `Workspace.WinterHarbor.Square.Lodge.DailySpot` в `-31.65, 10.2, 45.85` сохраняет `DailyPrompt`. Тег `DailyMarker` стоит на `WinterHarbor.Square.CalendarPost.Pennant`. |
| Рекорды | Тег `RecordsBoard` на `Records.Board.LobbySignArt.Record_Print.RecordsGui`. [LobbyRecordsClient](../src/lobby/client/LobbyRecordsClient.client.luau) заполняет восемь подготовленных строк. |
| Три вывески | У лавок и `RightArea.Stage` постоянная печать `LobbyPrint.Title` с тегом `Localized` расположена на поверхности `LobbySignArt`. Тег `LobbySignFace` стоит на двух `Kiosk_Print` и одном `Gazebo_Print`. |
| Горка | `World.Hill.Slide` содержит восемь `Chute`. Точка старта `RagdollStart` в `-40, 21.4, 68` помечена тегом `SlideStart`. Склон, ограда, ворота и санки лежат в `WinterHarbor.Square`. |

[LobbyHudClient](../src/lobby/client/LobbyHudClient.client.luau) показывает флажок каждому игроку отдельно. При `DailyReady = true` у `Pennant.LocalTransparencyModifier` значение 0, иначе 1. После подгрузки стойки клиент применяет настройку заново. Ящик и посылка видны постоянно. В Edit флажок не отражает состояние профиля.

В `SoundService.LobbyMusic` поле `SoundId` пустое. Клиент добавляет кнопку музыки только с заполненным ID. Шум ветра и отклик меню идут через [Soundscape](../src/shared/replicated/Ui/Soundscape.luau).

## Свет и материалы

Свет, небо и время суток сохранены в каждом месте. Атрибут `DayShift` остался меткой оформления. [SnowfallClient](../src/shared/client/SnowfallClient.client.luau) начинает с 18 частиц в секунду на компьютере и 9 на сенсорном устройстве. Во время событий [WeatherClient](../src/house/client/WeatherClient.client.luau) меняет свет и возвращает исходные значения.

В House исходные плиты Yard и SideYard под `Homestead.FirstThaw` имеют цвет `RGB(116, 121, 106)`. Свет плавилки хранится в `Melter_Fire.FireSpill`. В версии 9 на `Blockout.Zones.Zone4_Backyard` и плитах `Blockout.ZoneLawnFill.Backyard_*` лежит постоянный иней — материал `Snow`, вариант `SCS Fresh Powder`, цвет `#B2BFCA`. Убираемый снег отрисовывает [SnowMeshClient](../src/house/client/SnowMeshClient.client.luau).

Для обеих карт `LightingStyle = Realistic`, `GlobalShadows` и `PrioritizeLightingQuality` включены. Активны `Atmosphere`, `WinterColor`, `Bloom` и `WinterSky`. `DepthOfField` выключен в обеих картах. У `WinterSky` отключены небесные тела и выставлено ноль звёзд. Значения округлены до тысячных.

После установки [Homestead](#homestead) в House включён `SunRays`. После [SpringThaw](#springthaw) профиль `morning` в [установщике двора](../scripts/studio-house-thaw.luau) задаёт время 8.15, широту 71, яркость 3.74, цвет света, экспозицию и тени. Настройки атмосферы и постобработки, ID граней и поворот `WinterSky` смотри в [установщике House](../scripts/studio-house-homestead.luau). В таблицах ниже для House сохранены параметры прежней сцены. При откате восстанавливаются значения из архива конкретного места.

| Свойство | House до Homestead | Lobby |
| --- | ---: | ---: |
| ClockTime | 7.72 | 16.84 |
| GeographicLatitude | 55 | 31 |
| Brightness | 3.12 | 3.13 |
| ExposureCompensation | −0.025 | 0.016 |
| ShadowSoftness | 0.43 | 0.51 |
| EnvironmentDiffuseScale | 0.385 | 0.48 |
| EnvironmentSpecularScale | 0.54 | 0.67 |
| Atmosphere.Density / Haze | 0.161 / 0.108 | 0.261 / 2.015 |
| WinterColor.Contrast / Saturation | 0.029 / −0.106 | 0.055 / −0.11 |
| Bloom.Intensity | 0.128 | 0.096 |

В Lobby дымка начинается после 78 studs. У `Atmosphere` значения `Offset` и `Glare` равны 0.019 и 0.52, `Color` — RGB (230, 239, 255), `Decay` — RGB (240, 232, 218). Для `SunRays` выбраны `Intensity = 0.033` и `Spread = 0.77`. При `WinterHarbor.SkyRevision = 1` поворот `WinterSky.SkyboxOrientation` равен (4, −90, 0) градусам. Предыдущее небо и настройки дымки хранятся в `ServerStorage._HarborSkyRollback`. [Установка и откат](art.md#панорама-summit).

При `WinterHarbor.ValleyRevision = 1` в `WinterHarbor.Slopes` находятся склоны `Foothill` и `Saddle` с тремя группами деревьев `Larches`, `Treeline` и `Thicket`. Прежние склоны `Moraine` и `Divide` хранятся в отдельном архиве `ServerStorage._ValleyRollback`.

<details>
<summary>Идентификаторы граней WinterSky и текстур</summary>

Здесь и в таблицах моделей указана числовая часть `rbxassetid://`.

| Грань | House до Homestead | Lobby |
| --- | --- | --- |
| `SkyboxBk` | `136718126456723` | `107400696920523` |
| `SkyboxDn` | `97107397169298` | `138259992153696` |
| `SkyboxFt` | `74490128360480` | `116697100236423` |
| `SkyboxLf` | `85204550347756` | `96953538768308` |
| `SkyboxRt` | `106007898161536` | `117128476694921` |
| `SkyboxUp` | `121405185601503` | `113811124171328` |

Первые четыре варианта `MaterialService` общие для обеих карт. `SCS Wind Powder` устанавливается только в House вместе со [Snowline](#snowline). Поле `MetalnessMap` у этих вариантов пустое.

| Вариант | База | StudsPerTile | ColorMap | NormalMap | RoughnessMap |
| --- | --- | ---: | --- | --- | --- |
| `SCS Service Enamel` | Metal | 10.5 | `72360007985116` | `134039452002910` | `115611945256616` |
| `SCS Chalet Lime` | Plaster | 12.5 | `97327927810765` | `121453364051193` | — |
| `SCS Valley Pine` | Wood | 10 | `107045404166745` | `136478657629198` | `95936829565164` |
| `SCS Fresh Powder` | Snow | 16 | `92394447951786` | `139382094214409` | `116135094239358` |
| `SCS Wind Powder` | Snow | 22 | `74871363556302` | `87859393898921` | `127124714598229` |

Основная сетка убираемого снега и запасные блоки используют `SCS Wind Powder`. Оставь `TextureID` сетки пустым. На детализированных участках полупрозрачный `Imprints` рисует тропы и колеи на той же сетке. Между следами атлас полностью прозрачен. Два последних изображения в таблице используются только при отсутствии нового материала.

| Покрытие House | Текстуры и привязка |
| --- | --- |
| `AlpineEstate.Pond.Lake` | Исходный лёд до [Homestead](#homestead). ColorMap `81167735050988`, RoughnessMap `94028242309353`, MetalnessMap `89422944502202`. |
| `Homestead.Rink.PondGlass` | В [Rink.glb](art.md#homestead) общий атлас задаёт царапины от коньков, иней и блеск. Верх льда остался при Y = 1,117. |
| `Imprints.png` · `135596526493852` | 1024 × 1536 px. Левые 768 px охватывают участок от X = −64 до X = 32 и от Z = −144 до Z = 48. Справа 256 px занимает проекция шин на 12 × 52 studs. Протектор идёт около X = 40 и 45. Для зачёта уборки используются [полосы Routes](../src/house/replicated/SnowGame/Routes.luau) с центрами X = 40,5 и 44,5 и полушириной 0,5 stud. |
| `Paths.png` · `124270257290999` | Вид сверху, 1024 × 1536 px. Общая проекция для Yard, SideYard и Backyard охватывает X от −64 до 64 и Z от −144 до 48. Север сверху. Для веранды, ступеней и сарая берётся чистый угол текстуры. |
| `DrivewayTread.png` · `113290905895954` | Две колеи, 256 × 1024 px на 12 × 52 studs. Клиент применяет рисунок для Driveway с одним полем. На каждом конце оставлен 1 stud чистого снега. |

В Lobby при `WinterHarbor.LakesideRevision = 3` у `Square.Piazza` и `Waterfront.Inlet` стоят меши `Promenade` и `Glacier` с [новыми картами PBR](art.md#лёд-берега-и-площадь-lakeside). Берега находятся в `WinterHarbor.Lakeside`. Коллизии и физика льда остались в `WinterHarbor.Walkable`. В Play проверь переход с площади на причал и выход на лёд.

В `ServerStorage._LakesideRollback` хранятся предыдущее покрытие площади `Paving`, прежний лёд и снятые детали сцены. Первую версию площади, камни и старые детали машин, включая `Truck.Depot`, ищи в `ServerStorage._HarborTrimRollback`. Покрытие старого депо лежит в `ServerStorage._HarborRollback.Retired.Thaw.ApronSurface`.

</details>

## Пакеты и старые копии

На `WinterHarbor.AlpineRevision = 1` в `Woods` находятся 233 одиночные ели и 26 рощ. В `Slopes` размещены 94 меша `Rock` с атрибутом `TrimSource` (`Slate`, `Gneiss`, `Scree`). В `Village`, `Square` и `MountainLine` обновлены 23 здания. Для проверки мешей и карт используй [исходные пакеты](art.md#winter-harbor) в `ServerStorage`. В `_AlpineRollback` находятся прежние деревья и фасады, ссылки на добавленные детали, исходные положения привязок и склонов, а также прежние значения параметров освещения. У `Square.Lodge.DailySpot` сохранены прежние мировые координаты.

При восстановлении различай шаблон, его детали в мире и сохранённую предыдущую версию. Например, в House видны все 19 мешей `ToolShop.Structure.DayWorkshop`, а 17 мешей `AlpineWorkshop` скрыты. В House у `Blockout.Decor.Snowman` скрыты все 17 мешей. В Lobby папка `Decor` перенесена в `ServerStorage._HarborRollback.Retired`. В `Blockout.HouseModel.ChaletDetails` в House видны четыре из двенадцати мешей. Часть фасада собрана в `ThawExterior`. В House дневные детали есть также в `Workspace.AlpineLight` и `Workspace.Thaw`.

| PackageId из Edit | Расположение связанной копии |
| --- | --- |
| `115506531961292` | Обе карты, `ServerStorage.SCS Alpine Service`. [Почтовый ящик и посадки](#alpine-service). Первая лавка в пакете не используется. |
| `112280896734856` | House, `ServerStorage.SCS Canvas Workshop`, меш `114074386988012` в `Thaw.Supplies.Saddlery`. |
| `123181717725896` | House, `Blockout.Town`, 22 MeshPart. После установки [Homestead](#homestead) ищи модель в `ServerStorage._HomesteadRollback`. В Lobby — `ServerStorage._HarborRollback.Retired.Town` |
| `107895758551723` / `88091793935120` | Обе карты, `ServerStorage.ValleyKits.Nature` / `Fences` |
| `102254115640440` | Обе карты, `ServerStorage.FestivalKits.SCS Snow Day Helper` |
| `125498268351522` / `79641625364170` | House, движок и снегоуборщик, на полках и в `ServerStorage.SnowTools` |
| `140344362253654` | House, `ServerStorage.SCS Valley Tool Workshop` |
| `104979332057950` | House, `ServerStorage.SCS Chalet Grounds`. Исходник `Grounds.glb` с девятью мешами хранится без правок. У девяти исходных копий до установки [Alpine Service](#alpine-service) общие габариты равны 90,68 × 3,56 × 161,45 studs (XYZ), всего 22 548 треугольников. |
| `80920324194926` | House, `ServerStorage.FestivalKits.SCS Alpine Tool Workshop` |
| `110345426374737` | House, `ServerStorage._BeforeThaw.ChaletDetails` |
| `125128501349716` / `120478316514040` | Lobby, `ServerStorage.SCS Valley Service Fleet` / `SCS Motor Pool Apron` |
| `89788917030438` / `122307153050354` | Lobby, `ServerStorage.FestivalKits.SCS Winter Festival Fir` / `SCS Mountain Depot` |

Под `ServerStorage` в обеих картах остались `_BeforeAlpine`, `_BeforeAlpineSky`, `_BeforeFestival`, `_BeforeMaterials`, `_BeforeThaw` и `_BeforeValley`. В House есть также `_BeforeAlpineTools`, `_WinterIndustrialRollback` и `_HousePassDisplayRollback`. Это частичные снимки. Наличие папки не гарантирует полный откат. До восстановления проверь состав и связь каждого пакета с местом.

В House внутри `ServerStorage` обнаружены десять старых скриптов — семь в `_Backup_BeforeTools`, два в `_Candidates`, один в `_OldSnowblower`. Перед переносом из этих папок проверь потомков модели. Текущая логика игры находится в [src](../src/).

## Как повторить сверку

1. Сопоставить ID открытых мест с [таблицей проекта](../README.md#places), убедиться, что в обоих окнах Edit.
2. Проверить пути и классы по файлам проектов, включая `Shared` в каждом месте. Сравнить `Source` с текстом Luau после нормализации CRLF в LF.
3. Сверить `TextureId`, `PackageLink.PackageId`, материалы и координаты с объектами в Edit. Для видимости учитывать `Transparency` у самих деталей.
4. Изменения, которые вносит сервер во время матча, проверять по [коду систем](systems.md) и при необходимости отдельным [прогоном TestSave](../CLAUDE.md#saves-and-testsave).
5. Проверить пути и классы `RemoteEvent` и `RemoteFunction`, ID мешей `PileMound`, `FindModels` и `LateDropModel`. После правок участка проверить маски снега, люки, калитки и обе точки сдачи по [таблице сценариев](../CLAUDE.md#focused-checks).
