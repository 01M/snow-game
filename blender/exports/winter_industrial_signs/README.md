# House Map · Шильд плавилки и первый стенд ×2 Cash

[Исходники и сборка](../../../docs/art.md) · [Размещение в Studio](../../../docs/studio-world.md)

[Исходник](../../winter_industrial_signs_v1.blend), [генератор](../../winter_industrial_signs.py), [FBX](winter_industrial_signs_v1.fbx) и [состав](winter_industrial_signs_v1.json) описывают девять мешей и 3 980 треугольников. [Снимок RBXM](WinterIndustrialSigns_Playable.rbxm) объединяет две разные модели. Они устанавливаются раздельно.

## Шильд передней плавилки

`Workspace.SnowYard.Snowmelter.SellZone.IndustrialNameplate` содержит `Melter_Enamel`, `Melter_Brass`, `Melter_Iron` и `Melter_Steel`. При замене эмали перенести `Melter_Enamel.MelterNameplatePrint` с подписями `Title` и `Instruction` и тегами `Localized`. [Миграция House](../../../scripts/studio-house-signs.luau) создаёт эту печать в Edit. Для всей модели `Snowmelter` используется `ModelStreamingMode.Atomic`. [SellPointerClient](../../../src/house/client/SellPointerClient.client.luau) управляет навигацией отдельно.

## Архив стенда

`IndustrialCashDisplay` поднимал монеты на стальной постамент. Для воспроизведения старой установки в копии взять исходные объекты из `ServerStorage._WinterIndustrialRollback` и сверить `coinAndPromptTranslation` с [замерами](studio-placement.json). Смещение (0,65, 1,39, 0) относилось к первому стенду. У [следующей модели ×2 Cash](../x2_cash_stand_integrated/README.md) собственные трансформации.

[Кадры Play](../../renders/winter_industrial_signs/) документируют раннюю версию стенда и положение шильда относительно трубы и манометра.
