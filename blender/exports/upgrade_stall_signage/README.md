# House Map · Ценник лавки и ярлык Big Backpack

[Исходники и сборка](../../../docs/art.md) · [Размещение в Studio](../../../docs/studio-world.md)

[Генератор](../../upgrade_stall_signage.py), [исходник](../../upgrade_stall_signage_v1.blend), [FBX](upgrade_stall_signage_v1.fbx) и [ведомость](upgrade_stall_signage_v1.json) описывают две модели, 8 мешей, 4 064 треугольника. В [RBXM](UpgradeStallSigns_Playable.rbxm) лежат только модели знаков. Цены, прирост вместимости и состояние владения отображаются клиентом при игре.

| Модель | Родитель в Studio | Поверхность |
| --- | --- | --- |
| `CounterPlaque` | `SnowYard.UpgradeShop` | `Counter_CreamEnamel` |
| `ProductTag` | `ServerStorage._BeforeCrewYard.PassShowcase.Pass_BigBackpack` (архив) | `Tag_CreamEnamel` |

Сверить [положение и материалы](studio-playable-2026-11-15.json) с геометрией текущей лавки. Фасадная эмаль 3,92 × 0,78 stud крепится между металлическими поясами. Эмаль ярлыка 0,92 × 0,76 stud наклонена на 5° у пряжки. Модели закреплены, физические контакты и запросы отключены. Исходный импорт есть в `ServerStorage._UpgradeSignsOriginalImport`.

При восстановлении лавки оставь якорь `UpgradeShop`, `CounterPlaque` и `UpgradePrompt` с тегами `PricePrompt` и `Localized`. [UpgradeStallSigns](../../../src/house/replicated/SnowGame/UpgradeStallSigns.luau) привязывает персональную печать к эмали прилавка. Ярлык пропуска хранится в архиве. [Кадры от 15 ноября](../../renders/upgrade_stall_signage/README.md) иллюстрируют монтаж. Действующее значение следующего улучшения определяется по [таблице рюкзака](../../../src/house/replicated/SnowGame/Config.luau).
