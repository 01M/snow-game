# Lobby · Вывески и архив кассет грузовиков

[Исходники и сборка](../../../docs/art.md) · [Размещение в Studio](../../../docs/studio-world.md)

В [исходной сцене](../../lobby_signage.blend) и [FBX](lobby_signage.fbx) собраны оба комплекта. [Генератор](../../lobby_signage.py) и [метаданные](lobby_signage.json) описывают 19 мешей, 6 228 треугольников. [Положение и материалы](studio-placement.json) относятся к моменту экспорта.

## Установленные вывески

[Комплект вывесок и рекордов](LobbyDirectoryRecords_Playable.rbxm) включает четыре модели `LobbySignArt`. При восстановлении сопоставить `MountPath` с родителем в `Workspace.Blockout`, сохранить мировые трансформации, теги и атрибуты.

- `LeftStalls.ShopStall`, `LeftStalls.UpgradeStall`, `RightArea.Stage` используют `LobbySignFace` и `SignText`. Сохрани `LobbyPrint` на каждой поверхности. Для перехода со старых вывесок используй [установку в Edit](../../../scripts/studio-lobby-signs.luau).
- `Records.Board` служит якорем. Сохрани `Record_Print.RecordsGui` с тегом `RecordsBoard` и восемью строками из [установки в Edit](../../../scripts/studio-lobby-extras.luau). [LobbyRecordsClient](../../../src/lobby/client/LobbyRecordsClient.client.luau) использует `Record_Print`. Для позиции доски см. `installed.seats.Records.anchorCFrame`. [До](../../renders/lobby_signage/07-records-entry-before.jpg) и [после](../../renders/lobby_signage/08-records-entry-after.jpg) сняты тестовые строки с одной камеры.

## Архив очередей

[Пять старых кассет](LobbyQueueSigns_Playable.rbxm) и [прототип Queue3](../truck_display_inset/README.md) показывают предыдущие варианты. В рабочей сцене сохрани `Sign.BoardGui.Board` с тегом `QueueBoard`, одинаковый `QueueIndex` на `Board` и `Pad`, а также `FleetPlate.Fleet.Number`. Снятые варианты хранятся в `ServerStorage._LobbySignsRollback`.

[Серия Play](../../renders/lobby_signage/) включает вид площади, лавок и беседки, а также проверку смены лимита и возврата к штатному табло.
