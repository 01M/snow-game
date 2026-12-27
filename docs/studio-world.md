# Мир в Roblox Studio

House Map и Lobby входят в один experience `10769386775`. Параметры ниже относятся к картам в режиме **Edit**. Изменения во время матча описаны отдельно в [механиках игры](systems.md).

| Задача | Где искать |
| --- | --- |
| Перенести точку сдачи, лавку или калитку | [Участок House Map](#house-map) |
| Сопоставить инструмент, витрину и иконку | [Инструменты](#инструменты) |
| Найти номер грузовика, площадку очереди и табло | [Депо Lobby](#lobby) |
| Восстановить освещение или проверить покрытие | [Свет и материалы](#свет-и-материалы) |
| Найти шаблоны и импортированные модели | [Пакеты и старые копии](#пакеты-и-старые-копии) и [источники графики](art.md) |

## Где хранится мир

Rojo управляет деревьями скриптов из [house.project.json](../house.project.json) и [lobby.project.json](../lobby.project.json). Сборка в CI не содержит расстановку из `Workspace`, свет, материалы, экземпляры в `ServerStorage` или свойства камеры игрока. Для их восстановления нужна копия соответствующего места. Олег делает резервные копии и публикует обе карты.

На обеих картах в Edit включён стриминг с радиусами `64 / 1024` studs (`StreamingMinRadius / StreamingTargetRadius`). У `Blockout.Town` установлен `ModelStreamingMode.Persistent`. На клиенте проверяй наличие отдельных витрин и подписей при подгрузке. Пустой `StarterGui` здесь нормален. Окна создаются клиентскими скриптами.

Далее пути к объектам начинаются от `Workspace`, если служба не указана. Координаты даны в studs в порядке X, Y, Z. В таблицах размеры перечислены в том же порядке.

## House Map

Камера `StarterPlayer.CameraMode = LockFirstPerson`, минимальная и максимальная дистанции 0,5. Старт игрока — `SpawnLocation` в `(0, 1.5, 37)`. Журнал и магазин освобождают курсор на время работы с окном.

### Снег и проходы

В Edit у `SnowYard` есть `Score`, `YardPlatform`, `Manholes`, `Snowmelter` и `UpgradeShop`. Папки шести игровых зон и их состояния создаёт [BlowServer](../src/house/server/SnowGame/BlowServer.server.luau) при старте. Границы снега задаёт [ZoneConfig](../src/house/replicated/SnowGame/ZoneConfig.luau). Размеры плит ниже нужны для совмещения декора и земли. Менять контур уборки следует в конфигурации полей.

| Плита в Edit | Центр | Размер |
| --- | --- | --- |
| `SnowYard.YardPlatform` | `0, 0.5, 0` | `60 × 1 × 60` |
| `Blockout.Zones.Zone2_Driveway` | `42.5, 0.5, -9.5` | `19 × 1 × 81` |
| `Blockout.Zones.Zone3_SideYard` | `-46.5, 0.5, -26.5` | `27 × 1 × 115` |
| `Blockout.Zones.Zone4_Backyard` | `0, 0.5, -113` | `120 × 1 × 54` |

- Веранда и сарай относятся к первому этапу. Для настила веранды смотри `Blockout.PorchHub.PorchGround`, для мастерской — `ToolShop.Structure`. Условия раннего открытия проезда и остановки на 99% описаны в [механиках матча](systems.md#house-map-and-stage-gates).
- Под `Blockout.Fences` находятся `Gate_Driveway`, `Gate_SideYard` и `Gate_Backyard`. У каждого есть `GateModel` и `BillboardGui`. Сервер открывает вместе с воротами калитку `Shortcut_<зона>` в той же папке и скрывает `Blockout.SnowCaps.Gate_<зона>_Snow`. У калитки есть своя секция `Picket`. При переносе проверь проход через обе коллизии.
- Выезд автомобиля зависит от `Blockout.Props.Car.Collision` и передних секций `Blockout.FenceModel.Picket`. [DrivewayExit](../src/house/server/SnowGame/DrivewayExit.luau) отбирает секции по положению `Trim` возле Z = 31,5. Декоративной накладке нужно отдельное имя.
- Атрибут `YardSnowContacts` на `Workspace` хранит JSON со списком областей `[X, Z, радиус, сила затемнения]`. [SnowMeshClient](../src/house/client/SnowMeshClient.client.luau) применяет их ко всем полям с `GroundTopY = 1`. После переноса столбов, лавок или плавилки проверь примыкание снега. Игровую маску задают `Cuts` и детали с атрибутом `SnowBlock`.
- Тег `RewardLight` связывает детали с [подсветкой зон](../src/house/client/RewardLightsClient.client.luau). Распределение по `Zone` — Yard 6, Veranda 15, Shed 18, Driveway 4, SideYard 4, Backyard 15. В последнюю группу входят 11 ламп `AlpineEstate.Festoon.Filament` с `Order` от 6 до 16 и цветом `OnColor`.

### AlpineEstate

Под `Workspace.AlpineEstate` собраны модели участка. Размеры ниже даны в плоскости XZ. [Генератор](art.md#alpineestate) также меняет отдельные объекты за пределами этой папки.

| Место | Модели и привязки |
| --- | --- |
| Yard, Veranda | `Porch` — почтовый ящик, подпорные стенки и лыжи у входа. На дорожке X от −3 до 3 снега меньше. Перед лавкой и ступенями нужен свободный проход. |
| Driveway | `MotorCourt` — детали гаража и водостока, ограждение баков, вешки и дорожный слив. Полоса X от 38 до 47 включает обе колеи. Восточная граница `Perimeter_DrivewayE` проходит при X = 53. |
| SideYard | `Cordwood` — дровяник. Вырез в поле X от −60 до −53, Z от −29 до −12. Камни и полоса тонкого снега шириной 9 studs идут по одной извилистой линии через третий люк. |
| Backyard | `Bathhouse` — баня с вырезом X от −47 до −31, Z от −140 до −129. `Pond` — каток 40 × 22 с центром в (−4, −115). `Goal` и `Festoon` — хоккейные ворота и гирлянда. Снег над льдом входит в объём уборки. |
| По периметру | `Needles` содержит копии мешей ели из `Blockout.Trees` без коллизий. |

У бани и дровяника невидимые основания `Footprint` с `SnowBlock` удерживают игрока и кучи снаружи. Тег `SnowPileBarrier` для расчёта [движения куч](systems.md#piles-deposits-and-credit) назначает сервер при запуске. Для проверки проходов от спавна используй [проверку участка](../scripts/studio-lot-check.luau) в Edit или в начале TestSave. Она применяет сетку с шагом один stud без прыжков.

Для отката сохрани `ServerStorage.AlpineEstateUndo`. В нём лежат ссылки `Original` с прежними свойствами и родителями, ссылки `Added` на добавленные объекты и прежний JSON `OldContacts`. Сначала сверь правки, сделанные после установки. Запусти сгенерированный установщик в Edit с `REMOVE = true`. Простое удаление `AlpineEstate` оставит изменения оград, люков и старого декора. При возврате старой карты отдельно согласуй версию `ZoneConfig` в Rojo.

### Сдача снега и покупки

| Узел | Привязка |
| --- | --- |
| Основная плавилка | `SnowYard.Snowmelter.SellZone`, центр `17, 4.5, -38`, размер `14 × 8 × 14`. У невидимой зоны выключены `CanCollide`, `CanTouch` и `CanQuery`. Сервер проверяет положение игрока относительно зоны. Для вывески нужны `IndustrialNameplate.Melter_Enamel` и резервный `MelterBillboard` под `SellZone`. |
| Вторая плавилка | При `SideYard.State = active` или `finished` [MelterServer](../src/house/server/SnowGame/MelterServer.server.luau) создаёт `SnowYard.LateSnowDrop`. Центр зоны `-39, 4.5, -76`, размер `8 × 8 × 8`. Смещения печи и проталины заданы отдельно в [LateDrop](../src/house/replicated/SnowGame/LateDrop.luau). Шесть мешей берутся из [LateDropModel.rbxmx](../src/house/server/SnowGame/LateDropModel.rbxmx). |
| Люки | В `SnowYard.Manholes` находятся четыре модели. В Yard — `Manhole1` (−14, 1.09, 8) и `Manhole2` (15, 1.09, −12), в SideYard — `Manhole3` (−46, 1.09, −24), в Backyard — `Manhole4` (30, 1.09, −114). У каждой сохрани `Lid` как `PrimaryPart`, а также `Rim` и `WetRing`. Постоянные `ManholeBillboard` выключены. Указатель выбирает люк в открытой зоне кучи. Расчёт за кучу описан в [экономике](progression.md#cash-payouts). |
| Рюкзак | Корпус — `Blockout.BackpackShop`. Якорь — `SnowYard.UpgradeShop` в `-23.60, 4.40, -25.50`. Там находятся `CounterPlaque`, `ShopBillboard`, `UpgradePrompt` с дистанцией 12. |

Все четыре пропуска доступны в окне магазина. Во дворе нет активных `ShopPass`. Резервные витрины с промптами и оформлением лежат в `ServerStorage._BeforeCrewYard.PassShowcase`. [PassShowcaseClient](../src/house/client/PassShowcaseClient.client.luau) поддерживает прежнюю расстановку при откате.

[Скрипт расстановки](../scripts/studio-crew-yard.luau) запускается только в Edit на House. Он переносит лавку `Thaw.Supplies`, коллизии и прилавок к западной ограде, подводит дорожку к ступеням и обновляет примыкания снега. Повторный запуск оставляет готовую сцену на месте. Если возвращаешь обе расстановки, сначала откати `AlpineEstate`, затем выполни скрипт лавки с `undo = true`. Оба меняют `YardSnowContacts`. Для проверки подойди к прилавку лицом на запад. Проверь цену на эмали, покупку за Cash и свободный проход к инструментам.

### Инструменты

У четырёх шаблонов `ServerStorage.SnowTools` значения `Tool.TextureId` совпали с картинками в [Shared.Ui](../src/shared/replicated/Ui/init.luau). Ключом служит `SnowToolId`. Видимое название можно переводить отдельно.

| Шаблон | ID в коде | TextureId без префикса | Модель и витрина |
| --- | --- | --- | --- |
| Рука | `Hand` | `133350080758733` | Базовое действие без экипированного Tool. Шаблон сохранён в хранилище. |
| Лопата | `Shovel` | `93930405189267` | Четыре MeshPart, витрина `ShovelA` |
| Движок | `Blower` | `109010347686270` | Пять MeshPart, `SCS Snow Pusher` |
| Снегоуборщик | `Vacuum` | `78468385581161` | Семь MeshPart, `SCS Snowblower` |

Все три полки `ToolShop.Shelves.Shelf_<ID>` используют `ShedPricePlaque_ArtPrototype` из пяти мешей. Под `PromptAnchor` находятся `BuyPrompt` с дистанцией 7 и `PriceBillboard`, на якоре — `ShopToolId`. После замены витрины проверь привязку цены и фактическую покупку. Цены определяет [Config](../src/house/replicated/SnowGame/Config.luau).

Пять шаблонов комьев лежат в `Workspace.ShovelChunkTemplates` с режимом `Persistent`. Меш кучи синхронизируется через [PileMound.rbxmx](../src/house/replicated/SnowGame/PileMound.rbxmx). Для снегоуборщика важны локальные координаты выходной трубы относительно `Handle` в [SnowParticles](../src/house/client/SnowParticles.client.luau).

## Lobby

Камера `Classic` с диапазоном 0,5–128. `SpawnLocation` в `(0, 0.55, 30)`. Настройки очереди и ссылка на House лежат в [Lobby.Maps](../src/lobby/replicated/Lobby/Maps.luau). Доступна одна карта.

### Грузовики

Пять узлов `Blockout.QueuePads.Queue1` … `Queue5` состоят из четырёх частей. При переносе меняй положение всей группы. До запуска матча каждому грузовику нужен собственный `Pad.QueueIndex` от 1 до 5.

| Часть | Назначение и контрольные значения в Edit |
| --- | --- |
| `Pad` | Игровая площадка размером `12 × 0.3 × 12`. Центры по X — −40,5, −20,25, 0, 20,25, 40,5. Для всех Y = 2,47, Z = −30. Оставь `PadGui` с источниками состояния очереди. |
| `Sign` | Верхнее табло размером `6.8 × 3.4 × 0.16`, Y = 8,7. За видимую информацию об очереди отвечает [LobbySignsClient](../src/lobby/client/LobbySignsClient.client.luau) через `BoardGui.Board`. |
| `Truck` | Внутри `Depot` и `ThawFleet`. У всех пяти есть `ThawFleet.Presswork.FleetPlate` для номера. У третьего также `ThawFleet.WorkLamp`. [WinterStation](../src/lobby/server/WinterStation.server.luau) ставит номер на пластину до проверки дневного режима. |
| `TruckCollision` | Отдельные детали кузова, кабины, бортиков, колёс и трапа `Ramp`. При визуальной тряске машины игрок стоит на этой геометрии. |

У `Truck.Beacon.PointLight` и `Truck.Metal.Exhaust.ParticleEmitter` начальное состояние выключено. Эффектами отправления управляет [LobbyTruckClient](../src/lobby/client/LobbyTruckClient.client.luau). Старые кассеты и врезной экран третьего грузовика хранятся в `ServerStorage._LobbySignsRollback.RetiredTruckDisplays`.

### Площадь

Ниже все пути начинаются с `Blockout`. В трёх точках взаимодействия дистанция равна 10, удержание не требуется.

| Объект | Привязка |
| --- | --- |
| Магазин | `LeftStalls.ShopStall.ShopPromptAttachment.ShopPrompt` в `-48, 3, 6` |
| Улучшения | `LeftStalls.UpgradeStall.StatsPromptAttachment.StatsPrompt` в `-48, 3, -8` |
| Календарь | `World.Gazebo.Floor.DailySpot` в `51, 2.4, -1`, внутри `DailyMarker` и `DailyPrompt` |
| Рекорды | `Records.Board` с тегом `RecordsBoard`. [LobbyRecordsClient](../src/lobby/client/LobbyRecordsClient.client.luau) ищет `LobbySignArt.Record_Print`. |
| Три вывески | У лавок и `RightArea.Stage` сохранены `BillboardGui` и `LobbySignArt`. Тег `LobbySignFace` стоит на двух `Kiosk_Print` и одном `Gazebo_Print`. |
| Горка | `World.Hill.Slide` содержит восемь `Chute`. Точка старта `RagdollStart` помечена тегом `SlideStart`. |

В `SoundService.LobbyMusic` поле `SoundId` пустое. [LobbyHudClient](../src/lobby/client/LobbyHudClient.client.luau) добавляет кнопку музыки только с заполненным ID. Шум ветра и отклик меню идут через [Soundscape](../src/shared/replicated/Ui/Soundscape.luau).

## Свет и материалы

В обеих картах у `Workspace` установлен атрибут `DayShift = true`. [WinterLight](../src/shared/replicated/WinterLight.luau) при этом пропускает старый пресет сумерек. Время и небо задаёт каждое место. [SnowfallClient](../src/shared/client/SnowfallClient.client.luau) выбирает дневную частоту снега. [WinterYard](../src/house/server/WinterYard.server.luau) при старте задаёт цвет газона в Yard, SideYard и Backyard как `RGB(116, 121, 106)`.

Для обеих карт `LightingStyle = Realistic`, `GlobalShadows` и `PrioritizeLightingQuality` включены. Активны `Atmosphere`, `WinterColor`, `Bloom` и `WinterSky`. Выключены `SunRays` и `DepthOfField`. У `WinterSky` отключены небесные тела и выставлено ноль звёзд. Значения округлены до тысячных.

| Свойство | House Map | Lobby |
| --- | ---: | ---: |
| ClockTime | 7.72 | 13.1 |
| GeographicLatitude | 55 | 51 |
| Brightness | 3.12 | 0.81 |
| ExposureCompensation | −0.025 | −0.05 |
| ShadowSoftness | 0.43 | 1 |
| EnvironmentDiffuseScale | 0.385 | 0.54 |
| EnvironmentSpecularScale | 0.54 | 0.69 |
| Atmosphere.Density / Haze | 0.161 / 0.108 | 0.157 / 0.09 |
| WinterColor.Contrast / Saturation | 0.029 / −0.106 | 0.043 / −0.088 |
| Bloom.Intensity | 0.128 | 0.206 |

<details>
<summary>Идентификаторы граней WinterSky и текстур</summary>

Здесь и в таблицах моделей указана числовая часть `rbxassetid://`.

| Грань | House Map | Lobby |
| --- | --- | --- |
| `SkyboxBk` | `136718126456723` | `132556546583946` |
| `SkyboxDn` | `97107397169298` | `97107397169298` |
| `SkyboxFt` | `74490128360480` | `94624008079863` |
| `SkyboxLf` | `85204550347756` | `107111281356949` |
| `SkyboxRt` | `106007898161536` | `89251293857586` |
| `SkyboxUp` | `121405185601503` | `110020107918538` |

В обеих картах совпали имена, базовые материалы, масштаб и карты четырёх вариантов `MaterialService`. Поле `MetalnessMap` у этих вариантов пустое.

| Вариант | База | StudsPerTile | ColorMap | NormalMap | RoughnessMap |
| --- | --- | ---: | --- | --- | --- |
| `SCS Service Enamel` | Metal | 10.5 | `72360007985116` | `134039452002910` | `115611945256616` |
| `SCS Chalet Lime` | Plaster | 12.5 | `97327927810765` | `121453364051193` | — |
| `SCS Valley Pine` | Wood | 10 | `107045404166745` | `136478657629198` | `95936829565164` |
| `SCS Fresh Powder` | Snow | 16 | `92394447951786` | `139382094214409` | `116135094239358` |

В Lobby видимое покрытие — `Thaw.ApronSurface`. У него `MeshId = 84574649791785`, материал Asphalt, коллизии выключены. На `SurfaceAppearance` с режимом Overlay стоят ColorMap `107496197460844`, NormalMap `78624966526815`, RoughnessMap `130244207770525` и MetalnessMap `137943439036350`.

</details>

## Пакеты и старые копии

При восстановлении различай шаблон, его детали в мире и сохранённую предыдущую версию. Например, в House видны все 19 мешей `ToolShop.Structure.DayWorkshop`, а 17 мешей `AlpineWorkshop` скрыты. В обоих местах у `Blockout.Decor.Snowman` скрыты все 17 мешей. В `Blockout.HouseModel.ChaletDetails` в House видны четыре из двенадцати мешей. Часть фасада собрана в `ThawExterior`. Дневные детали есть также в `Workspace.AlpineLight` и `Workspace.Thaw`.

| PackageId из Edit | Расположение связанной копии |
| --- | --- |
| `123181717725896` | Обе карты, `Blockout.Town`, 22 MeshPart |
| `107895758551723` / `88091793935120` | Обе карты, `ServerStorage.ValleyKits.Nature` / `Fences` |
| `102254115640440` | Обе карты, `ServerStorage.FestivalKits.SCS Snow Day Helper` |
| `125498268351522` / `79641625364170` | House, движок и снегоуборщик, на полках и в `ServerStorage.SnowTools` |
| `140344362253654` | House, `ServerStorage.SCS Valley Tool Workshop` |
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
5. Проверить пути и классы `RemoteEvent` и `RemoteFunction`, ID мешей `PileMound` и `LateDropModel`. После правок участка проверить маски снега, люки, калитки и обе точки сдачи по [таблице сценариев](../CLAUDE.md#focused-checks).
