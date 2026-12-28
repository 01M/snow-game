# House Map · Встроенный стенд ×2 Cash

[Исходники и сборка](../../../docs/art.md) · [Размещение в Studio](../../../docs/studio-world.md)

[Генератор x2_cash_stand_refined.py](../../x2_cash_stand_refined.py) читает [предыдущую сцену](../../x2_cash_stand_v2.blend) и строит [x2_cash_stand_integrated.blend](../../x2_cash_stand_integrated.blend). В [FBX](x2_cash_stand_integrated.fbx) вошли цоколь, литой корпус, держатель и утопленная линза. Образцы монет остались в Blender. [Ведомость](x2_cash_stand_integrated.json) содержит 13 мешей и 7 768 треугольников.

## Сопоставление со сценой

- [Снимок RBXM](CashStandIntegrated_Playable.rbxm) соответствует модели `CashStandV2` на якоре `Pass_X2Cash.PassAnchor` в архиве `ServerStorage._BeforeCrewYard.PassShowcase`. Эту версию отличают `BadgeHousing`, `CoinCradle` и `CradleLip`.
- На витрине надписи и сигнал владения выводились через `Cash_ProductFace`, `Cash_IndicatorFace` и `Cash_StatusLens`. Теперь пропуск продаётся в [магазине](../../../src/shared/replicated/Shop/). Возврат одной модели не восстановит старый сценарий покупки.
- Сохранить монеты. Для большого `BigCoin` взять `coinAfter` из [установочных данных](studio-placement.json). Монета отклонена на 4°. При установке зазор до стопки составлял около 0,056 stud, от края держателя до настила — 0,032 stud.
- Для сравнения с [вариантом из десяти мешей](../x2_cash_stand_v2/README.md) нужны резервная модель `CashStandV2_a37c7db` и соответствующее ей положение `coinBefore`.

[Вид в Blender](../../renders/x2_cash_stand_integrated/01-blender-construction.png) · [Крупный план](../../renders/x2_cash_stand_integrated/02-roblox-close.jpg) · [Общий план](../../renders/x2_cash_stand_integrated/03-roblox-scene.jpg)
