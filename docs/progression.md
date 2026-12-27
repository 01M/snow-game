# Progression, purchases and saves

Cash buys equipment for the current match. Crystals buy permanent upgrades in the Lobby. Career XP is calculated from play history. A player's Cash balance, Crystal balance and XP can therefore move independently.

See [game systems](systems.md) for controls, route objectives and presentation, [Studio world](studio-world.md) for map objects, and the [development guide](../CLAUDE.md) for isolated testing and release order.

## Match economy

[Config](../src/house/replicated/SnowGame/Config.luau) sets prices, upgrade limits and backpack levels. A fresh House match starts with the Hand, 0 Cash and an empty level 0 backpack. A same-server [rejoin](#rejoins-and-exits) can restore a running match.

| Tool | Purchase | Cash per upgrade level, in config order | Total for upgrades alone |
| --- | ---: | --- | ---: |
| Hand | 0 | Hold 6 · Dexterity 4/6/9 · Grasp 6/9/13 | 53 |
| Shovel | 68 | Strength 10/15/22 · Handle 12/18/27 · Blade 10/15/22 | 151 |
| Snow Pusher (`Blower`) | 125 | Turbo 16/24/36 · Nozzle 18/27/40 · Spread 16/24/36 | 237 |
| Snowblower (`Vacuum`) | 600 | Power 24/55/120 · Reach 28/65/140 · Width 24/55/120 | 631 |

`getToolUpgradePrice` returns no price at the cap. It checks for a fixed price, then an explicit price list, otherwise uses `floor(BasePrice × 1.5^currentLevel)`. Tool effects scale from base values. Strong Arms multiplies the upgraded speed.

| Backpack level | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Base capacity | 30 | 45 | 60 | 75 | 90 | 110 | 135 | 165 | 200 |
| Cash to reach this level from the previous one | 0 | 20 | 30 | 45 | 67 | 101 | 150 | 210 | 290 |
| Cumulative Cash | 0 | 20 | 50 | 95 | 162 | 263 | 413 | 623 | 913 |

Capacity equals `(base + Deep Pockets bonus) × Big Backpack multiplier`. A fully upgraded bag with both bonuses holds 450 portions. [ToolServer](../src/house/server/SnowGame/ToolServer.luau) shares a 0.3 s cooldown between buying tools and upgrading them. [UpgradeShopServer](../src/house/server/SnowGame/UpgradeShopServer.server.luau) has its own 0.3 s cooldown for the backpack. Each server handler computes the next price from current state and debits Cash only if affordable.

### Cash payouts

[Shop.cashMultiplier](../src/shared/replicated/Shop/init.luau) multiplies each active factor. X2 Cash gives ×2, VIP ×1.1, personal Boost ×2, Tip Jar up to ×1.5 and Blizzard ×2. All five together give ×13.2.

| Source | Calculation and ownership |
| --- | --- |
| [Melters and AutoSell](../src/house/server/SnowGame/MelterServer.server.luau) | The full contents sell for `floor(portions × multiplier + 0.5)`. Both stations and the pass share a one-second cooldown. AutoSell works anywhere at or above capacity. |
| [Manholes](../src/house/server/SnowGame/PileServer.luau) | The current pile owner receives 85% of the portions times the multiplier. Whole Cash and sold portions are counted separately. Each remainder carries into the next melt for that player until disconnect. |
| [Final sale](../src/house/server/SnowGame/MatchServer.server.luau) | At match finish, loaded players sell remaining cargo at the melter rate. This sets `MatchEndSold` and increases career sales separately from `SnowSold`. |
| [Finds](../src/house/server/SnowGame/FindServer.luau) | Gold pays 75 Cash with normal rounding and multipliers. A paid duplicate gives a flat 10 Cash. Ice adds three portions to cargo, even over capacity. |
| [Onboarding](../src/house/server/SnowGame/OnboardingServer.server.luau) | Seven steps pay 2, 1, 2, 8, 6, 10 and 25 Cash respectively. Only the completed step count persists across matches. |

`MatchCashEarned` totals sales and find payouts. Task rewards and purchased Cash packs increase the spendable balance and their own counters. Spending leaves the earnings total intact.

## Crystals and career

[BlowServer](../src/house/server/SnowGame/BlowServer.server.luau) checks [ZoneWork](../src/house/server/SnowGame/ZoneWork.luau) for each player present at payout. Work includes original cuts and the share of other players' snow that the player takes from a pile or melts at a manhole. Merged piles retain contributions by original zone and cutter. Handling one's own snow twice gives no extra work. Ice adds cargo and advances `SnowCollected` for the first task. It gives no `SnowCut` or stage work credit.

| Trigger | Base Crystals | Eligibility |
| --- | ---: | --- |
| Stage completed | 3 per zone | At least 20 portions across that stage, or positive work covering a whole zone smaller than 20 portions within the 0.5 portion tolerance. |
| Match completed | 15 | At least 20 portions across the entire match. The same condition adds a career finish. |
| First collection entry | 5 / 10 / 25 | Common or Gnome / Uncommon / Rare. First discovery of each ID persists. |
| Completed collection | 50 | Awarded with the final new entry, currently the ninth. |
| Golden snowflake | 3 | Paid with the Cash reward to the player who uncovers it or receives it during zone cleanup. |

Yard, Veranda and Shed pay **9 together when all three finish**, even if the Driveway gate opened early. The remaining three stages each pay 3. A player eligible for every stage and the finish earns 33 base Crystals before finds. A small-zone exception alone does not waive the match-wide requirement.

[Finds](../src/house/replicated/SnowGame/Finds.luau) sets rarity rewards and spawn parameters. Each buried lost object reserves one pickup per eligible user and one duplicate payment across the team. Another player missing that item may still claim it. The hidden Gnome tracks pickups separately per connected player.

[PlayerData.addCrystals](../src/house/server/SnowGame/PlayerData.luau) applies Crystal Sense to each positive whole base award, adds `CrystalCarry`, floors with a small rounding tolerance and retains the remainder for this match. The whole amount immediately increases `Crystals`, `MatchCrystals` and the pending save increment. Daily rewards use a separate Lobby transaction.

[Career](../src/shared/replicated/Career.luau) derives XP and level from saved counters and distinct recognized collection entries.

```text
XP = Cut + Assisted + 300 × Finishes + 150 × Tasks + 50 × Finds
Level = 1 + floor(sqrt(XP / 200))
```

Sales count toward career goals and badges. Completing a daily job increments `Tasks` once for that UTC day, including when the alternative objective wins. The login calendar below has its own clock origin and rewards.

## Daily rewards and permanent stats

The [daily calendar](../src/shared/replicated/Daily.luau) starts on the **first successful claim**. The personal day is the current UTC day index minus `Daily.First` plus one. Days 1, 8, 15 and every seventh day thereafter pay 100 Crystals. Other days pay 25. Missed days stay unclaimed and the calendar continues. Each claim trims `Claimed` to a 14-day window and increments the lifetime claim count `Total`.

[DailyServer](../src/lobby/server/DailyServer.server.luau) handles `ClaimDaily()` with one request in flight per player and a one-second cooldown. It checks the stored claim list and updates the balance and calendar together. It returns `Ok` with day and reward, `Already`, `NotYet`, `Busy` or `Unavailable`. The replicated `DailyDay` and `DailyReady` refresh at UTC midnight.

[Crystals](../src/shared/replicated/Crystals.luau) defines five permanent stats, each capped at five levels.

| Stat | Effect per level | At level 5 | Crystal prices |
| --- | --- | --- | --- |
| Deep Pockets | +5 portions | +25 before the pass | 10 / 25 / 45 / 70 / 100 |
| Snow Boots | +1 walk speed | 21 from base 16 | 10 / 25 / 45 / 70 / 100 |
| Strong Arms | +5% cutting and pile pickup speed | ×1.25 | 10 / 25 / 45 / 70 / 100 |
| Tip Jar | +10% on multiplier-eligible Cash | ×1.5 | 20 / 45 / 75 / 110 / 150 |
| Crystal Sense | +10% on match Crystals | ×1.5 | 20 / 45 / 75 / 110 / 150 |

[StatServer](../src/lobby/server/StatServer.server.luau) handles `BuyStat(id, expectedLevel)` with a 0.5 s cooldown. The argument is the **target** level. The stored level must equal the target minus one. The debit and level increment share one write. Results include `Ok` with level and price, `AlreadyOwned` for a stale target, `Max`, `NotEnough`, `Busy` and `Unavailable`. Both places expose cleaned levels as `Stat_<Id>`.

## Robux purchases

The [catalog](../src/shared/replicated/Shop/init.luau) maps IDs to effects. An ID of zero is disabled. [Shop.Gui](../src/shared/replicated/Shop/Gui.luau) fetches current prices through `GetProductInfoAsync`. Closing the prompt starts a delivery check against replicated effects. After 15 seconds the UI can show a delayed purchase and allow other purchases. Only server receipt handlers acknowledge developer products.

| Item | Scope | Effect |
| --- | --- | --- |
| X2 Cash, Big Backpack, AutoSell, VIP | Pass ownership checked in both places | The servers set `Pass_<Key>` on ownership confirmation or successful pass purchase. Big Backpack doubles capacity. VIP adds a chat tag and the Cash multiplier. |
| CashS, CashM, CashL | Match only | 300, 1,100 or 3,600 Cash at face value. |
| Boost | Both places | Adds 15 minutes to the later of the current Unix time and saved `BoostUntil`. |
| Blizzard | Match only | Adds 10 minutes to the later of server time and `workspace.BlizzardUntil`. It affects the group in that server. |

- [Lobby ShopServer](../src/lobby/server/ShopServer.server.luau) defers all match-only products. It checks the saved receipt list before the session lock. A previously recorded Boost can be acknowledged immediately. A new Boost requires an available save and records the expiry and receipt atomically.
- [House ShopServer](../src/house/server/SnowGame/ShopServer.server.luau) requires a loaded player and leaderstats. It defers match-only products after the match ends. `grantReceipt` serializes with saves, applies a new effect in memory, remembers the receipt and waits for a successful save before acknowledging it.
- Both places retain the **last 50** purchase IDs. Unknown products, absent players and unconfirmed grants return `NotProcessedYet`. The receipt history bounds duplicate protection. A server loss can erase match-only Cash or Blizzard even when the receipt was saved.

## Saves and locks

[SaveStore](../src/shared/server/SaveStore.luau) selects the player key and the separate leaderboard store. Use the [save testing guide](../CLAUDE.md#saves-and-testsave) for Studio isolation. [LobbyCashServer](../src/lobby/server/LobbyCashServer.server.luau) reads the profile with `GetAsync` and publishes balance, boost, calendar, collection, career and stat attributes. This read takes no lock.

| Stored field | Writer and rule |
| --- | --- |
| `SchemaVersion` | [SaveSchema](../src/shared/server/SaveSchema.luau) runs inside profile updates. |
| `Session`, `MatchSaveId` | House owns the session and marks its most recently committed snapshot. |
| `OnboardingStep`, `Collection`, `Career` | House snapshots completed steps, valid item IDs and career counters. |
| `Crystals` | House adds its pending increment. Lobby applies daily credits and stat debits. |
| `Daily`, `Stats` | Lobby owns these fields. House leaves them intact. |
| `Purchases`, `BoostUntil` | House saves these with its snapshot. Lobby can grant Boost directly. |

Schema **6** accepts unversioned profiles starting at step 0. Step 1 preserves legacy data, step 2 normalizes Crystals and daily state, step 3 initializes stats, step 4 permits the optional write ID, step 5 initializes career and step 6 adds `Assisted` and `DayAlt`. Older Cash, equipment and upgrade fields can remain in the table. Fresh matches ignore them. A newer version blocks writes and House rejects the load with `SaveTooNew`. A failed migration produces `LoadFailed`.

### House write sequence

1. [PlayerData](../src/house/server/SnowGame/PlayerData.luau) serializes loads per user. An earlier local session must leave and finish its final write before a new local session can load. Each load creates a unique lock ID, even on the same server.
2. A session younger than 120 seconds blocks new Lobby writes and the first five House load attempts. House waits three seconds between attempts. **Attempt six can take over a fresh remote lock.** A writer that lost ownership cannot commit new changes under that lock.
3. [LeaderstatsServer](../src/house/server/SnowGame/LeaderstatsServer.server.luau) requests autosaves every 60 seconds. Checkpoints follow new collections, gold Crystal rewards, eligible stage or finish payouts and completed career jobs. Saves and receipts share a per-player queue.
4. A fixed snapshot includes the pending Crystal increment and a new operation ID. `UpdateAsync` adds the increment to the stored balance. If the reply is lost, the same ID confirms the earlier write before checking lock ownership. Later earnings wait for the next snapshot. Only the latest operation ID is retained.
5. Ordinary writes allow three attempts on errors, final writes six. A rejected lock or incompatible schema stops the write. Closing blocks new persistent grants. Concurrent final requests share the attempt. A confirmed final write releases the lock in the same update.

Studio API access errors containing `403` can produce a zero-balance preview. In House that fallback creates no loaded save session. Do not infer persistence from a visible HUD.

## Rejoins and exits

[MatchCache](../src/house/server/SnowGame/MatchCache.luau) stores Cash, cargo including over-capacity ice, equipment, upgrades and selected match attributes by user ID on disconnect. Returning to the **same running server** consumes that entry before leaderstats appear. The cache includes Crystal, assistance and weather carry. Local cut fractions and manhole remainders disappear on disconnect. Match finish and shutdown close the cache.

[MatchServer](../src/house/server/SnowGame/MatchServer.server.luau) requires a confirmed final write before transferring a player. `MatchSaveStatus` moves from `Saving` to `Saved` or `Failed`. Players with confirmed saves can leave together. A failed player stays in House and can send `retry` for the same destination, including the same reserved replay server. Pending saves and destinations live in memory. Shutdown retries loaded sessions, including disconnected ones, with a 25-second wait budget.

Transfers from House allow three attempts two seconds apart. A retryable initialization failure allows up to three further retries per player, after 15 seconds for `Flooded` or two seconds for `Failure`. A failed replay falls back to Lobby. A failed Lobby transfer can end in `Kick.TeleportFailed` after saving. See [Lobby departure](systems.md#lobby-and-departure) for the initial trip.

At match finish House separately submits a positive personal best for whole portions cut (`SnowCut`) to `TopMatch_v1` or `TopMatch_Studio`, keyed by the user ID string. TestSave skips submission. [LobbyRecordsServer](../src/lobby/server/LobbyRecordsServer.server.luau) reads the highest eight every 60 seconds and publishes rows with resolved names in `Lobby.TopPlayers`.

## Analytics

[Analytics](../src/shared/server/Analytics.luau) prints to Output in Studio and calls AnalyticsService in published servers. The onboarding funnel records each step once per player instance. [LobbyServer](../src/lobby/server/LobbyServer.server.luau) reports steps 1–3. [AnalyticsHooks](../src/house/server/SnowGame/AnalyticsHooks.server.luau) reports steps 4–9 and classifies Cash deltas using equipment and income counters.

- Cash sources include `CashPack`, `Manhole`, `TaskReward`, `Find`, `MatchEndSale` and the default `SnowMelter`. Sinks identify the tool, tool upgrade or backpack. Update the classifier when adding a source or purchase.
- Crystal events use the match award reason, `DailyBase`, `DailyMilestone` or `Stat:<Id>`. Match credits log at award time, before save confirmation.
- Custom events include `QuickPlay`, `MatchDuration`, `DailyClaim`, `BuyPass_<Key>` and `BuyProduct_<Key>`. A Lobby receipt replay can log an already granted Boost again. Use the receipt history for delivery checks.
