# House Map · Подставки Auto Sell и VIP

[Исходники и сборка](../../../docs/art.md) · [Размещение в Studio](../../../docs/studio-world.md)

[Генератор](../../house_pass_displays.py) читает [snowmelter.blend](../../snowmelter.blend) для образца мини-плавилки. [Исходник](../../house_pass_displays.blend), [FBX](house_pass_displays.fbx) и [ведомость двенадцати мешей](house_pass_displays.json) составляют комплект с 3 732 треугольниками.

[Снимок оснований RBXM](HousePassDisplays_Playable.rbxm) содержит две модели старых витрин. В House их хранит `ServerStorage._BeforeCrewYard.PassShowcase`. В текущей игре пропуска продаются через [магазин](../../../src/shared/replicated/Shop/). У витрин больше нет клиентской логики.

| Родитель | Модель и поверхность |
| --- | --- |
| `Pass_AutoSell.PassAnchor` | `AutoSellDock.Auto_PrintFace` |
| `Pass_VIP.PassAnchor` | `VipCrownPlinth.Vip_PrintFace` |

[Координаты до и после установки](studio-placement.json) учитывают подъём подложки мини-плавилки на 0,76 stud и короны с подушкой на 0,84 stud. Применять смещение второй раз нельзя. При восстановлении сохранить места промптов. Исходные опоры и импорт находятся в `ServerStorage._HousePassDisplayRollback`.

[Исторические кадры Play](../../renders/house_pass_displays/) показывают имена, владение и цены того сеанса. Цену при загрузке определяет Marketplace.
