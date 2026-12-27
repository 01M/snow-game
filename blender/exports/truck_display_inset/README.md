# Архив · Врезное табло Queue3

[Исходники и сборка](../../../docs/art.md) · [Размещение в Studio](../../../docs/studio-world.md)

В этом опыте экран утопили на 0,139 stud за оранжевую фасцию. [Сцена](../../truck_display_inset.blend) и [генератор](../../truck_display_inset.py) дают [FBX](truck_display_inset.fbx) из трёх мешей. [Ведомость](truck_display_inset.json) содержит 2 316 треугольников.

[Снимок RBXM](Truck3Inset_Playable.rbxm) относится только к прежнему `Queue3.Sign.LobbySignArt`. [Замеры и камера](studio-placement.json) нужны для сравнения со [штатным табло](../../renders/truck_display_inset/01-original.jpg), [синей кассетой](../../renders/truck_display_inset/02-navy-cassette.jpg) и [врезным экраном](../../renders/truck_display_inset/03-inset-prototype.jpg). На всех трёх кадрах показана одна очередь со скрытым окном хозяина.

Снятый экземпляр в Studio хранится в `ServerStorage._LobbySignsRollback.RetiredTruckDisplays.Queue3_InsetPrototype`. Предыдущая кассета сохранилась в `_LobbySignsRollback.Truck3_NavyCassette_3d1a1b4`. Действующее подключение описано в [паспорте вывесок Lobby](../lobby_signage/README.md).
