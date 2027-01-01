# Progression, purchases and saves

Cash buys equipment for the current match. Crystals buy permanent upgrades in the Lobby. Career XP is calculated from play history. A player's Cash balance, Crystal balance and XP can therefore move independently.

See [game systems](systems.md) for controls, route objectives and presentation, [Studio world](studio-world.md) for map objects, and the [development guide](../CLAUDE.md) for isolated testing and release order.

## Match economy

[Config](../src/house/replicated/SnowGame/Config.luau) sets prices, upgrade limits and backpack levels. A fresh House match starts with the Hand, 0 Cash and an empty level 0 backpack. A same-server [rejoin](#rejoins-and-exits) can restore a running match.

| Tool | Purchase | Cash per upgrade level, in config order | Total for upgrades alone |
| --- | ---: | --- | ---: |
| Hand | 0 | Hold 6 · Dexterity 4/6/9 · Grasp 6/9/13 | 53 |
| Shovel | 68 or 62 with Hold | Strength 10/15/22 · Handle 12/18/27 · Blade 10/15/22 | 151 |
| Snow Pusher (`Blower`) | 125 | Turbo 16/24/36 · Nozzle 18/27/40 · Spread 16/24/36 | 237 |
| Snowblower (`Vacuum`) | 600 | Power 24/55/120 · Reach 28/65/140 · Width 24/55/120 | 631 |

`Config.toolPrice` credits the 6 Cash spent on Hold toward the Shovel when the player buys Hold first in the same match. Buying Hold later gives no refund. [ToolServer](../src/house/server/SnowGame/ToolServer.luau) checks the Hand upgrade on purchase and equips the new Shovel if the character is alive and empty-handed.

On the [first-match route](../scripts/studio-progression-check.luau), collect five portions, wait for the sale task and sell them. At base rates the sale plus the first two tasks pay `5 + 2 + 1 = 8` Cash. Selling two more full starter bags adds 60. With no other spending, that leaves **62 with Hold or 68 without it**, enough for the Shovel either way.

`getToolUpgradePrice` returns no price at the cap. It checks for a fixed price, then an explicit price list, otherwise uses `floor(BasePrice × 1.5^currentLevel)`. Tool effects scale from base values. Strong Arms multiplies the upgraded speed.

| Backpack level | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Base capacity | 30 | 45 | 60 | 75 | 90 | 110 | 135 | 165 | 200 |
| Cash to reach this level from the previous one | 0 | 20 | 30 | 45 | 67 | 101 | 150 | 210 | 290 |
| Cumulative Cash | 0 | 20 | 50 | 95 | 162 | 263 | 413 | 623 | 913 |

Capacity equals `(base + Deep Pockets bonus) × Big Backpack multiplier`. A fully upgraded bag with both bonuses holds 450 portions. ToolServer shares a 0.3 s cooldown between buying tools and upgrading them. [UpgradeShopServer](../src/house/server/SnowGame/UpgradeShopServer.server.luau) has its own 0.3 s cooldown for the backpack. Each server handler computes the next price from current state and debits Cash only if affordable.

### Cash payouts

[Shop.cashMultiplier](../src/shared/replicated/Shop/init.luau) multiplies each active factor. X2 Cash gives ×2, VIP ×1.1, personal Boost ×2, Tip Jar up to ×1.5 and Blizzard ×2. All five together give ×13.2.

| Source | Calculation and ownership |
| --- | --- |
| [Melters and AutoSell](../src/house/server/SnowGame/MelterServer.server.luau) | The full contents sell for `floor(portions × multiplier + 0.5)`. Both stations and the pass share a one-second cooldown. AutoSell works anywhere at or above capacity. |
| [Manholes](../src/house/server/SnowGame/PileServer.luau) | The active pusher receives 85% of the portions times the multiplier. Whole Cash and sold portions have separate remainders that carry to the next melt in this match, including after a same-server rejoin. |
| [Final sale](../src/house/server/SnowGame/MatchServer.server.luau) | At match finish, loaded players sell remaining cargo at the melter rate. This sets `MatchEndSold` and increases career sales separately from `SnowSold`. |
| [Finds](../src/house/server/SnowGame/FindServer.luau) | Gold pays 75 Cash with normal rounding and multipliers. A paid duplicate gives a flat 10 Cash. Ice adds three portions to cargo, even over capacity. |
| [Onboarding](../src/house/server/SnowGame/Onboarding.luau) | Seven steps pay 2, 1, 2, 8, 6, 10 and 25 Cash respectively. Only the completed step count persists across matches. |

Each pile has at most one pusher. Two actively pushed piles stay separate. Releasing a pile clears its payee but preserves the snow's origins for the next player who takes or merges it.

`MatchCashEarned` totals sales and find payouts. Task rewards and purchased Cash packs increase the spendable balance and their own counters. Spending leaves the earnings total intact. Results add `TaskCash` to `MatchCashEarned` and itemize the sources. Purchased packs do not count as earnings. Cash and equipment expire with the match.

## Crystals and career

[BlowServer](../src/house/server/SnowGame/BlowServer.server.luau) checks [ZoneWork](../src/house/server/SnowGame/ZoneWork.luau) for each player present at payout. Work includes original cuts and the share of other players' snow that the player takes from a pile or melts at a manhole. Merged piles retain contributions by original zone and cutter. Handling one's own snow twice gives no extra work. Ice adds cargo and advances `SnowCollected` for the first task. It gives no `SnowCut` or stage work credit.

| Trigger | Base Crystals | Eligibility |
| --- | ---: | --- |
| Full · stage completed | 3 per zone | At least 20 portions across that stage, or positive work covering a whole zone smaller than 20 portions within the 0.5 portion tolerance. |
| Full · match completed | 15 | At least 20 portions across the entire match. Adds one to `Career.Finishes`. |
| Departure · car sent | 2 | At least 20 portions across Yard, Veranda and Driveway combined. Shed work is excluded. Adds one to `Career.Departure`. |
| First collection entry | 5 / 10 / 25 | Common or Gnome / Uncommon / Rare. First discovery of each ID persists. |
| Completed collection | 50 | Awarded with the final new entry, currently the ninth. |
| Golden snowflake | 3 | Paid with the Cash reward to the player who uncovers it or receives it during zone cleanup. |

On [Full cleanup](systems.md#house-orders), Yard, Veranda and Shed pay **9 together when all three finish**, even if the Driveway gate opened early. The remaining three stages each pay 3. A player eligible for every stage and the finish earns 33 base Crystals before finds. A small-zone exception alone does not waive the match-wide requirement. Departure pays only its own finish award, even if a crew clears all of stage 1. Both orders sell the final backpack and count ordinary work.

[PlayerData.addCrystals](../src/house/server/SnowGame/PlayerData.luau) applies Crystal Sense to each positive whole base award, adds `CrystalCarry`, floors with a small rounding tolerance and retains the remainder for this match. The whole amount immediately increases `Crystals`, `MatchCrystals` and the pending save increment. Daily rewards use a separate Lobby transaction.

### Collection clues

On Full, [Finds](../src/house/replicated/SnowGame/Finds.luau) draws up to two distinct lost objects by rarity, without replacement, in different zones. Placement skips blocked edges, furniture and occupied spots. Gold has a separate 60% spawn roll in Driveway or SideYard. Departure keeps ice only and leaves the collection streak unchanged.

- A player qualifies by uncovering the object directly or contributing at least one portion in its zone, even after the reveal. Each eligible user gets one claim per object across same-server rejoins.
- A manual pickup of an owned item pays 10 Cash **once per object across the team**. Other eligible players can still add a missing entry.
- Before the final stage payout, House awards remaining revealed entries to eligible players present with loaded profiles. Only missing entries qualify. Duplicate Cash and the hidden Gnome require manual pickup. Each player can claim Gnome once per match, including across same-server rejoins.

After two qualifying Full finishes without a **new regular item**, `Career.CollectionDryRuns` reaches its cap of 2. On the next Full, [CollectionClues](../src/house/server/SnowGame/CollectionClues.luau) looks for an existing missing item, then a replaceable buried slot. If shared slots are already committed it can substitute a private target in suitable snow. A player still has at most two regular claims. Private targets pay no duplicate Cash.

[FindServer](../src/house/server/SnowGame/FindServer.luau) sets `CollectionClueItem` and `CollectionClueZone` on the player only after placement. Normal work and claim rules still apply. A late arrival without suitable snow or a missed target keeps the streak for the next Full. A new regular entry resets it immediately, including an automatic claim. The eight regular entries exhaust the clue pool. Gnome remains a separate ninth entry. Studio's `DebugFinds` bypasses this system.

### Career progress

[Career](../src/shared/replicated/Career.luau) derives XP and level from saved counters and distinct recognized collection entries.

```text
XP = Cut + Assisted + 300 × Finishes + 150 × Tasks + 50 × Finds
Level = 1 + floor(sqrt(XP / 200))
```

The [personal goal](systems.md#player-guidance-and-controls) can track any of nine patches with three tiers each. Full finishes and Departure finishes have separate thresholds of 1, 5 and 20. Only Full earns the 300 XP finish bonus. `Route` tracks paths completed with at least one portion of work in that zone at completion (2/10/40 routes). `Weather` tracks whole portions cut inside active targets (5/50/200). Both accumulate even outside a matching daily job.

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

The [catalog](../src/shared/replicated/Shop/init.luau) maps IDs to effects. An ID of zero disables a product. `Hidden` removes the offer while keeping the ID valid for receipts. [Shop.Gui](../src/shared/replicated/Shop/Gui.luau) loads prices through `GetProductInfoAsync`.

| Item | Scope | Effect |
| --- | --- | --- |
| X2 Cash, Big Backpack, AutoSell, VIP | Pass ownership checked in both places | The servers set `Pass_<Key>` on ownership confirmation or successful pass purchase. Big Backpack doubles capacity. VIP adds a chat tag and the Cash multiplier. |
| CashS, CashM | Match only | 300 or 1,100 Cash at face value. |
| CashL | Hidden in both shops | Existing receipts for product `3723261166` still grant 3,600 Cash in a match. |
| Boost | Both places | Adds 15 minutes to the later of the current Unix time and saved `BoostUntil`. |
| Blizzard | Match only | Adds 10 minutes to the later of server time and `workspace.BlizzardUntil`. Applies only in that match. Full closes the offer at 90% field clearance. Departure starts with the offer closed. Closing the card does not cancel an active timer or change handling of pending receipts. |

[ShopDelivery](../src/shared/server/ShopDelivery.luau) retries failed pass ownership checks up to three attempts. For developer products, only the server acknowledges receipts. A successful prompt starts a check against the player's `Delivered_<Key>` counter captured before purchase. The server advances it after confirming a new receipt in storage. Another Cash pack or a teammate's Blizzard cannot confirm the purchase. If delivery takes longer than 15 seconds, the shop keeps this item pending and unlocks other items. Late confirmations wait in order for the shop to be visible and the status line available.

- [Lobby ShopServer](../src/lobby/server/ShopServer.server.luau) defers match-only products. A recorded Boost can be acknowledged even under a fresh House lock. A new Boost writes its expiry and receipt together, clearing an expired lock. Lobby tries up to three times when a profile is busy or a write fails. A late profile read cannot shorten the confirmed boost.
- [House ShopServer](../src/house/server/SnowGame/ShopServer.server.luau) waits up to 30 seconds for leaderstats on join. `grantReceipt` resolves the previous write first, checks the match state before applying a new effect and saves the receipt immediately. A checkpoint or final save can confirm the pending snapshot after a lost reply. Replays of recorded IDs skip the effect.
- Unknown products, absent players and unconfirmed grants return `NotProcessedYet`. A later purchase or rejoin can trigger another delivery attempt. Match-only Cash and Blizzard still end with the server, even if the receipt was saved.

The [receipt check](../scripts/studio-receipt-check.luau) covers both catalogues, product counters, the 50-ID boundary, replay protection, lock expiry and Boost retries using fixtures. It makes no purchases or profile requests.

### Receipt audit and offline regression

**PASS** for ProcessReceipt usage in both places. No Section A blockers or Section B warnings. Each place has one server callback. The shared client only updates the pending prompt in [ReplicatedStorage.Shared.Shop.Gui](../src/shared/replicated/Shop/Gui.luau#L219). No platform purchase was required for this audit.

| Server path | Evidence and scope |
| --- | --- |
| Lobby [ServerScriptService.ShopServer](../src/lobby/server/ShopServer.server.luau#L78) | The player and product must exist. [Grant in store](../src/lobby/server/ShopServer.server.luau#L23) writes Boost expiry and purchase ID together through [ServerScriptService.Shared.ShopDelivery](../src/shared/server/ShopDelivery.luau), including receipts without a local prompt. Replaying a recorded ID leaves the expiry unchanged. Match products wait for House. |
| House [ServerScriptService.SnowGame.ShopServer](../src/house/server/SnowGame/ShopServer.server.luau#L53) | The player, product, profile and applicable match must be available. [ServerScriptService.SnowGame.PlayerData](../src/house/server/SnowGame/PlayerData.luau#L500) serializes grants, checks the purchase history and only acknowledges success or a stored duplicate. Unconfirmed writes remain pending. |

**Crash window to review before launch.** Cash and Blizzard take effect in the running match before the write is confirmed. Retrying a pending snapshot on the same server avoids a second effect. A crash before storage accepts it ends that match and can leave the receipt eligible in a later match. Preserve retries for unconfirmed receipts. Test interruption and recovery on an isolated experience before changing that grant order.

A late Blizzard receipt can start a timer in any playing House match, including Departure. The offer flag controls the card. After the match ends, a new match-only receipt waits. Review this behavior before enabling external sales of match-only products.

The client's Boost countdown uses server time. Queued confirmations check the current timer each time they render. If the timer is missing, the message confirms delivery only. If it has expired, the message says so. A counter identifies the product, so two simultaneous purchases of the same product through different channels cannot be attributed to individual prompts in the UI. The server still tracks each purchase ID separately.

From the repo root, run `.\scripts\check-receipts.ps1 -Luau luau` with the Luau CLI on PATH, or supply the executable path. Tested with [Luau 0.751](https://github.com/luau-lang/luau/releases/tag/0.751). The [runner](../scripts/check-receipts.ps1) loads both server callbacks, save modules and the shop UI with [in-memory services](../scripts/receipt-fixtures.luau). It exercises write failures, lost replies after commit, final-save recovery, cross-place replays, lock boundaries, delayed prompts and device clock drift. The checks make no purchases and access no real profiles. Marketplace delivery, live concurrency and server crashes still require separate validation.

The House checkpoint case starts at 2,000 Crystals. The store commits 11 and loses the reply. The player earns 5 more before the retry. Confirming the same checkpoint leaves 2,011 stored and 2,016 in memory. A distinct final write stores 2,016 and releases the session. The three attempts after load produce exactly two changes.

## Saves and locks

[SaveStore](../src/shared/server/SaveStore.luau) selects the player key and the separate leaderboard store. Use the [save testing guide](../CLAUDE.md#saves-and-testsave) for Studio isolation. [LobbyCashServer](../src/lobby/server/LobbyCashServer.server.luau) reads the profile with `GetAsync` and publishes balance, boost, calendar, collection, career and stat attributes. This read takes no lock.

| Stored field | Writer and rule |
| --- | --- |
| `SchemaVersion` | [SaveSchema](../src/shared/server/SaveSchema.luau) runs inside profile updates. |
| `Session`, `MatchSaveId` | House holds the lock and marks its latest committed snapshot. Lobby clears expired locks when granting a new Boost. |
| `OnboardingStep`, `Collection`, `Career` | House snapshots completed steps, valid item IDs and career counters. |
| `Crystals` | House adds its pending increment. Lobby applies daily credits and stat debits. |
| `Daily`, `Stats` | Lobby owns these fields. House leaves them intact. |
| `Purchases`, `PurchaseArchive`, `BoostUntil` | House saves these with its snapshot. Lobby can grant Boost directly. |

Schema **8** accepts unversioned profiles starting at step 0. Step 1 preserves legacy data, step 2 normalizes Crystals and daily state, step 3 initializes stats, step 4 permits the optional write ID, step 5 initializes career and step 6 adds `Assisted` and `DayAlt`. Fresh matches ignore legacy Cash and equipment fields. A newer version blocks writes and House rejects the load with `SaveTooNew`. A failed migration produces `LoadFailed`.

Step 7 initializes `PurchaseArchive` alongside the existing `Purchases` list. New receipts keep the latest 50 IDs in the list and move older IDs to the archive in the same write. Both places check both collections. IDs discarded before migration cannot be recovered. A new grant that would push the combined encoded history over 2 MiB is deferred to preserve the history and leave room for the rest of the profile.

Step 8 initializes missing `Career.Departure`, `Career.Route`, `Career.Weather` and `Career.CollectionDryRuns` to zero. Existing full finishes, collection entries and other saved counters carry forward. Prior daily progress does not backfill the new lifetime totals.

### House write sequence

1. [PlayerData](../src/house/server/SnowGame/PlayerData.luau) serializes loads per user. An earlier local session must leave and finish its final write before a new local session can load. Each load creates a unique lock ID, even on the same server.
2. A foreign session younger than 120 seconds blocks new Lobby writes and **all six** House load attempts. House waits three seconds between attempts. A still-active lock yields `Kick.SessionBusy`. The same lock ID can retry immediately. At 120 seconds another session can take over and the previous owner can no longer commit new changes.
3. [LeaderstatsServer](../src/house/server/SnowGame/LeaderstatsServer.server.luau) requests autosaves every 60 seconds. Checkpoints follow new collections, gold Crystal rewards, eligible stage or finish payouts and completed career jobs. Saves and receipts share a per-player queue.
4. A fixed snapshot includes the pending Crystal increment and a new operation ID. `UpdateAsync` adds the increment to the stored balance. If the reply is lost, the same ID confirms the earlier write before checking lock ownership. Later earnings wait for the next snapshot. Only the latest operation ID is retained.
5. Ordinary writes allow three attempts on errors. Final saves allow six, including when resolving a pending snapshot. A rejected lock or incompatible schema stops the write. Closing blocks new persistent grants. Concurrent final requests share the attempt. A confirmed final write releases the lock in the same update. If a departed player's final save fails, House retries after ten seconds while the profile remains loaded.

Studio API access errors containing `403` can produce a zero-balance preview. In House that fallback creates no loaded save session. Do not infer persistence from a visible HUD.

## Rejoins and exits

For Collect and Sell, the match snapshot includes the active counter name and its starting value. The next poll subtracts that baseline from the restored total, including work since the previous poll. Switching to Sell starts at the current sale count. A fresh match starts unfinished counters at zero.

[MatchCache](../src/house/server/SnowGame/MatchCache.luau) stores Cash, cargo including over-capacity ice, equipment, upgrades and selected match attributes by user ID on disconnect. Returning to the **same running server** consumes that entry before leaderstats appear. The cache includes Crystal, assistance and weather carry, along with separate fractions for cut credit, backpack volume, manhole snow and manhole Cash. A later boost applies only to newly delivered portions. Match finish and shutdown close the cache.

[MatchServer](../src/house/server/SnowGame/MatchServer.server.luau) requires a confirmed final write before transferring a player. `MatchSaveStatus` moves from `Saving` to `Saved` or `Failed`. Players with confirmed saves can leave together. A failed player stays in House and can send `retry` for the same destination, including the same reserved replay server. Pending saves and destinations live in memory. Shutdown retries loaded sessions, including disconnected ones, with a 25-second wait budget.

Transfers from House allow three attempts two seconds apart. A retryable initialization failure allows up to three further retries per player, after 15 seconds for `Flooded` or two seconds for `Failure`. A unique `tripId` keeps a late failure from cancelling a newer attempt. A failed replay falls back to Lobby with a fresh retry budget. A failed Lobby transfer can end in `Kick.TeleportFailed` after saving. TestSave simulates a failed departure in House without teleporting or kicking the player. See [Lobby departure](systems.md#lobby-and-departure) for the initial trip.

At match finish House separately submits a positive personal best for whole portions cut (`SnowCut`) to `TopMatch_v1` or `TopMatch_Studio`, keyed by the user ID string. TestSave skips submission. [LobbyRecordsServer](../src/lobby/server/LobbyRecordsServer.server.luau) reads the highest eight every 60 seconds and publishes rows with resolved names in `Lobby.TopPlayers`.

## Analytics

[AnalyticsHooks](../src/house/server/SnowGame/AnalyticsHooks.server.luau) classifies Cash changes from income and equipment counters. Match Crystal events log at award time. `BuyProduct_<Key>` follows a newly confirmed delivery to a connected player. Check the stored receipt history to verify a grant. See [analytics](analytics.md) for event definitions, onboarding, crew replays and Studio checks.
