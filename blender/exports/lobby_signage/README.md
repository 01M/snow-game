# Lobby · Вывески и архив кассет грузовиков

[Исходники и сборка](../../../docs/art.md) · [Размещение в Studio](../../../docs/studio-world.md)

В [исходной сцене](../../lobby_signage.blend) и [FBX](lobby_signage.fbx) собраны оба комплекта. [Генератор](../../lobby_signage.py) и [метаданные](lobby_signage.json) описывают 19 мешей, 6 228 треугольников. [Положение и материалы](studio-placement.json) относятся к моменту экспорта.

## Установленные вывески

[Комплект вывесок и рекордов](LobbyDirectoryRecords_Playable.rbxm) включает четыре модели `LobbySignArt`. При восстановлении сопоставить `MountPath` с родителем в `Workspace.Blockout`, сохранить мировые трансформации, теги и атрибуты.

- `LeftStalls.ShopStall`, `LeftStalls.UpgradeStall`, `RightArea.Stage` используют `LobbySignFace` и `SignText`. [LobbySignsClient](../../../src/lobby/client/LobbySignsClient.client.luau) создаёт локализованную печать.
- `Records.Board` служит якорем и запасной поверхностью. [LobbyRecordsClient](../../../src/lobby/client/LobbyRecordsClient.client.luau) использует `Record_Print`. Для позиции доски см. `installed.seats.Records.anchorCFrame`. [До](../../renders/lobby_signage/07-records-entry-before.jpg) и [после](../../renders/lobby_signage/08-records-entry-after.jpg) сняты тестовые строки с одной камеры.

## Архив очередей

[Пять старых кассет](LobbyQueueSigns_Playable.rbxm) и [прототип Queue3](../truck_display_inset/README.md) показывают предыдущие варианты. В рабочей сцене очередь выводят `Sign.BoardGui` и `Pad.PadGui`. Сохранить оба узла при замене кабины. Снятые варианты хранятся в `ServerStorage._LobbySignsRollback`.

[Серия Play](../../renders/lobby_signage/) включает вид площади, лавок и беседки, а также проверку смены лимита и возврата к штатному табло.
