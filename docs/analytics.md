# Reading game analytics

[Analytics](../src/shared/server/Analytics.luau) sends server events to Roblox AnalyticsService in published places. Studio prints `[Analytics]` lines to Output instead. The tables use **01**, **02** and **03** for the three string [custom fields](https://create.roblox.com/docs/production/analytics/custom-fields). Use event counts for totals and mean values for seconds or percentages. Player names, user IDs and purchase IDs stay out of custom fields.

## Onboarding and match progress

[LobbyServer](../src/lobby/server/LobbyServer.server.luau) records onboarding steps 1–3 for joining Lobby, boarding and attempting departure. [AnalyticsHooks](../src/house/server/SnowGame/AnalyticsHooks.server.luau) records steps 4–7 for loading House, collecting a portion of snow, selling at the melter or a manhole and spending Cash. Step 8 (`Yard cleared`) requires the whole Yard to finish, even on a short job. Step 9 (`Match finished`) applies only to [Full cleanup](systems.md#house-orders). Both steps count everyone present at the respective event. The wrapper suppresses duplicate steps per player instance. Roblox [fills skipped funnel steps](https://create.roblox.com/docs/production/analytics/funnel-events), so use the economy events to verify a particular transaction.

| Event | Value and timing | 01 | 02 | 03 |
| --- | --- | --- | --- | --- |
| `QuickPlay` | 1 per accepted search request, including searches that find no seat | — | — | — |
| `CrewDeparture` | 1 per Lobby departure before sending, either order, including solo. Retries reuse the departure. | Expected size | — | — |
| `TripLoaded` | 1 per distinct passenger whose profile and leaderstats loaded in House within 90 seconds of departure | Expected size | — | — |
| `CrewTogether` | 1 when all expected passengers overlap in the same House server within that window, for groups of 2–4 | Expected size | — | — |
| `TripFirstCut` | Whole seconds from a qualifying load to the player's first credited portion, once per initial arrival | Expected size | — | — |
| `ShovelFirstCut` | Seconds from server match start to the player's first positive Shovel cut | Players present | Career | Cash |
| `MachineStart` | Percent of map snow remaining immediately before the first purchased Snowblower (`Vacuum`) cut | Players present | Career | Cash |
| `MachineTrialTaken` | 1 when the server equips the loaner | Players present | — | — |
| `MachineTrialStart` | Percent of map snow remaining at the first positive loaner cut | Players present | Career | Cash |
| `FinishTail` | Seconds from first reaching ≤5% field snow remaining to zone completion, once per zone | Zone name | Players at completion | `piles` if piles ever delayed completion, otherwise `snow` |
| `ExitStage` | 1 per player leaving while playing with career data, leaderstats and an active zone | Highest active stage | Players at removal | Career |
| `MatchDuration` | Full only. Whole seconds from server match start to finish, once per player present at finish | — | — | — |
| `DepartureDuration` | Departure only. Whole seconds from server match start to sending the car, once per player present at finish | Players at finish | — | — |

Keep the two duration distributions separate. Neither applies the [minimum work threshold](progression.md#crystals-and-career), so event counts can exceed the number of credited finishes. `CrewDeparture` covers both orders and cannot supply a denominator for the short job alone.

[BlowServer](../src/house/server/SnowGame/BlowServer.server.luau) counts each first cut once per tool and player per match, even across a same-server rejoin. Empty swings and pile-only pickups do not qualify. First-cut averages exclude players who never used the tool on field snow. Late arrivals inherit the server's elapsed time.

[CrewReplay.fromLobby](../src/house/server/SnowGame/CrewReplay.luau) checks source experience, Lobby place, House destination, departure ID, size and time. A separate tracker counts overlap for incoming crews. The ticket ID never appears in custom fields. For sizes 2–4 compare counts of `CrewTogether` and `CrewDeparture` within the same size, allowing for the arrival window. Compare counts of `TripFirstCut` and `TripLoaded` for starting work. First cuts have no 90-second limit. A missing arrival can mean a late load, a disconnect or a failed transfer. TestSave only exercises the source departure and simulated failure. Real handoffs require a live two-place test.

`MachineStart` and `MachineTrialStart` weight field snow by portions across all zones, including locked ones. A low value means little field work remained when the player first used that version of the machine. A purchase during a trial can produce both events. Compare trial starts to loans taken to measure actual use. `FinishTail` excludes unfinished zones and can be near zero when one cut crosses both thresholds.

- **Career** is `returning` after at least one recorded Full finish and `first` otherwise. A player with only Departure finishes is still `first`.
- **Cash** is `cashBoost` when the [Cash multiplier](../src/shared/replicated/Shop/init.luau) exceeds one, including stats and blizzards, and `baseCash` otherwise.
- **ExitStage** includes mid-match returns to Lobby and disconnects. It records server progress at removal. A player may have worked in an earlier zone. The count alone gives no exit rate or reason.

## Replay and travel

[MatchServer](../src/house/server/SnowGame/MatchServer.server.luau) opens a `CrewReplay` funnel for each player, including solo players. All participants share one results session ID. The replay destination receives that ID and two counts, including on retries.

| Step | Evidence |
| --- | --- |
| 1 · `Results offered` | The server offered a choice, including to late arrivals while voting remained open. |
| 2 · `Replay confirmed` | The player was still voting to replay when choices closed, before the final save. Cancelling and voting again produces one confirmation. |
| 3 · `Replay arrived` | A new House server validated the source experience, place and replay metadata, then observed loaded player data and leaderstats. |

For a shared replay, compare **event counts** with identical filters. All three group events have value 1, **01** = distinct players offered a choice, **02** = final replay voters. A player who returns to Lobby remains in the original group size.

| Event | When it counts |
| --- | --- |
| `CrewReplayAttempt` | Once at voting close if at least two players were offered a replay and at least one confirmed. |
| `CrewPairArrived` | The first time at least two players from that replay are loaded together on the same destination server. |
| `CrewAllArrived` | The first time the entire original group of two or more is loaded together there. |

[CrewReplay](../src/house/server/SnowGame/CrewReplay.luau) tracks overlap per session and destination server. Separate visits without overlap can produce two individual arrivals. A reunited duo triggers both group thresholds, so never sum the two events. For delivery after a group decision, compare pair arrivals with attempts where **02 ≥ 2**. For unanimous decisions, compare full arrivals with attempts where **01 = 02**. These comparisons exclude groups with zero votes. Counts can diverge across reporting windows or split servers.

`TripFailed` records **1 per affected player** after a direction fails permanently. **01** is `ToMatch`, `Replay` or `ToLobby`. **02** is `Call` for a failed API call, the terminal `TeleportResult` name or `TestSave` in simulation. **03** is the group size for that direction. A failed replay can produce a second failure for the Lobby fallback. A failed save keeps the player on the source server pending retry and does not by itself emit a trip failure. See [Lobby departure](systems.md#lobby-and-departure), [results and replay](systems.md#results-and-replay) and [save and transfer rules](progression.md#rejoins-and-exits).

## Economy and purchases

- House classifies Cash deltas against player attributes. Sources include `CashPack`, `Manhole`, `TaskReward`, `Find`, `MatchEndSale` and the default `SnowMelter`. Sinks include `Tool:<Id>`, `ToolUpgrade:<Tool>.<Upgrade>` and `Backpack`. Extend the classifier when adding a transaction.
- Match Crystal credits use the award reason and precede save confirmation. Lobby logs `DailyBase`, `DailyMilestone` and `Stat:<Id>`. `DailyClaim` carries the claimed day number.
- [ShopDelivery](../src/shared/server/ShopDelivery.luau) logs `BuyPass_<Key>` on successful purchase and `BuyProduct_<Key>` on delivery confirmation while the player is present. Use [receipt history](progression.md#robux-purchases) for delivery disputes.

## Studio checks

In both places, [TestSave](../CLAUDE.md#saves-and-testsave) intercepts departures before `TeleportAsync`. Lobby releases the seat. House simulates a failed replay and its Lobby fallback without kicking the player. Expect `TripFailed` with reason `TestSave` for each simulated direction.

- Studio Output showed `QuickPlay`, onboarding steps 1–9 across runs, `ShovelFirstCut` with `1 / first / baseCash`, and Cash entries for `SnowMelter`, `TaskReward`, `Tool:Shovel` and `ToolUpgrade:Hand.Hold`.
- TestSave also logged `MachineStart`, the first two `CrewReplay` steps and simulated `TripFailed` in all three directions. An induced final save failure followed by a lost reply and a retry produced one recorded finish.
- The [crew fixture](../scripts/studio-crew-check.luau) passed on the House server with synthetic arrivals, including split servers, partial and full returns, delayed joins, rejoining and invalid metadata.
- Real transfers, concurrent multiplayer arrivals and Creator Dashboard ingestion require published-server verification.
