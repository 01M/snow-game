# Closed rehearsal · replay a short job

**Pending live test.** Two people use the Roblox client. Budget one session for two separate departures. Studio [TestSave](../CLAUDE.md#saves-and-testsave) intercepts travel before `TeleportAsync`. In a published experience the flag has no effect.

## Prepare a private copy

1. Oleg approves a separate restricted experience, its two testers and the means of observing both ends. Check in Creator Dashboard that Lobby is its start place and House belongs to the same test universe. Extra places or a private server in the main universe would share production data. Expect real profile and record writes inside the test universe. Use test accounts, no purchases and no copied profiles.
2. Record the source commit, private place versions, access settings and rollback versions. In a disposable checkout disconnected from the main places, change **only the test copy** as follows.

| Test ID | Replace in the two-place build |
| --- | --- |
| Lobby | `lobby.project.json` → `servePlaceIds`, `src/house/server/SnowGame/MatchServer.server.luau` → `LOBBY_PLACE_ID`, `CrewReplay.luau` in the same folder → `fromLobby` source check |
| House | `house.project.json` → `servePlaceIds`, `src/lobby/replicated/Lobby/Maps.luau` → House destination, `src/shared/first/Arrival.client.luau` → House detection |
| Universe | The code compares `SourceGameId` to `game.GameId` at runtime. Keep that check and the House-to-House `game.PlaceId` checks intact. |

Use the three approved IDs in PowerShell 7 from that checkout.

```powershell
pwsh -File scripts/check-replay-targets.ps1 -GameId $testUniverse -LobbyPlaceId $testLobby -HousePlaceId $testHouse
```

The [read-only check](../scripts/check-replay-targets.ps1) checks the current routing statements, Rojo targets and known production IDs under `src`. It cannot verify universe membership, arbitrary code, cloud versions, access or save isolation. Keep Studio fixtures and installers outside the build. They have their own production place guards. Check both scenes for unmanaged scripts, test flags and leftover drivers. Run [the normal checks](../CLAUDE.md#before-committing). Only Oleg connects and publishes the private copies. Verify both live `GameId`, `PlaceId` and `PlaceVersion` values before boarding.

## Observe the servers

Arrange an owner-reviewed server-only trace in the test copy before launch. The shipped clients and Studio fixture cannot supply this trace. Have the observer compare identifiers internally and return only run labels, counts and pass/fail flags. Never export player identifiers, raw logs, save contents, tickets, reservation data or credentials. If either end cannot be observed, leave the test open.

- **Source House.** In [MatchServer](../src/house/server/SnowGame/MatchServer.server.luau) capture the original offered count and the final replay list at voting close. The live vote counter shrinks as players start saving. Before each send, confirm `MatchSaveStatus == "Saved"`. In [PlayerData](../src/house/server/SnowGame/PlayerData.luau) verify one distinct committed release per player, matching `MatchSaveId`, no old `Session` and a single expected award. Count confirmed operations outside the update callback. A retry of the same ID counts once.
- **Next server.** Compare [validated arrivals](../src/house/server/SnowGame/CrewReplay.luau) to the source selection. Match `replayId` across attempts, allow a new `tripId`, check a different `game.JobId` and the same `HouseOrder`. Check that the loaded career and Crystal deltas match the source before further play. The destination House can already own a new lock. Confirm fresh `SnowCut` against each visit's baseline after leaderstats load.

## Run both cases

For each run, board one truck together and select Departure. Enter the same House within 90 seconds of Lobby dispatch. Each player cuts at least 20 whole portions on the path, porch or driveway. Clear the entrance and both tracks to `Sent`. Expect `Career.Departure` to increase by one and [two base Crystals](progression.md#crystals-and-career) each. Leave daily rewards and permanent upgrades alone.

| Choice | Pass condition |
| --- | --- |
| 2/2 | A chooses replay, cancels and chooses again while B waits. B accepts. One replay ticket group has `crewSize=2` and `confirmed=2`. Both load together in one new House job. While together, each cuts at least one fresh whole portion. |
| 1/2 | A chooses replay and B chooses Lobby. Only A arrives on the replay with `crewSize=2` and `confirmed=1`, then cuts a fresh portion. B loads the test Lobby with the expected progress. A solo replay cannot trigger a group start. |

Repeat one case with a slower second client. Keep a disconnect during transfer as a separate observation. Record which server actually received the returning player. A vote, accepted dispatch, two individual arrivals or [aggregate analytics](analytics.md#replay-and-travel) alone cannot establish a shared restart. An assist alone leaves `SnowCut` unchanged.

**Stop** on a wrong destination, missing player, stale lock, payout discrepancy or changed order. Preserve only the failing stage and sanitized checks. End private sessions, restore test access and prior private builds, remove the observer and discard the isolated routing edits. Keep those changes out of main.

## Result sheet

Copy this table into the private session notes. Enter the UTC date, tested commit, test place versions and device types above it. Mark a case passed only when all expected source and destination observations are available. Keep unobserved checks open.

| Observation | Together | Split | Slower client |
| --- | --- | --- | --- |
| Final votes / offered before fallback | — | — | — |
| Confirmed releases / 2, no duplicate awards | — | — | — |
| Confirmed saves before dispatch / 2 | — | — | — |
| Expected order and replay group match | — | — | — |
| Arrivals in new House / Lobby | — | — | — |
| Same new House job with overlapping presence | — | N/A | — |
| Fresh cutters in destination House | — | — | — |
| Correct balances and career in both destinations | — | — | — |
| Verdict, failing stage or missing observation | Pending | Pending | Pending |
