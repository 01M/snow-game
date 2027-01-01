# Development guide

Start with the [project guide](README.md#project-guide) for gameplay, economy, Studio objects and graphics. This file governs changes, verification and releases. [Historical notes](docs/archive/README.md) document earlier decisions.

## Working rules

- Keep each package coherent. Show a plan before changing the architecture or more than three scripts. Oleg manages backups of the places.
- Game scripts live in `src/`. **Never create or edit scripts in Studio through MCP.** Rojo can overwrite them. Use Studio for inspecting the tree, working on authorized world content, running Play and reading Output.
- Check Roblox documentation before implementing a feature. Prefer built-in capabilities. Use a new Part only when alternatives such as ParticleEmitter, Beam, BillboardGui or EditableMesh cannot do the job. Avoid skyboxes from the Toolbox.
- The server owns prices, balances, ownership, capacity, snow and zone progression. Validate remote arguments, ranges, permissions and rates on the server.
- New Luau files start with `--!strict`. Leave existing files in their current mode. Move a module into `src/shared/` once both places need it. Avoid copying it between places.
- Use [Locale](src/shared/replicated/Locale/init.luau) and [Strings](src/shared/replicated/Locale/Strings.luau) for interface text. Provide English and Russian. English is the fallback. Comments and warnings may be in Russian.
- **Treat `PlayerData_v1` as read-only from MCP and the Command Bar.** Use [TestSave](#saves-and-testsave) for money, progression and save tests.
- Commit and push verified packages under the [Git workflow](#git-workflow). **Oleg alone publishes both Roblox places.**

## Rojo

[Place IDs, ports and startup commands](README.md#places) are shared with the local setup guide. At the start of a work session, check the required servers. Start or restart them in persistent local terminals as needed, without duplicates. Verify the project name, port and matching `servePlaceIds` in the project file and a successful response from `http://localhost:<port>/api/rojo`. Tell Oleg when the servers are ready. **Oleg clicks Connect** in the cloud place. Do not take computer control for this step.

| Source relative to `src/` | Destination in each place |
| --- | --- |
| `<place>/server` | `ServerScriptService` |
| `<place>/replicated` | `ReplicatedStorage` |
| `<place>/client` | `StarterPlayer.StarterPlayerScripts` |
| `<place>/character` | `StarterPlayer.StarterCharacterScripts` |
| `shared/first` | `ReplicatedFirst.Shared` |
| `shared/server`, `shared/replicated`, `shared/client` | The corresponding `Shared` child of the first three destinations |

Here `<place>` is `house` or `lobby`. Rojo can remove unmanaged children from these paths. Represent remotes as `Name.model.json` files with the right `className`. Keep checked-in model files such as `PileMound.rbxmx` and `LateDropModel.rbxmx` with their consumers. [Studio-managed objects](docs/studio-world.md) must be maintained in each place separately.

If behavior diverges from the source, compare the affected Studio script with its file first. If they differ, restart the matching server and have Oleg reconnect. Check proposed syncback changes for unwanted StarterPlayer properties and empty `SerializedOverrides`. An Output warning about `rbxassetid://203785492` from `RojoManagedPlugin.rbxm` belongs to the plugin.

## Saves and TestSave

[SaveStore](src/shared/server/SaveStore.luau) selects the profile store and key. See [saves and locks](docs/progression.md#saves-and-locks) for field ownership and [rejoins and exits](docs/progression.md#rejoins-and-exits) for the record store.

| Session | Store | Profile key |
| --- | --- | --- |
| Published | `PlayerData_v1` | `u_<UserId>` |
| Ordinary Studio | `PlayerData_Studio` | `u_<UserId>` |
| Studio with TestSave | `PlayerData_Studio` | `test_<UserId>` |

**Both Studio profiles are persistent.** Every new TestSave server replaces its test key on first preparation for each player. Both places use the same test key. Run one TestSave server at a time. A second server can replace the first server's data and session lock, including after a teleport. TestSave intercepts departures before `TeleportAsync` in both places because the destination can load the ordinary Studio profile. Expect a simulated `TripFailed` with reason `TestSave`. Test real travel separately on an approved test experience.

1. In Edit, confirm the place ID and note existing debug attributes. Set `Workspace.TestSave = true` on the target place before Play. Prepare optional seed attributes below.
2. Start Play. Check Output for a successful `[SaveStore]` message with the test key and 2,000 Crystals. If seeding fails or Studio reports a data-access error, stop the data test. A preview balance cannot establish persistence.
3. The normal seed omits daily history, upgrades and schema version. On migration the expected version is [SaveSchema.CURRENT](src/shared/server/SaveSchema.luau), currently 8. Verify the result in the same run. A new TestSave session overwrites the evidence. When a persisted balance matters, read the test key from the server without the GetAsync cache.
4. Inspect Output and the affected state. Clear temporary player and client overrides, stop Play, remove the attributes set in Edit and confirm the relevant places are back in Edit.

### Studio controls

Use only the flags needed for a focused check. All rows refer to `Workspace` unless another target is specified. Remove test attributes when finished, including overrides that did not clear themselves.

| When and where | Attribute | Effect |
| --- | --- | --- |
| Before Play, with TestSave | `TestSaveStats` | A number sets all five permanent stats, clamped to their individual caps. `true` selects the maximum for each. |
| Before Play, with TestSave | `TestSaveFutureSchema = true` | Seeds schema 999 to check newer-save protection. House rejects it with `Kick.SaveTooNew`. |
| Before Play, House with TestSave | `TestSaveDeparture = true` | Selects the short car order on direct entry. Check `HouseOrder`, steps `Path` → `Porch` → `Tracks` → `Sent` and the [short order payout](docs/progression.md#crystals-and-career). Omit the flag for the default full cleanup. |
| Before Play, with TestSave | `TestSaveCollectionClue = true` | Seeds eight items including Gnome, missing Trumpet, with `Career.CollectionDryRuns = 2`. For the actual clue use House on Full with `DebugFinds` off. Check the target zone, pickup, single set bonus and saved counter. The future-schema seed takes precedence. |
| Before Play, House | `StartCash` | Initial match balance. A restored MatchCache entry takes precedence. |
| Before Play, House | `DebugFinds = true` | Forces lost items into the first zone and guarantees a gold snowflake in Driveway or SideYard. |
| Lobby server | `DebugDayOffset` | Whole days added to today. Starting with a fresh first claim, offsets 1, 4 and 7 exercise days 2, 5 and 8. |
| House server | `DebugFinishZone` | Supply an active zone name. It closes that zone and clears the flag. Snow stays in the scene. Do real work before testing reward eligibility. |
| House server with TestSave | `DebugTrialCrew` | `true` supplies the second participant for the loaner check for 90 seconds. `false` ends the simulation. The flag clears itself. Work, gate, proximity and the trial clock still apply. |
| House server, Player | `DebugCollect`, `DebugGiveCrystals` | Give an item by ID or a positive Crystal amount. These change the test save. Use a real prompt to check shared eligibility. |
| House server, Player | `DebugRejoin = true` | Exercises match cache capture, reset and restoration on this server. A live disconnect and a cross-server return are separate cases. |
| House server, Player with TestSave | `DebugMatchSaveFailure` | `BeforeFinal` rejects final writes until removed. `AfterFinal` and `AfterCheckpoint` simulate one lost reply after the write. |
| Client, `ReplicatedStorage.Shared.Locale` | `ForceLanguage` | Use `en` or `ru` for a specific localization check. |
| Client, both places | `DebugWindowLayout` | `compact`, `narrow` or `portrait` where supplied by the window. Verify real touch sizing in the simulator for mobile changes. |
| Client, both places | `DebugTouchButton`, `DebugUiSounds` | Show the touch action or the sound audition panel. |
| Client, House | `DebugSnowDepth`, `DebugSnowBlocks` | A positive mesh depth override or the flat snow fallback. Set `DebugSnowBlocks` before initialization to simulate unavailable meshes. |
| Client, House | `DebugShovelFxOld`, `DebugShovelShake`, `DebugShovelLite` | Legacy particles, camera impulse in degrees (0 disables), or reduced effects. Set lite before Play. |
| Client with TestSave | `DebugShopState` | A prompt-blocking preview of `unowned`, `loading`, `error`, `pending`, `unavailable` or `delayed`. |

### Purchases

- For Cash, seed `StartCash` in House and buy at the shed, journal or stall. Check `leaderstats.Cash`, `OwnedTools`, `ToolUpgrades` and `BackpackUpgradeLevel`.
- For Crystals, buy a stat in Lobby and verify `Crystals` and `Stat_<Id>`. To exercise the effect in House, start a separate TestSave run with `TestSaveStats`.
- For Robux, prefer `DebugShopState` for visual states. Test pass and boost presentation via player attributes `Pass_<Key>`, `BoostUntil` and workspace `BlizzardUntil` in isolated Play. These checks do not demonstrate receipt fulfillment.
- Oleg creates products in Creator Dashboard and supplies their IDs. Only Oleg confirms a purchase in Roblox's dialog. TestSave isolates profile writes and does not authorize spending. If Oleg chooses a purchase test, use the cheapest approved option and compare the balance before and after. Check delivery through the [server receipt handlers](docs/progression.md#robux-purchases).

### Focused checks

Run the relevant scenario in the Studio **Server** context during Play. The files below live outside the Rojo trees. Use House with TestSave unless a row specifies otherwise. Inspect the return value and Output.

| Scenario | Scope |
| --- | --- |
| [Progression](scripts/studio-progression-check.luau) | Capacity steps, total cost, scoop rates and simulated trips |
| [Stage gates](scripts/studio-stage-check.luau) | Opening and completion with synthetic zones |
| [House orders](scripts/studio-house-order-check.luau) | Synthetic Lobby, retry, replay and direct arrivals, fallback for invalid or old tickets and all eight combinations of path, porch and tracks |
| [Collection clues](scripts/studio-collection-clues-check.luau) | Schema 7 → 8, eligible finishes without a new item, Gnome exclusion, shared and personal targets for up to four players, late arrivals and claim limits |
| [Snowblower loan](scripts/studio-vacuum-trial-check.luau) | Crew, work, expiry, ownership, rejoin and a new match |
| [Rink](scripts/studio-rink-check.luau) | Remaining field snow, obstructing piles, travel and rebound |
| [House lot](scripts/studio-lot-check.luau) | House Edit or the server at the start of TestSave. Read-only walk grid, snow reach, routes, gates and shortcuts, shops, four lids, rink and Gnome spots. Check the returned report for unreachable cells. |
| [Find models](scripts/studio-find-models-check.luau) | House Edit or TestSave server. Checks the atlas, scale, placement, ice and gold exposure and local pickup visibility on detached meshes. |
| [Snow surface](scripts/studio-snow-surface-check.luau) | House Edit or TestSave server. Checks footprint removal, cut heights, triangle winding, UV mapping and reuse of the edge pool on an isolated EditableMesh. |
| [Pile movement](scripts/studio-pile-path-check.luau) | House server. Isolated parts exercise thin and rotated barriers, open gates, cylinders, growth at walls and moving away without pulling. |
| [Crew arrival](scripts/studio-crew-check.luau) | Lobby, Invite and Replay arrival overlap, first cuts, restored counts, active group starts, partial votes and split servers |
| [Late transfers](scripts/studio-transfer-check.luau) | House server. Save readiness, duplicate requests, departure and the original reservation |
| [Snow packets](scripts/studio-snow-sync-check.luau) | House server. Quantization, dense and sparse packets, snapshot stability and the last u16 index |
| [Last patches](scripts/studio-cleanup-patch-check.luau) | House server. Empty fields, row boundaries, nearby clusters, isolated crumbs and completion on private grids |
| [Close guidance](scripts/studio-cleanup-guide-check.luau) | House Edit or TestSave. Card thresholds, re-entry during a cut, tire tracks, porch heights and moving piles |
| [Cut feedback](scripts/studio-cut-feedback-check.luau) | House Edit or TestSave. Local floor, fresh depth, grazing cuts, mixed piles and discharge rates |
| [Flat cover](scripts/studio-snow-cover-check.luau) | House client with TestSave and DebugSnowBlocks. Before finishing a zone, stop digging and compare each visible row with a new server snapshot. |
| [Frame intervals](scripts/studio-frame-check.luau) | Either TestSave client. Twelve seconds of frame intervals, network ping and snow payload counts |
| [Release checks](docs/release-check.md) | Separate Studio clients, local receipt fixtures and the closed-test checklist |
| [Receipts](scripts/studio-receipt-check.luau) | Both catalogues, migration, per-product confirmation counters, lock expiry and replayed IDs. Either place. |
| [Shared work](scripts/studio-coop-check.luau) | Contested piles, handoff, merged sources, eligibility, distinct items and final claim |
| [Assistance](scripts/studio-assist-check.luau) | Partial deliveries, merged sources, thin-layer capacity limits, fractional credit across rejoin and double counting |
| [Routes](scripts/studio-route-check.luau) | Route progress and completion |
| [Weather](scripts/studio-weather-check.luau) | Event lifecycle with a controlled clock |
| [Career](scripts/studio-career-check.luau) | Either place's server. Profile migration, daily rollover, distinct short and full finishes, personal goals by order, collection hints and 27 patch tiers |
| [Playtest observer](scripts/studio-playtest-observer.luau) | Solo House only. Run on the server once the match is playing. Then run on the client with `CLIENT_LOG_TAG` set to the returned `[SnowPlaytest:…] ` prefix, including its trailing space. |

Use the observer's tag to find JSON events in Output or the local Studio log. `ServerStorage.ProgressionPlaytestRead` provides live pages. An automatic sale away from a station appears as `snowSoldOther` and does not increment the station round-trip count. Keep personal logs outside Git.

## Before committing

1. For every commit except changes confined to Markdown, verify the change in Studio Play and read Output. Only call gameplay tested after this check and state the result. Separate local fixtures from real multiplayer, private servers and published teleports. For Markdown-only work, verify claims, paths and links.
2. Run `stylua src`, then `pwsh -File scripts/check.ps1` at the repository root. This runs `stylua --check src`, `selene src`, [analyze.ps1](scripts/analyze.ps1) and both Rojo builds. If formatting does not settle, repeat formatting and verification.
3. Require zero Selene warnings and errors and zero Luau errors. Ask before fixing a genuine warning. Suppress a verified false positive inline with `-- selene: allow(rule)` and a reason. Check for outstanding test attributes from [Studio controls](#studio-controls), including TestSave, before committing.

[rokit.toml](rokit.toml) pins the tools. When updating a version, verify the corresponding Linux release checksum in [install-ci-tools.ps1](scripts/install-ci-tools.ps1). For luau-lsp also update `$typesVersion` and `$typesHash` in the analyzer. It checks both places with fresh sourcemaps, including shared code twice. Generated files live in `.luau-lsp/`.

### Proportionate UI validation

- Prioritize desktop, followed by modern phone landscape. Normally use one focused desktop Play covering changed interactions, Output review and one or two critically examined Play screenshots.
- Add a single representative modern phone landscape profile for a mobile-specific change or concrete risk. State that reason first. Check portrait or another orientation when its layout is affected. A legacy device needs an explicit request or a specific defect requiring it.
- Preserve RU and EN. Use a second language pass for a specific text-layout risk. Avoid routine device, language and breakpoint sweeps. Scale tables in older notes are design references.
- Reuse completed checks and screenshots for unchanged behavior. A workflow change alone requires no repeat. One or two focused read-only reviewers can share the same captures. Repeat the smallest relevant check after a defect, fix or unresolved risk. All mandatory code checks and safety rules still apply.

### Critical UI quality review

Evaluate the actual screenshots independently. Inspect hierarchy, spacing, proportions, readable text, overlap, stroke clipping, usability and styling. If scoring, identify the screen and state. Explain disagreements with evidence and report limitations even when automated checks pass. Correct substantial defects within the approved scope. Base layout choices on what the player needs to do and the data available.

## Git workflow

Oleg authorized routine commits and pushes after each verified package on 27 December 2026. Do not ask again for this workflow. Respect narrower requests such as read-only reviews.

1. Review the diff and stage intended paths only. This repository is public. Keep unrelated work, private data, local configuration, Studio backups and generated builds out of commits.
2. Fetch upstream and check divergence. Commit the verified package. On `main`, use `git push origin main`. When working on an explicitly requested branch, push that branch. Preserve other people's commits and stop for a genuine conflict. Never force-push.
3. Verify the remote SHA and the corresponding [Actions run](https://github.com/01M/snow-game/actions/workflows/check.yml) for that commit. Report failures or a missing run. A feature branch without an open PR has no automatic push run under the [current triggers](.github/workflows/check.yml).

## Roblox release

Oleg publishes both places manually. Git push and GitHub Actions do not publish Roblox content.

- Verify the intended Rojo project is connected in each cloud place, the expected world assets are present, Play is stopped and test flags are absent. Coordinate both places as one release.
- For a persisted schema change add a new migration and increment `SaveSchema.CURRENT`. Never edit a released migration. Publish House Map first, then Lobby, and restart outdated servers so an old match server cannot receive saves from a newer lobby and reject them with `Kick.SaveTooNew`.
- For other releases inspect both ends of the change, especially product delivery and transfers. The former Lobby-first order for the November per-match Cash transition was a one-time migration. See [archive](docs/archive/README.md).
