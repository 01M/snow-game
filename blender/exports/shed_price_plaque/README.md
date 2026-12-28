# House Map · Ценники инструментов

[Исходники и сборка](../../../docs/art.md) · [Размещение в Studio](../../../docs/studio-world.md)

[Сборка для трёх полок](ShedPricePlaques_AllShelves.rbxm) содержит 15 мешей. [Замеры и камеры](all-shelves-2026-11-15.json) сохранены при установке. Модель на каждой полке до сих пор называется `ShedPricePlaque_ArtPrototype`.

## Из чего собран ценник

[Создание сцены](../../shed_price_plaque.py) и [экспорт](../../shed_price_plaque_export.py) относятся к одной сцене Blender. Перед повторной сборкой проверить локальный корень и пути к образцам в обоих файлах. Экспорт защищает существующие результаты от перезаписи.

- [Редактируемая сцена](../../shed_price_plaque_v1.blend) содержит девять исходных деталей. [FBX](shed_price_plaque_v1.fbx) группирует их в пять мешей по материалам. [Параметры геометрии](shed_price_plaque_v1.json) дают 1 984 треугольника на полку. Поле `status` зафиксировано до импорта.
- Одна единица Blender равна одному stud, вверх направлена ось Z, фасад обращён к −Y. Плоскость эмали проходит через Y = −0,125. Основа 3,04 × 1,14 × 0,18 stud рассчитана на доску 4,2 × 0,3 × 1,4 stud. [Вид спереди](../../renders/shed_price_plaque/viewport-front.png) и [клипсы сзади](../../renders/shed_price_plaque/viewport-mounting.png) показывают форму без игровой печати.
- Образец букв в `PRINT_PREVIEW_NOT_EXPORT` исключён из FBX. [Ракурс игрока](../../renders/shed_price_plaque/gameplay-angle.png) и [детали](../../renders/shed_price_plaque/detail-angle.png) получены в Blender.

## Монтаж на полках

1. Сверить содержимое `Workspace.ToolShop.Shelves` с тремя папками RBXM. В `Shelf_Shovel`, `Shelf_Blower` и `Shelf_Vacuum` должна быть одна модель ценника. При восстановлении перенести только соответствующую модель, сохранив доску, инструмент и `PromptAnchor`.
2. Проверить ориентацию. Фасад смотрит в +Z. Ориентир для исходной доски — `Board.CFrame * CFrame.new(0, -0.9, Board.Size.Z / 2 + 0.09) * CFrame.Angles(0, math.pi, 0)`. Клипсы прилегают к верхней и нижней сторонам. Меши закреплены, `CanCollide`, `CanTouch` и `CanQuery` выключены.
3. [ToolShopClient](../../../src/house/client/ToolShopClient.client.luau) привязывает цену к `PromptAnchor.BuyPrompt`. На якоре нужен атрибут `ShopToolId`, на промпте — теги `Localized` и `PricePrompt`, ключи перевода и смещение `UIOffset = (0, -44)`. [ShedPricePlaque](../../../src/house/replicated/SnowGame/ShedPricePlaque.luau) создаёт у якоря `Print` размером 530 × 150. [WorldUi](../../../src/house/replicated/SnowGame/WorldUi.luau) привязывает его к `Plaque_CreamEnamel` при каждой подгрузке детали.
4. Проверить видимость печати, три состояния и одну надпись на полку при повторной загрузке. Цены берутся из [Config](../../../src/house/replicated/SnowGame/Config.luau). Числа на старых кадрах относятся к ноябрьскому балансу.

## Архив от 15 ноября 2026

- [Монтаж одиночного образца](studio-staging-2026-11-15.json) · [Общий вид в Edit](../../renders/shed_price_plaque/studio-normal-distance.jpg) · [Крепление](../../renders/shed_price_plaque/studio-mounting-detail.jpg)
- [Одна полка](ShedPricePlaque_Playable.rbxm) · [Проверка в Play](studio-playable-2026-11-15.json) · [До покупки](../../renders/shed_price_plaque/play-normal-en.jpg) · [После покупки](../../renders/shed_price_plaque/play-close-ru-owned.jpg)
- [Первый макет](../../renders/shed_price_plaque/ui-refinement/README.md) · [Фиксированные колонки](../../renders/shed_price_plaque/fixed-grid/README.md) · [Три полки](../../renders/shed_price_plaque/all-shelves/README.md)
- [Исходный импорт](rollback/ShedPricePlaque-original-import.rbxm) и [версия до правки материалов](rollback/ShedPricePlaque-before-materials.rbxm) соответствуют резервам `ServerStorage._ShedPlaqueBeforeStaging` и `_ShedPlaqueBeforeMaterialTuning`. [Старый модуль из шести Parts](rollback/ShedPricePlaque-parts.luau.txt) сохранён для сравнения вне дерева Rojo.
