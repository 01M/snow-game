# Что живёт в Studio, а не в src/

Rojo этим не управляет: всё хранится в местах и сохраняется публикацией. Состав объектов и значения Lighting сверены в Studio 2026-10-31 в режиме чтения. Отметка `[не проверено]` значит, что подтвердить в Studio нельзя.

## House Map: Workspace

- **`SnowYard`** (в edit mode): `Score` (IntValue, порции всех зон), `YardPlatform` (земля, верх Y = 1), `Snowmelter`, `UpgradeShop`, `Manholes`.
- **В runtime** там появляются папки зон `Yard`, `Veranda`, `Shed`, `Driveway`, `SideYard`, `Backyard` (`ZoneBounds`, `Score`, `Total`, `State`), `Piles` и `Finds` (находки, их создаёт `FindServer`). Клиенты создают `workspace.LocalSnow`.
- **`Snowmelter`** (17, 1, −38), справа от двери: меши `Melter_<материал>` без коллизии, коллизия — невидимые `CollisionBody`, `CollisionBase`. Пар `SteamVent`, `HopperVent`. `SellZone` — невидимая зона продажи 14×8×14.
- **`Blockout.BackpackShop`** (−21.5, 1, −23), в левом дальнем углу зоны Yard, прилавком к дорожке (поворот 35°): меши `Shop_<материал>`, коллизия `CollisionSlab`, `CollisionBody`, `CollisionPropsL/R`, свет `LampA/B`, `LanternL/R`, пар `SteamVent`.
- **`SnowYard.UpgradeShop`** (−19.8, 4.4, −20.5): невидимый Part-якорь у прилавка, в нём `UpgradePrompt` и `ShopBillboard`. **Скрипты ищут именно его, не удалять.** `ShopBillboard.StudsOffsetWorldSpace` = (0, 7.6, 1.9): ниже его загораживал фонарь (2026-11-02).
- **`Manholes`**: `Manhole1` (−14, 8), `Manhole2` (15, −12). PrimaryPart `Lid` с `PointLight`, `Steam`, `ManholeBillboard`.
- **Огни-награда** (тег `RewardLight`, атрибуты `Zone`, `Order`, `OnColor`, в месте стоят погашенными): `Props.GardenLamp.Light` — у дорожки перед домом зона Yard, за домом Backyard; `RewardLights`: `Lamps_Driveway`, `Lamps_SideYard` (4 фонаря из `WorldKit.GardenLamp`), `Garland_Veranda` (на рейке перил), `Garland_Shed` (вокруг двери). Источников `RewardGlow` 10 на все зоны, остальное — лампочки без света. Гирлянды на доме `House_Bulb*` — один меш на цвет, они горят всегда.
- **`PassShowcase`**: пропуска на постаментах: `Pass_VIP` у сарая, `Pass_BigBackpack` у лавки, `Pass_AutoSell` (уменьшенная копия мешей снегоплавилки, у ступеней веранды) и `Pass_X2Cash` (монеты и табличка `X2Sign`) у снегоплавилки. Подписи видны с 22 studs, иначе издали накладываются. Деталь с тегом `ShopPass` и атрибутом `ShopPassKey` несёт `PassPrompt` и `PassBillboard` или `SignGui`. Всего 37 деталей, без коллизии только декор.
- **`ToolShop`**: `Structure` и `Shelves` с `Shelf_Shovel`, `Shelf_Blower`, `Shelf_Vacuum`. На полке `PromptAnchor` (атрибут `ShopToolId`, `BuyPrompt`, `PriceBillboard`) и витрина `Display`.
- **Прототип ценника Shovel (2026-11-15, ждёт визуального одобрения):** под `ToolShop.Shelves.Shelf_Shovel` установлен `ShedPricePlaque_ArtPrototype`, 5 MeshPart из Blender, основа шириной 3.04 studs, без коллизий, touch/query, Anchored. `SnowGame.ShedPricePlaque` рисует только персональный SurfaceGui на `Plaque_CreamEnamel`; прежние 6 Parts больше не создаются. Цены/покупка/владение остались прежними. Нативная локальная копия геометрии: `blender/exports/shed_price_plaque/ShedPricePlaque_Playable.rbxm`; исходный импорт и прежние материалы сохранены там же в `rollback/` и в `ServerStorage._ShedPlaqueBeforeStaging` / `_ShedPlaqueBeforeMaterialTuning`. См. README рядом с RBXM: реальные Play-скриншоты, восстановление и ограничения. Модель пока в открытом месте, Place не публиковался; один только Rojo геометрию не устанавливает. Остальные вывески не менялись.
- **Табло в мире (House Map, 2026-11-02):** все `BillboardGui` в Workspace переведены на шрифт Nunito Heavy, как в `Ui`. Плашки — тёмные (30, 38, 64) с контуром 3 px, заголовки табло лавки и плавилки янтарные; у табло без плашки тёмная обводка текста. Эти правки хранятся в месте, а не в `src/`.
- **House Map world UI (Commit 15, 2026-11-15):** актуальное оформление ценников сарая, лавки рюкзаков, плавилки и витрин пропусков теперь задаётся клиентами через `SnowGame.WorldUi`, с токенами, SVG-иконками и Nunito из `Ui`. Три таблички 3.4×1.05 studs на передней стороне стеллажей и одна 4.4×1.3 на прилавке — локальные `WorldPricePlate` с `SurfaceGui`, без коллизий, touch/query и серверного состояния. Они создаются из кода, поэтому отдельных изменений карты для сохранения нет. Старые ценники выключаются локально; сарай учитывает подгрузку объектов. Плавилка имеет компактную подпись перед корпусом с дальностью 40 studs, витрины — подписи 2.8×0.95 studs с дальностью 14. Нативные промпты сохранены, локализованы и смещены отдельно от ценников; цены и серверные покупки не менялись.
- **Прототип ценника лопаты (2026-11-15, ожидает визуального одобрения):** только `Shelf_Shovel` использует `SnowGame.ShedPricePlaque` вместо прежней синей плашки. Это шесть локальных Parts: рамка 2.94×1.03, кремовое лицо 2.82×0.91 и две Г-образные клипсы из двух деталей каждая. Крепление вычисляется от `Board.CFrame`; печать Nunito и существующие Cash/Check — прозрачный `SurfaceGui`. Нехватка Cash обозначена красной ценой и монетой с минусом, владение — check и локализованным текстом. Физика и серверные покупки не затронуты; остальные вывески сохранены. Геометрия создаётся во время игры, сохранять модели в Studio не требуется.
- **`ShovelChunkTemplates`** (2026-11-04): Model, `ModelStreamingMode = Persistent`, с 5 MeshPart `SnowChunk1`…`SnowChunk5` — шаблоны комьев лопаты для `ShovelChunksClient` (см. `docs/systems.md`). Источник — `blender/exports/snow_chunks/*.obj` (по 332 треугольника, самая длинная сторона 1 stud), импорт Олега через 3D Importer. Формы: блин, «почка», «арахис», ком с отломанным боком, плотный ком. Шаблоны скрыты: Transparency 1, Anchored, без коллизии и теней, Snow белый, стоят под картой на Y = −150. **Скрипт ищет модель по имени, не удалять и не переименовывать.** Модель живёт в месте, поэтому публикуется вместе с кодом: без неё вместо комьев будут шары.
- **`SpawnLocation`** (0, 1.5, 37): на тротуаре, вне зоны Yard.
- **`Blockout`** (редизайн 2026-11-01):
  - `HouseModel` объединяет дом из `blender/house.py`, отделку `ChaletDetails` и исходную невидимую коллизию `Collision`.
  - `FenceModel`: секции штакетника и дощатого забора. `Fences`: невидимые стены высотой 20 и ворота `Gate_Driveway`, `Gate_SideYard`, `Gate_Backyard`. Деталь ворот тоже невидимая коллизия, видимый меш — её потомок `GateModel`; `openGate` прячет и его. `SnowCaps`: только невидимые `<Gate>_Snow`.
  - `Bounds`: невидимые стены. Игрок ходит только вдоль своего участка, по тротуару до `x = ±32` и до снежного вала у дороги (`z = 43`), дальше стены `SidewalkW/E` и `RoadEdge`.
  - `Fences`: задний двор выходит к стене дома, общего забора больше нет. Проход между домом и забором двора закрыт стенкой `Fence_HouseWest`, иначе из первой зоны можно попасть в четвёртую.
  - `Street` (дорога, тротуары, `YardCurb`, `CurbW/E`, `SidewalkSnowW/E` — снег на тротуаре за границей, `RoadMarks`), `StreetLamps`, `Snowbanks` (`RoadBank`, `SideBank` — вал у границы), `ParkedCars`, `Trees` (72 ели двух видов, по три меша).
  - `Neighborhood` содержит 22 соседних дома трёх видов, из них 12 с отделкой `AlpineTimber`. `Town` из `blender/alpine_town.py` окружает участок. У обеих групп домов сохранён режим Persistent на моделях.
  - `Zones`, `PorchHub`, `LawnBase` (верх 0.98, чуть ниже зональных плит). Земля под снегом подобрана на контраст со снегом (Олег, 2026-11-04): газон в зонах `YardPlatform`, `Zone3`, `Zone4` — Grass (66, 124, 52); `LawnBase` за зонами — прежний Grass (92, 108, 72); садовая дорожка `Decor.FrontPath` — Brick (168, 72, 54); площадка у дома `PorchGround` — Cobblestone (160, 136, 110) (терраса за домом, `Props.Stone` 36×14, осталась прежней); тротуар `Street.Sidewalk` — Concrete (96, 102, 114), Reflectance 0.05; бордюр `YardCurb` — Concrete (86, 90, 100); подъезд `Zone2` — Asphalt (38, 40, 47), Reflectance 0.1. Куски зон, которые плиты зон не покрывали и где под снегом был `LawnBase` (полосы у боковых заборов, проход между домом и забором, угол у гаража, щель между газоном и площадкой у дома, края бокового и заднего двора), закрыты плитами `Blockout.ZoneLawnFill` (12 шт., газон зон, верх 1.0 как у зональных плит, без наложений). Найдены лучами по сетке 0.5 stud по форме полей `ZoneConfig`; подъезд не трогали.
  - `Props`: предметы в зонах, камни, терраса. `Decor`: `SnowBlocks`, `FrontPath`, `Snowman`, `Mailbox`.
  - Листва кустов (`Bush.Leaf`, цвет (64, 110, 58)) и венок `House_Pine` — материал Grass. Fabric на них выглядел как вязаный свитер (2026-11-02). Так же в `WorldKit.Bush.Leaf`.
  - Снеговик стоит на лужайке у тротуара (−24, 14), лицом к точке появления, левее линии взгляда на табличку ворот SideYard: раньше он стоял внутри куста у сарая. Пересечения предметов проверяются `GetPartsInPart` (геометрия Default), рамки `GetBoundingBox` у круглых мешей дают ложные срабатывания.
- **Снег и препятствия:** форма снега задаётся в `ZoneConfig` (см. `docs/systems.md`), предмет на карте её не меняет и просто стоит в снегу: снег под ним достаётся инструментом, коллизия ему не мешает. Если до середины предмета не дотянуться, под ним нужна деталь с атрибутом `SnowBlock`: `Decor.SnowBlocks` (машина, поленницы) или сама коллизия (`Snowmelter.CollisionBase`, `BackpackShop.CollisionSlab`). Новая площадка выше земли требует своего поля в `ZoneConfig`, иначе снег останется под ней. Дорожки и камни с верхом ниже Y = 1.2 снег не прячут.
- `ServerStorage.WorldKit`: образцы моделей из `blender/world_kit.py`, новые предметы клонируются отсюда. Старые объекты там же: `_OldHouse`, `_OldPineUnions`, `_OldFencePillars`, `_OldFenceCaps`, `_OldNeighbors`, `_OldLamps`.
- `[не проверено]` Декор ставился как Anchored без коллизии. Служебные подписи блокаута выключены, подписи зон и ворот оставлены.

## House Map: инструменты

`ServerStorage.SnowTools`: Tool с атрибутом `SnowToolId`, имена по-русски, у всех невидимые `Handle` и `Nozzle`. `SuctionDust` есть у Лопаты, Движка и Снегоуборщика. Звук `SuctionLoop` у Снегоуборщика убран 2026-11-08 (звук теперь в `ToolSfxClient`). Вперёд = −Z от Handle. StarterPack пуст.

| Инструмент | Id | Иконка `TextureId` | Модель |
|---|---|---|---|
| Рука | Hand | 81467688374407 (`Icon` в `Config.Tools`) | Больше не выдаётся, модель не используется. `[не проверено]` «Cartoon glove» 15603104393 (Squidward77chair), манжета Cuff |
| Лопата | Shovel | 94854665192337 | С 2026-11-05 вариант A из `blender/shovel.py` (FBX `blender/exports/shovel/shovel_a.fbx`): 4 MeshPart `ShovelPlastic`, `ShovelMetal`, `ShovelSteel`, `ShovelGrip`, сварены с Handle в перекладине D-ручки. Grip подобран от корпуса (ковш над ямой среза), не от камеры. Витрина `Shelf_Shovel.Display.ShovelA` — те же меши, Anchored, масштаб под полку. Старая модель («CSG Snow Shovel» 2878167216) и старая витрина (`Display_ShovelMesh`) в `ServerStorage._OldShovel`. Вариант B и импорты FBX в `ServerStorage._ShovelCandidates`, пока Олег не решит. Откат: вернуть `_OldShovel.Лопата` в `SnowTools` вместо новой, `Display_ShovelMesh` (имя `ShovelMesh`) в `Display` вместо `ShovelA`. |
| Движок | Blower | 75822675257669 | `blender/snow_pusher.py` → модель 125498268351522, 5 MeshPart, 4844 треугольника, 3,632 × 2,778 × 4,132 studs |
| Снегоуборщик | Vacuum | 87257815873674 | `blender/snowblower.py` → модель 79641625364170, 7 MeshPart, 6984 треугольника, 2,610 × 2,537 × 3,570 studs |

### Подгонка инструментов в House Map

- 2026-12-26 в Studio обновлены шаблоны в `ServerStorage.SnowTools` и соответствующие `Workspace.ToolShop.Shelves.Shelf_<Id>.Display`. Оригиналы инструмента и витрины каждой пары лежат в `ServerStorage._BeforeAlpineTools.<Id>`. При возврате заменять пару целиком, в SnowTools оставлять по одному Tool на SnowToolId.
- В GLB этих двух инструментов начало координат совпадает с Handle, 1 единица соответствует 1 stud. У вставленных пакетов масштаб 1, локальный поворот относительно Handle по Y на 180°. Проверять по направлению отвала и фар к −Z. У снегоуборщика имена MeshPart начинаются с `Blower_`, хотя его игровой Id — `Vacuum`.
- При импорте Studio показала все 12 мешей серыми. В экземплярах пакетов восстановлены Color и Material из палитр Blender. У каждой детали выключены CanCollide, CanTouch и CanQuery. В руках детали Massless и соединены с Handle через WeldConstraint. Сохранены Grip, Nozzle, SuctionDust и исходные TextureId. Витрины закреплены. Движок уменьшен до 0,79 и повёрнут по X на −69°, снегоуборщик уменьшен до 0,89 и повёрнут по Y на 110° до учёта импортного разворота.
- Поправки находятся в экземплярах пакетов в Studio. Обновление пакетов из исходных моделей может сбросить их. Публикацию пакетов и мест не выполняли.

## House Map: прочее

- `StarterPlayer`: `CameraMode = LockFirstPerson`, зум 0,5–0,5.
- `TextChatService.ChatWindowConfiguration.VerticalAlignment = Center`: чат слева по центру.
- `Baseplate` — материал Snow.

## Lobby

Редизайн 2026-11-02: снегоуборочное депо в том же стиле, что карта «Дом». Двор x ±60, z −60..40.

- `SpawnLocation` (0, 0.53, 30): невидимая, на круглой площади у ворот, смотрит на грузовики.
- Площадь появления (2026-11-02): круг меша `Plaza.Stone` (радиус 11) выходит за забор до z = 41. Край снаружи закрыт сугробом `Props.Snowbank` за воротами (z = 42), изнутри — таким же сугробом перед воротами (z = 38). Сверху лежит `Plaza.SpawnDisc` (UnionOperation из цилиндра, обрезан по z = 37.6, Cobblestone (96, 100, 116), верх Y = 0.52): он прячет снежные полосы меша `Plaza.Snow`, которые заходили на круг. Кольцо `Light`, `Collision.Disc` и точка появления подняты под новый верх. Санки перенесены к концу горки.
- **CSG по MeshPart не использовать:** `SubtractAsync` по MeshPart даёт MeshPart без `MeshId`, у клиента в Play он рисуется шахматной клеткой. CSG по обычным Parts (UnionOperation) работает. `Plaza.Snow` через CSG вообще не режется (non-manifold). Чтобы по-настоящему поменять круг, нужно править `plaza()` в `blender/lobby.py` и заново импортировать меш. Фонари и ёлка стоят так, чтобы из камеры у точки появления были видны все пять табличек.
- `Blockout.QueuePads.Queue1`–`Queue5`, ряд на z = −30, x = −48..48 с шагом 24:
  - `Pad` — деревянный настил кузова (верх Y ≈ 2.62), `QueueIndex`, `PadGui`. Настила в меше нет, видимые доски — сама эта деталь.
  - `Sign` (12×6, центр y = 14.9, z = −38.6) — табло на крыше кабины, `BoardGui`.
  - 2026-11-25: на всех пяти грузовиках используются штатная деталь `Sign` с исходной прозрачностью и исходный `BoardGui` с оранжевой полосой и белым кантом. `LobbySignsClient` выводит состояние и счётчик из `Pad.PadGui` внизу тёмного поля и скрывает плавающую копию, пока работает табло. Экспериментальные `LobbySignArt` убраны из `Workspace` в `ServerStorage._LobbySignsRollback.RetiredTruckDisplays`. При переносе на более раннюю копию Lobby нужно восстановить прозрачность пяти `Sign` из `Truck1_OriginalFace`–`Truck5_OriginalFace` и убрать экспериментальные модели с этих же деталей.
  - `Truck` — меши грузовика: `Beacon` с выключенным `PointLight`, в `Metal` вложение `Exhaust` с дымом. Их включает `LobbyTruckClient`. Трясутся кабина, борта и отвал; `Dark`, `Metal` и трап (`RampEdge`, `RampMetal`) неподвижны.
  - `TruckCollision` — невидимая коллизия и трап `Ramp`. Лежит отдельно от `Truck`, потому что тряска двигает только меши.
  - Точка выталкивания (z = −18) — конец трапа, её не загораживать.
- `Blockout.World`: `Plaza`, `BigTree` (32, 18), `ShopKiosk` (−48, 6), `UpgradeKiosk` (−48, −8), `Gazebo` (48, −1), `Hill` (начало −34, 27), `Fence`, `Houses`, `Street`, `Lamps`, `GardenLamps`, `Props`.
- **Горка `Hill.Slide`:** `Chute` — 8 невидимых плит со скоростью `AssemblyLinearVelocity` 30 вниз по скату, поэтому спуск работает без скрипта. `Wall` не дают выпасть и зайти под жёлоб, `Stairs` — наклонная коллизия лестницы.
- `Blockout.Records.Board` (тег `RecordsBoard`) — доска таблицы лучших в беседке, текст рисует `LobbyRecordsClient`.
- `LeftStalls.ShopStall`, `LeftStalls.UpgradeStall`, `RightArea.Stage` теперь невидимые якоря подписей, в них остались `Localized` и `LocaleKey`.
- 2026-11-08 (UX-1): в `LeftStalls.ShopStall` добавлен `ShopPromptAttachment` (на 9 stud ниже якоря, у земли) с `ProximityPrompt` `ShopPrompt` (теги `Localized` и `ShopPrompt`, `LocaleAction` = `Lobby.World.ShopPrompt`, `LocaleObject` = `Lobby.World.Shop`, дистанция 10): `LobbyHudClient` открывает по нему окно магазина. Подпись `UpgradeStall` выключена (`BillboardGui.Enabled = false`) до появления перерождения. Сохраняется публикацией места.
- `Blockout.Bounds` задаёт невидимые стены двора. В `Blockout.Town` стоит та же долина, что в House. В `Decor` находятся `Trees` (76 елей) и `Snowman`. У шести `World.Houses` добавлена отделка `AlpineTimber`.
- У новых кустов рябины листва SmoothPlastic. Поленница, куст, баки и сугроб у крайних грузовиков отодвинуты так, чтобы не входить в грузовики; сугробы за грузовиками упираются в отвалы намеренно.
- `ServerStorage`: `LobbyKit` (образцы из `blender/lobby.py`), `WorldKit`, `_OldLobby` (старые забор, дома, фонари, 30 ёлок `PineA` на union и прочее).
- `SoundService.LobbyMusic`: сейчас `SoundId` пустой, трек выбирает Олег. Новый трек — вписать `rbxassetid://<id>` в `SoundId`, код менять не нужно. Раньше стоял 1837484932, `[не проверено]` APM «You're In Style».
- Устройство табличек и правила об именах — в `docs/systems.md`, раздел «Лобби».
- `[не проверено]` Стартовое место сменить нельзя: лобби опубликовано поверх старого Snow через Publish As → Overwrite.

## Графика (одинаково в обоих местах)

### Зимние сумерки в Play

Свет в игре задаёт `src/shared/replicated/WinterLight.luau`. В лобби его включает `PlazaClient`, в House Map — `WeatherClient` перед тем, как запомнить освещение для возврата после погоды. Оба места используют существующие WinterSky, Atmosphere, Bloom и WinterColor. В Edit сохраняется исходный свет места.

- В House Map `WinterYard` один раз при старте сервера настраивает фасад, огни, покрытие дорожек и траву. Свет окон привязан к мешу House_Light. При замене дома проверить смещения. Садовые фонари по-прежнему загораются за уборку. `SnowMeshClient` использует одну шкалу цвета впадин и гребней для мешей и блоков.
- В лобби `WinterStation` задаёт окраску и номер на заднем стекле по QueueIndex, разворачивает снеговика к точке появления и настраивает свет площади. `PlazaClient` рисует между горкой и ёлкой трос с лампочками. Если сдвинуть горку или ёлку, поправить концы троса. Вблизи старта камера локально скрывает перекрывающие обзор ворота GateB.
- Проверять в Play на исходной позиции, у крыльца и после смены погоды. Серверные настройки декора действуют до завершения сеанса и не требуют правок моделей в Edit.

### Параметры места в Edit

| Параметр | Значение |
|---|---|
| `LightingStyle` | Realistic |
| `ClockTime` | 17.0 |
| `Brightness` | 0.5 |
| `EnvironmentDiffuseScale` | 0.35 |
| `Ambient` | (125, 140, 180) |
| `OutdoorAmbient` | (165, 180, 225) |
| `ColorShift_Top` | (150, 170, 230) |
| Atmosphere | Density 0.22, Offset 0.15, Haze 1.4, Glare 0, Color (150, 170, 220), Decay (95, 110, 165) |
| Эффекты | Bloom 0.4 / порог 1.3, SunRays 0, `WinterColor` Saturation 0.12 |

- В House Map и Lobby используется одно небо `Lighting.WinterSky` из `blender/alpine_sky.py`. Луна входит в панораму. Её направление и рисунок взяты из `blender/skybox.py`. Значения `CelestialBodiesShown = false`, `StarCount = 0`. Прежнее небо каждой карты хранится в `ServerStorage._BeforeAlpineSky`. Для отката перенести из него шесть значений Skybox в существующий WinterSky.
- Для сборки в Blender 5.3.1 выполнить `blender --background --factory-startup --python blender/alpine_sky.py -- <папка> 1024`. Генератор проверяет 12 стыков. Грань +X идёт в `SkyboxLf`, −X в `SkyboxRt`.

| Свойство | Файл | Roblox Image ID |
|---|---|---|
| `SkyboxFt` | `alpine_ft.png` | 103041591804958 |
| `SkyboxLf` | `alpine_rt.png` | 125315975718566 |
| `SkyboxBk` | `alpine_bk.png` | 84492284924533 |
| `SkyboxRt` | `alpine_lf.png` | 71204674398588 |
| `SkyboxUp` | `alpine_up.png` | 118386715080198 |
| `SkyboxDn` | `alpine_dn.png` | 105183914972107 |

- При `ClockTime` около 18 и позже Roblox затемняет небо и окрашивает его в коричневый, поэтому вечер сделан иначе: время 17.0, слабое солнце и синий свет окружения.
- Окна и фонари — Neon (165, 98, 50). Светлее цвет уходит в плоский жёлтый.
- Шесть PNG и два GLB загружены через `open_cloud_invoke` с локальными файлами. В Studio для этого проекта сработал доступ к родительской папке в Assistant Settings → MCP Permissions → Local file access, хотя `get_permissions` возвращал пустой список upload_directories. Для повторной установки использовать существующие ID.
- `[не проверено]` `LightingStyle` меняется только вручную в Properties, не скриптом и не через MCP.

## Модели из Blender

### Мастерская и праздничная площадь

В открытых сценах House Map и Lobby на 26 декабря 2026 года установлены четыре новых набора. Игру и новые версии пакетов не публиковали. Обе карты используют одного и того же снеговика.

| Исходник в `blender/` | Roblox Model ID | Меши | Треугольники | Габариты в studs | Место в игре |
| --- | --- | ---: | ---: | --- | --- |
| `festival_workshop.py` | `80920324194926` | 17 | 12 048 | 16,84 × 12,23 × 13,88 | House, `Workspace.ToolShop.Structure.AlpineWorkshop` |
| `festival_snowman.py` | `102254115640440` | 17 | 12 716 | 8,70 × 11,38 × 5,10 | Обе карты, `Blockout.Decor.Snowman` |
| `festival_tree.py` | `89788917030438` | 13 | 17 624 | 25,75 × 43,38 × 25,71 | Lobby, `Blockout.World.BigTree` |
| `festival_depot.py` | `122307153050354` | 19 | 13 132 | 41,79 × 11,62 × 28,34 | Lobby, набор отделки для `QueuePads.QueueN.Truck.Depot` и двух `World.*Kiosk.Fair` |

- Четыре загрузки прошли с первого раза, импорт отдельных изображений не потребовался. Оригиналы с `PackageLink` находятся в `ServerStorage.FestivalKits`. В сцене стоят копии отдельных мешей. Импорт вернул серый цвет и поворот на 180° по Y. При расстановке восстановлены материалы и цвета sRGB по JSON каждого набора, оси приведены к игровым. Масштаб 1:1. Все новые видимые детали закреплены, коллизии и обработка касаний и запросов отключены. Обновление исходного пакета само по себе не пересобирает сцену.
- Для восстановления понадобятся чистая карта до изменений и пакеты из таблицы. Скрипты сборки по местам лежат в локальном обзоре проекта `review/festival/recovery/`. Rojo декор не переносит. Старые снеговики и исходные меши ёлки находятся в `ServerStorage._BeforeFestival`. Изменённые свойства существующих деталей помечены атрибутами `BeforeFestival*`.
- У мастерской сохранены исходные коллизии под невидимыми стенами и скатами, ширина входа 7, высота 6. Стойка `Structure.Sign` вынесена в (−19.5, 9.15, −40.3). Печать на грани +Z обновляет `ToolShopClient`. Имена полок и `PromptAnchor` используются в навигации. Витрина `Pass_BigBackpack` приподнята на 0,83 над прежней подставкой, ящик коллизии и точка взаимодействия остались на месте.
- В Lobby `WinterStation` поворачивает снеговика к старту по деталям `Head` и `Nose`. Все 17 мешей должны оставаться прямыми детьми `Snowman`. У центральной ели сохранены каменный диск, две исходные коллизии и оба источника света. Для саней и звезды используется поворот −70° от локального +Z. У пяти машин сохранены `Pad`, табло, маячки и точки выпуска дыма. Встраиваемые детали кузова не закрывают номер на стекле. Рамки торговых рядов используют локальные координаты киоска. Вдоль трапов стоят четыре низких `DockLantern`, собранные из `World.GardenLamps.GardenLamp`. Старые высокие фонари хранятся в `ServerStorage._BeforeFestival.HighLights`.

### Альпийская долина в House Map и Lobby

Пакет 2026-12-26 установлен в открытых местах Studio. Игра и отредактированные версии пакетов не опубликованы. Rojo переносит код. Геометрию меняют в самих местах.

| Источник в `blender/` | ID модели | Меши | Треугольники | Размер в studs | Размещение |
| --- | --- | ---: | ---: | --- | --- |
| `chalet_detail.py` | `110345426374737` | 12 | 15 736 | 80,59 × 35,95 × 41,68 | House, `Workspace.Blockout.HouseModel.ChaletDetails` |
| `valley_nature.py` | `107895758551723` | 21 | 12 630 | 63,11 × 24,24 × 12,71 | Обе карты, шаблоны `ServerStorage.ValleyKits.Nature` |
| `valley_fences.py` | `88091793935120` | 21 | 2 926 | 34,38 × 6,65 × 2,87 | Обе карты, шаблоны `ServerStorage.ValleyKits.Fences` |
| `alpine_town.py`, режим `lite` | `123181717725896` | 22 | 18 500 | 4020 × 276,49 × 2680 | Обе карты, `Workspace.Blockout.Town` |

- Размеры наборов даны для всех шаблонов вместе. В мире стоят копии отдельных MeshPart. В House установлен 41 фонарь, включая 10 с игровым светом и 31 на столбах. В Lobby стоят 4 садовых и 11 на столбах. На обеих картах обновлены кусты, поленницы, ограды, ворота и фасады соседей. В House заменён почтовый ящик.
- Для восстановления используются эти четыре ID. Из шести запросов на создание модели два экспорта города по 77 625 треугольников завершились технической ошибкой без ID. В игре используется облегчённый GLB. Отдельных ID изображений импортер не создал.
- В локальных копиях сохранён `PackageLink`. Все меши пришли серыми. Цвета sRGB и материалы восстановлены по JSON рядом с GLB. При сборке исходный разворот по Y компенсирован на 180°. Для `Town` позиции и размеры из `alpine_town_lite.json` умножаются на 8 относительно мирового нуля. Центр габаритов находится в точке X = 0, Y ≈ 124,1, Z = −20. Геометрия декоративная, закреплена, `CanCollide`, `CanTouch` и `CanQuery` выключены.
- В предупреждении Studio о редактировании пакета кнопка **OK** сохраняет изменения в текущей копии. AutoUpdate приостановлен. **Revert Changes** или замена свежей копией из каталога сбросит локальную настройку. Для раздачи исправлений через PackageLink нужна отдельная публикация версий пакетов.
- `ServerStorage._BeforeValley` содержит прежний Town и папки со старым декором. В каждой такой папке `Source` указывает на исходный контейнер. На перекрашенных деталях записан `BeforeValleyColor`, на садовых лампах сохранены `BeforeValleyCF` и `BeforeValleySize`. Коллизии, зоны и световые метки оставлены на своих объектах.
- `DrivewayExit` ищет ровно один `Trim` в каждой секции `Picket`. Так называется кедровая деталь. Все остальные элементы подвижной секции должны оставаться внутри неё. В Play с TestSave проверены открытие ворот после трёх стартовых зон и отдельный вызов выезда через `DrivewayExit`. Панель сдвинулась на 9,1 stud, ширина проёма составила 9,90 stud. Смена света проверена на шести фонарях Yard. Полный маршрут лопатой в этом прогоне не проходили.

### Ранние модели и импорт FBX

Blender 5.2 из Steam: `C:\Program Files (x86)\Steam\steamapps\common\Blender\blender.exe`. 1 единица = 1 stud, начало координат — центр на уровне земли, каждый материал — отдельный меш.

- **Основной путь** — собирать в открытом Blender, чтобы Олег видел процесс, не сбрасывая его сцену и не сохраняя поверх его файла. С 2026-11-04 у треда есть инструменты Blender MCP (`mcp__Blender__*`), ими сделаны комья лопаты. Раньше (2026-10-31) их не было, и с аддоном на порту 9876 соединялись напрямую, как записано в памяти проекта.
- **Запасной путь** — скрипт в `blender/`:
  `blender --background --python blender/<имя>.py -- blender render`
  Собирает модель, экспортирует FBX и рендерит превью. Первый аргумент — папка вывода, `render` необязателен.
- **Рендер только на видеокарте** (OptiX). В логе должна быть строка `Render device:`. В открытом Blender устройство надо задать явно.
- `blender/modellib.py` — общие детали и экспорт (`backpack_shop.py`, `house.py`, `world_kit.py`, `town.py`). `snowmelter.py` пока со своей копией.
- **Вывернутые грани:** Cycles рисует грань с обеих сторон, Roblox только снаружи, поэтому на рендере такой брак не виден. `finish()` проверяет грани при каждой сборке: в логе должно быть `NORMALS OK`. Готовую модель смотреть в Play со всех сторон, а не только спереди.
- `blender/world_kit.py` собирает набор предметов в один FBX, каждый со своим смещением; `world_kit.json` — центры мешей и смещения для сборки в Studio.
- `blender/lobby.py` так же собирает предметы лобби: грузовик, ёлку, киоски, беседку, горку, площадь.
- Меш не может быть больше 2048 studs, поэтому `town.py` делит дальний план на сектора и печатает `too big`, если какой-то сектор вышел за предел.
- **Импорт FBX** делает Олег: File → Import 3D с настройками по умолчанию, через MCP нельзя. `[не проверено]` Лицевая сторона (−Y в Blender) оказывается на −Z игры, поэтому фасад к двору (+Z) — поворот на 180° вокруг Y.
- Дальше через MCP: `PivotTo`, цвет и материал по таблице `MATERIALS` из скрипта, Anchored, коллизия мешей выключена, вместо неё простые невидимые Parts.
- Старая версия объекта остаётся копией в ServerStorage (`_Old<Имя>`).
- 2026-11-09 (Daily): `Blockout.World.Gazebo.Floor.DailySpot` (Attachment at 51, 2.4, −1, under the records board) holds `ProximityPrompt` `DailyPrompt` (tags `Localized` and `DailyPrompt`, `LocaleAction` = `Lobby.World.DailyPrompt`, `LocaleObject` = `Lobby.World.Daily`, distance 10) and an empty `BillboardGui` `DailyMarker` (tag `DailyMarker`, 2.6 studs): `LobbyHudClient` draws the Gift icon in it and rocks it while a reward is ready, and opens the daily window from the prompt. The gazebo sign reads "Records & Rewards" again. Saved by publishing the place.
- 2026-11-09 (Crystal stats): the `LeftStalls.UpgradeStall` sign is on again (`BillboardGui.Enabled = true`, text `Lobby.World.Upgrades`), and the stall got `StatsPromptAttachment` (9 studs below the anchor, like the Shop stall) with `ProximityPrompt` `StatsPrompt` (tags `Localized` and `StatsPrompt`, `LocaleAction` = `Lobby.World.UpgradesPrompt`, `LocaleObject` = `Lobby.World.Upgrades`, distance and key copied from `ShopPrompt`): `LobbyHudClient` opens the permanent upgrades window from it. Saved by publishing the place.
