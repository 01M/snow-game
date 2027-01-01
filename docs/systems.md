# Game systems

Snow Cleaning Simulator has two places. Players form a crew in the lobby, clear one lot in House Map, then choose whether to play together again. The server owns the queue, snow, inventory and payouts. Clients send actions and render the resulting state.

| Question | Start here |
| --- | --- |
| Which space can players clear? | [ZoneConfig](../src/house/replicated/SnowGame/ZoneConfig.luau), [StageFlow](../src/house/server/SnowGame/StageFlow.luau) |
| Which cuts turn into cargo, piles and credit? | [BlowServer](../src/house/server/SnowGame/BlowServer.server.luau), [PileServer](../src/house/server/SnowGame/PileServer.luau), [ZoneWork](../src/house/server/SnowGame/ZoneWork.luau) |
| Where are tool prices, Crystal rewards, career XP, saves and receipts defined? | [Progression and persistence](progression.md) |
| How do we measure time to first use and crews returning together? | [Game analytics](analytics.md) |
| Which assets, models, prompts and volumes must be present? | [Studio world](studio-world.md) |
| How should changes be tested and released? | [Development guide](../CLAUDE.md) |

## Arrival

[Arrival](../src/shared/first/Arrival.client.luau) runs from `ReplicatedFirst.Shared` in both places. The [postcard](../src/shared/first/Postcard.luau) replaces the default loading screen once it is in PlayerGui. The scene and match clock run underneath. The client prioritizes the sky and a small set of meshes visible from spawn. Materials, lighting and shadows continue to resolve in the renderer. Each place displays its own [three-panel illustration](art.md#иллюстрации-интерфейса) once all three panels are ready. A slow or missing panel leaves the title and sky visible without holding the player back.

The reveal waits for a character, a camera subject, the HUD and several rendered frames. In House, [SnowMeshClient](../src/house/client/SnowMeshClient.client.luau) sets `LocalSnow.InitialReady` after the active stages have full-resolution snow or their fallback cover. A late asset request stops holding the reveal after 1.5 seconds. The client stops waiting 3.5 seconds after observing game load or 10 seconds after showing the card, whichever comes first.

## Lobby and departure

[LobbyServer](../src/lobby/server/LobbyServer.server.luau) checks character roots against each pad in `Blockout.QueuePads` every 0.2 seconds in the pad's local coordinates. `QueueAction` carries player requests. The server sends the initial `QueueState` snapshots to the joining player and broadcasts subsequent changes. [QueueFeed](../src/lobby/replicated/Lobby/QueueFeed.luau) retains the latest snapshot per pad for the HUD, menu, truck effects and signs, including signs that stream back in. The moving truck body is cosmetic and the pad stays fixed.

[LobbySignsClient](../src/lobby/client/LobbySignsClient.client.luau) enlarges the fleet numbers 01–05. Every 0.15 seconds it picks at most one nearby ramp by comparing `Camera.Focus.Position` with each streamed sign’s position. The entry threshold is 27 studs. The current sign gets a three-stud advantage to keep the selection stable between ramps. Zoom alone does not change the selection.

An idle truck shows the seats left. The selected idle board adds “Choose a map” and “Step aboard to host”. Occupied trucks show the order and departure status, including a countdown or wait. The selected board adds the map name. Order and status text can wrap. The free count excludes the seat held for an invited player and drops to zero when boarding closes. A friends-only truck with space shows the restriction.

[LobbyHudClient](../src/lobby/client/LobbyHudClient.client.luau) places the four navigation stamps vertically when height permits. On short landscape screens they form one row in the gap between the Roblox bar and wallet. The row can shrink to 228 px with four 54 px touch targets. Only a narrower gap moves the row below the top controls. In portrait they sit above the ticket. The [calendar post](studio-world.md#площадь) mirrors the local player’s daily reward indicator.

1. Boarding requires a connected player and a character root. The first player on an empty pad becomes host. During `setup` the host can choose capacity, friends-only admission and the [House order](#house-orders). The map row opens the order picker even with only House in [Maps](../src/lobby/replicated/Lobby/Maps.luau). Each truck seats up to four.
2. Confirming or waiting 30 seconds starts a 10-second countdown. Boarding closes at zero, even between pad scans. Players can leave by walking off or jumping before `teleporting`. If the host leaves, the first remaining member inherits the order, admission settings and current phase. The old invitation expires. Once per group, a handover with fewer than five seconds left restores five seconds. Empty groups reset.
3. **Play** sends `quickPlay`. One ticket search can be active at a time. A seven-second client timeout restores the button if neither a seat nor a reply arrives. A matching invitation takes priority for either order. The general search skips reserved groups and short jobs, then prefers eligible groups already counting down, then groups in setup. Within each phase it prefers the fullest group and then the earliest deadline. The server rechecks friends-only seats for up to three seconds while a lookup is pending. Boarding manually cancels that search. One player can occupy one pad. An empty pad starts the countdown immediately on Full. Only a matching server reply can show the no-free-pads message.
4. The server reserves the destination and sends the group with `TeleportAsync`. [MatchServer](../src/house/server/SnowGame/MatchServer.server.luau) accepts known map IDs and defaults to House. Adding a map needs updates in both places and a `Map.<Id>` locale key.

The host can hold one seat once per trip for up to 45 seconds in setup or countdown. [TripSeat](../src/lobby/server/TripSeat.luau) preserves the remaining time with a five-second minimum. The [friend picker](../src/lobby/replicated/Lobby/FriendPicker.luau) asks the server to validate the selected friend before the native invite prompt. Only that user can take the held seat on the same Lobby server. An expired invitation, a different Lobby server or a lost seat yields a notice. A canceled native prompt does not prove delivery or rejection. The host can release the seat manually. The general Invite stamp is independent.

A failed initial call releases the group. A retryable `TeleportInitFailed` removes the affected player from the pad. Lobby retries with the same reserved destination up to twice, after 15 seconds for `Flooded` or two seconds for `Failure`. While waiting, the ticket offers cancellation. Boarding another truck requires canceling first. Each attempt has a distinct ID and retains the original group departure metadata for [arrival counts](analytics.md). TestSave simulates a failed departure before the call. See [outgoing House transfers](progression.md#rejoins-and-exits) for the return and replay policy.

While waiting, players can throw snowballs or use the slide. `SnowballServer` checks throw requests, simulates flight and raycasts hits. `SnowballClient` draws the flight, powder and heavier grains. A hit leaves a brief mark to one side of the aim point. Touch, small viewports and reduced motion limit the splash to one mark. Open windows suppress the screen effect. `SlideRagdollServer` detects the `SlideStart` volumes, sets the character's `Ragdoll` attribute and ends the ride after rest or six seconds. `LobbyRecordsClient` draws the leaderboard from `ReplicatedStorage.Lobby.TopPlayers`. See [records and transfers](progression.md#rejoins-and-exits) for its source.

## House Map and stage gates

### House orders

**Full cleanup** (`Full`, «Полная уборка») is the default. To choose **Ready to roll** (`Departure`, «Успеть к выезду»), walk onto a truck and use the map row during setup. Only the host can change the order. The server validates `QueueAction("setOrder", id)` against the selected map and broadcasts `QueueState.order`. Changing maps resets the order to that map's first option. The countdown locks the choice.

[HouseOrder](../src/house/server/SnowGame/HouseOrder.luau) fixes `Workspace.HouseOrder` once for the whole server from the first arrival. Departure requires an explicit House ticket with that order and a valid Lobby departure or replay. Direct joins, older tickets without an order and invalid metadata fall back to Full. Retries and replays carry the same order. Return to Lobby to switch. See the [TestSave flags](../CLAUDE.md#saves-and-testsave) for direct Studio starts.

On **Departure**, `Workspace.OrderStep` shows the first unfinished objective. Complete the Yard path (`Path`) and all of Veranda including its steps and piles (`Porch`) in either order to open Driveway. Clear both tire tracks (`Tracks`) to send the car and finish (`Sent`). The rest of Yard, Shed and Driveway can still have snow. SideYard and Backyard stay locked. The crew gets ice but no buried collectibles, weather jobs, Blizzard offer, loaner or rink objective. See [eligibility and payouts](progression.md#crystals-and-career).

The [work ticket](../src/house/replicated/SnowGame/WorkTicket.luau) shows both available objectives together. A nearby teammate's cut samples from `BlowParticles` mark the corresponding row for three seconds. This is a local cue. Either player can still work on either objective. The journal labels the tutorial tasks as personal and explains the short finish under Tips. A snowblower owner only gets directions to the shovel shelf if they pin it in the journal.

### Full cleanup

`MatchServer` sets `MatchStartTime` and `MatchState` on Workspace. `LeaderstatsServer` loads each player through `PlayerData`. Cutting waits for the player's backpack. `BlowServer` creates the runtime zone folders in `Workspace.SnowYard`. Each exposes `State`, `Score` and `Total`. The state sequence is `locked` → `active` → `finished` and cleared areas stay clear.

| Stage | Zones | What changes |
| --- | --- | --- |
| 1 | Yard, Veranda, Shed | All three open together. Veranda includes both steps. The group earns stage credit when the last zone finishes. |
| 2 | Driveway | Normally follows stage 1. Returning crews may open it early via the front path. |
| 3 | SideYard | Both earlier stages must finish. The second melter and the manhole by the wood store become available. |
| 4 | Backyard | Includes BackStoop, the snow-covered rink and the eastern manhole. Clearing the last zone ends the match. |

A **field** is one height grid at a specific ground elevation. A **zone** owns one or more fields and one score. A **stage** groups zones for gates, rewards and rendering. Keep their IDs and ordering distinct. `ZoneConfig.Fields` supplies the field indices on both sides of the network.

Each later stage opens two passages. [BlowServer](../src/house/server/SnowGame/BlowServer.server.luau) disables the `Gate_<zone>` collider, its snow cap and the matching `Shortcut_<zone>` in the same call. The extra path follows the main gate even when Driveway opens early. The [lot check](../scripts/studio-lot-check.luau) samples access from spawn at each stage using a one-stud grid without jumps.

[GateSignClient](../src/house/client/GateSignClient.client.luau) adds a lock to each closed gate and shows the remaining work on approach. The percentage tracks the opening condition. On Departure the path and porch each supply half of the Driveway total. Gates outside that order have no progress bar. On Full a shortcut can show just the path. When Driveway opens early, the SideYard gate counts both earlier stages, including finished zones. Blocking piles take priority in the text.

[GateMotion](../src/house/client/GateMotion.client.luau) swings the two decorative entrance leaves on approach or first Yard progress. The garden leaf opens when Backyard leaves `locked`. Both restore the poses authored in Edit. The server still owns the stage barriers and collision.

[HouseLife](../src/house/client/HouseLife.client.luau) warms the landing, library, balcony, wood shelter and sauna when work begins in Yard, Shed, Veranda, SideYard and Backyard respectively. Each change uses the zone score or a finished state and survives streaming. A nearby `BlowParticles` sample at the wood shelter knocks loose one short shower per client while SideYard is active.

[BullfinchClient](../src/house/client/BullfinchClient.client.luau) seats the [bird](../src/house/replicated/SnowGame/Bullfinch.luau) on three existing lanterns. It moves on the first Yard portion and again after section 1, 10% of the Yard or zone completion, whichever happens first. Late arrivals and reduced motion skip the flight. The bird, lights and decorative gates give no credit and never change the snow field. See the [House walkthrough](house-visual-review.md#4-жизнь-участка).

### Why progress can stop at 99%

After a cut, the server clears the remaining layer when its volume is at most the larger of 1% of the starting volume and half a portion. It claims outstanding buried finds and updates the score. A pile still inside the zone footprint blocks completion. `tryFinish` polls every half second and exposes `WaitingForPiles`. A pile outside the playable shape cannot block that zone.

[ZoneProgress](../src/house/replicated/SnowGame/ZoneProgress.luau) caps unfinished zones at 99%. For a stuck gate, check the zone's `State`, then `WaitingForPiles`, then other active zones and stages. A completed optional route alone never finishes a zone.

With at most 5% of the field snow left, the server publishes `CleanupTarget` and `CleanupPile` on the zone. [SnowField](../src/house/server/SnowGame/SnowField.luau) ranks a patch by twice its depth plus the depths of its four neighbours, discounted by distance from the cut that entered the last 5%. The crew shares this target until it is clear. The next search starts at the previous target. These hints never remove snow or change a reward.

After four seconds without a score change the route guide can point to the nearest zone target. It yields to a full backpack or a ready shelf goal and clears on completion. Within six studs two short marks frame the patch or released pile. Late route gaps (75% or more) and blocking piles use an eight-stud approach. On a path or tire track, `RouteGap` identifies the row and lane. `RouteSpan` gives the leftmost and rightmost X coordinates still above the clearance threshold in that lane. [CleanupGuide](../src/house/replicated/SnowGame/CleanupGuide.luau) hides the marks for a second after a local cut and gives the player an extra stud to back away before restoring the card.

In Full, [Guidance](../src/house/replicated/SnowGame/Guidance.luau) pauses navigation to a pinned shelf while the player's zone or the current onboarding task's zone is active and has `WaitingForPiles`. The pin stays selected and navigation can resume when the piles are gone. `RoutePile` alone or piles in an unrelated zone do not pause the shelf. Without AutoSell, the sale hint can coexist with the pile marker from 90% capacity until the backpack fills.

## Snow and tool use

### Server simulation

[SnowField](../src/house/server/SnowGame/SnowField.luau) samples the areas and cutouts in `ZoneConfig` on a one-stud grid. At setup the server masks parts marked `SnowBlock`, clears warm areas around manholes and applies the Side Yard melter footprint before counting snow or placing finds. Each zone rounds its initial volume divided by `Config.SnowPortionVolume` to a whole number of portions, with a minimum of one. The actual portion size is the initial volume divided by that count.

[ZoneConfig](../src/house/replicated/SnowGame/ZoneConfig.luau) applies each field's `Profile` to its base depth before three-stud smoothing, noise and edge drifts. The front path, tire lanes, winding side path and rink carry less snow than the banks beside them. At the garden gate and the short passage behind the house, `HeightLimit` caps fresh snow after edge drifts are added. The slope starts at 0.2 studs along the seam, so clearing the previous zone exposes a passable lip. The wood store and bathhouse footprints are cut out. The rink remains part of the Backyard score. Veranda and Shed keep their own floor heights and snow depths. `KeepDrift` only limits visual amplification near buildings.

[ToolClient](../src/house/client/ToolClient.client.luau) sends `ToolClick` for taps and repeats `BlowState` with aim while held. `BlowServer` checks the character, tool, mode and request rate. It processes held tools at up to 15 ticks per second and expires a hold after 0.5 seconds without an update. Opening a game window, losing focus or releasing the control ends local use.

[Config](../src/house/replicated/SnowGame/Config.luau) defines the hotbar order, base values and upgrades. `ToolServer` gives owned tools on load and respawn and publishes `OwnedTools` and `ToolUpgrades`. Use the stable `SnowToolId` for lookups even when the displayed name changes.

| Tool | Internal ID | Operation |
| --- | --- | --- |
| Hand | `Hand` | Also works empty-handed. Tap until the Hold upgrade is bought. |
| Shovel | `Shovel` | Continuous cone cut. Hand and Shovel take nearby pile contents first, then cut fresh snow with the remaining capacity. |
| Snow Pusher | `Blower` | Creates or moves a pile. Works with a full backpack and can keep pushing over bare ground. |
| Snowblower | `Vacuum` | Cuts a strip into the backpack. `StripPreview` traces the footprint for four seconds on first equip and after upgrades. |

[ToolMotion](../src/house/replicated/SnowGame/ToolMotion.luau) starts the owner's motion on input. Other clients use the server's `SnowWorkStart` timestamp and `SnowWorking` flag on the equipped tool or, for bare hands, the character. A tap sets only the timestamp. Hold updates keep the original start time. [ToolRig](../src/house/replicated/SnowGame/ToolRig.luau) poses the R15 torso and arms around the measured grips before simulation. The Shovel and Snow Pusher have a top handle and a support grip along the shaft. Both hands share the Snowblower crossbar. Check hand contact and joint continuity on three detached R15 sizes with the [grip check](../scripts/studio-tool-grip-check.luau) in House Edit. Check network playback separately with two clients.

In first person, [ToolClearance](../src/house/replicated/SnowGame/ToolClearance.luau) frames the tool below the camera and draws it back from obstacles, including while idle. It checks the uncorrected grip with a horizontal block cast and tests the decorative hockey goal separately against its bounding box. ToolMotion applies this local adjustment to `RightGrip.C1` after the camera update and resets it on unequip. VR and scripted cameras skip the adjustment. The server’s cutting area, tool reach and pile movement stay unchanged.

After acquiring a Shovel, compare the two remaining tools at the top of Upgrades. Pinning one only changes navigation. After the first sale, Hand and Shovel users with bag space can see a teammate's name above a moving pile within 42 studs. When released, a pile with another player's snow or mixed shares keeps an unnamed pickup prompt. The suggestion requires another player, an on-screen target in the same zone and a clear path through the pile barriers. It yields to sale, manhole and shelf guidance and skips the pile already marked by the route guide.

When SideYard opens, an eligible player can try the Snowblower once at its shelf. The [server](../src/house/server/SnowGame/ToolServer.luau) requires at least two loaded participants and 20 portions of personal work (fresh cuts plus assists). The [trial clock](../src/house/server/SnowGame/VacuumTrial.luau) runs for 50 seconds from acceptance. Switching tools, respawning, leaving or losing a teammate cannot renew it. The loan is local to this match server. It permits cutting with that exact Tool but grants no ownership or upgrades. Purchasing it keeps the equipped copy until the end of the match. The regular 600 Cash price is unchanged.

`CutAim` computes direction and reach for both the server and preview. The cone or strip fades over a 1.5-stud band at the boundary, so light cuts can extend past the preview. The server checks each snow sample's zone. Standing outside a zone does not prevent reaching its active snow. Fractional cargo carries over between cuts and counts against the free space.

### Replication and rendering

- `SnowSync` sends one full buffer per field on request. Height is a byte in 0.02-stud units. Each delta record is a zero-based 16-bit index followed by one height byte. A field can have at most 65,536 samples. Changes flush after cuts and on a 0.1-second timer. If the records would take at least as many bytes as a full field, the server sends a fresh full snapshot instead. Repeated heights at the same quantized value cost no packet. This bound applies before Roblox transport compression.
- [SnowMeshClient](../src/house/client/SnowMeshClient.client.luau) ignores deltas before a field's full snapshot. It retries incomplete initial loads every three seconds, up to ten requests. The server accepts at most one full request per player every two seconds.
- A stage waits for all its fields. Locked stages use a coarser grid except on small fields. Opening the stage rebuilds it at full detail. Finished stages release their drawing. If mesh creation fails, that stage draws a shallow layer using the same snow material. Each row merges adjacent samples with the same height and weather highlight. Removing snow exposes the ground at the server grid resolution. Only affected rows rebuild. The fallback separates thin snow and frost but omits drifts and footprints.
- [SnowRelief](../src/house/replicated/SnowGame/SnowRelief.luau) adds wind ridges in world coordinates and softens a cut against its eight neighbors. The client eases height changes with a 55 ms time constant, updating the changed vertices and their immediate neighbors. `SnowVisualDepth` controls vertical exaggeration.
- Each step compresses the heel and toe along the walking direction. The depression is capped at 56% of local depth. Displaced powder forms a low rim that cannot fill a neighboring footprint. Removing the top layer erases both features, and fresh snowfall resets them.
- Each `YardSnowContacts` row holds world X and Z, radius, shade weight and an optional visual height limit in studs. Around the eight path lights and three sleds the limit eases out towards the edge. This affects the mesh only. Server snow quantities stay unchanged.
- On the Yard mesh, paired sled grooves follow the bend of the path. The client seeds a sparse depth map on the first full sync. Removing snow wears down each groove, and refilling that vertex erases it. The grooves share the snow mesh with footprints and do not change the server score or route progress.
- With [SpringThaw](studio-world.md#springthaw) installed, `Workspace.ThawSurfaceY` is the soil surface in studs. At stride 1, Yard and SideYard share their snow mesh with one vertically compressed `Meltline` child. The exposed strip follows the cut. Buried vertices sit below ground. No extra height updates or server state are needed. The driveway, backyard, coarse mesh and fallback strips skip this pass.
- [Snowline](studio-world.md#snowline) supplies `SCS Wind Powder` for the base mesh and fallback strips. Keep `TextureID` empty on the base. At full detail, `Imprints` shares the same `EditableMesh` and draws only the paths and tire treads from a transparent atlas. If the material is absent at startup, the client uses `SCS Fresh Powder` and the two [original images](studio-world.md#свет-и-материалы).
- [SnowEdge](../src/house/replicated/SnowGame/SnowEdge.luau) splits cells along the cut into four triangles around their mean height. The main field of each detailed stage reserves up to 1,280 extra triangles for 640 cells. When the pool fills, additional cells keep their original two triangles. Coarse stages and strips skip this detail. Footprints and edge smoothing do not affect snow volume or score.
- `CutSurface` samples the drawn triangle using cached vertex heights. This keeps guides, shovel clumps and particle effects aligned on steep cuts. Run the [surface check](../scripts/studio-snow-surface-check.luau) for an isolated test of sampling, print and rim removal, atlas mapping and the edge budget.

## Piles, deposits and credit

`PusherId` identifies the active pusher. Two players cannot steer the same pile or merge separately controlled piles. Releasing it allows handoff, and a teammate can scoop from it while it moves. `PileServer` moves piles forward, merges nearby piles and preserves the source zone and cutter of each share. `PileClient` smooths remote piles and predicts the local pusher's pile near the scraper. The mound widens as it moves or grows, then settles with its base on the ground. Its forward edges shed powder at the local snow height. Reduced motion disables this deformation and spray. The server decides the position used for scoring and delivery.

`ZoneConfig.groundAt` returns the highest floor at a shared field edge. The pile, cleanup target, pickup and airborne chunks follow the floor under the pile center. For the [height check](../scripts/studio-pile-height-check.luau), use a solo House TestSave server with no piles. Repeat with `DebugSnowBlocks`. Inspect the same spots on the client before and after shoveling. The server check measures placement and pickup only.

[PilePath](../src/house/replicated/SnowGame/PilePath.luau) checks the entire movement segment in the horizontal plane. Both sides use the replicated `SnowPileBarrier` tag. The server tags snow blockers, solid fences, house and tool shed walls, the parked car and the late receiver. A pile stops at first contact with a box or cylinder, accounting for its radius. It can slide along the edge or retreat as it grows. Grabbing, merging and scooping require a clear line. Opening a gate removes its collision. When the car leaves, the server removes the car and `UnderCar` barrier tags while retaining the snow mask.

| State | Meaning |
| --- | --- |
| `Score` and `TeamSnow` | Field progress comes from removed height, including automatic cleanup. At the end `TeamSnow` reports the sum of whole personal cut credits, retaining departed players' work and excluding repeat pickup. |
| `SnowCut` | Fresh snow cut by a player. Scooping an existing pile never raises the cut record again. |
| `MatchAssisted` and `TeamAssisted` | Whole portions delivered from other players' pile shares, counted per helper and summed across helpers. Partial pickup consumes the shares proportionally and credits help to the original zones. The team total survives departures and does not increase when counters return from cache. |
| `SnowCollected` and `SnowSold` | Cargo collected and sold. Melting a pile on a manhole counts toward both, even without carrying it. |

[MelterServer](../src/house/server/SnowGame/MelterServer.server.luau) tests the character root inside the front `Snowmelter.SellZone` or the later `LateSnowDrop`. The latter exists while SideYard is active or finished. In the passage behind the tool shed, [Guidance](../src/house/replicated/SnowGame/Guidance.luau) considers the open side wicket when choosing the shorter return to a melter. See [Cash payouts](progression.md#cash-payouts) for the shared cooldown and AutoSell rules. At the end of a match, `MatchServer` records the final load in `MatchEndSold` so a forced sale cannot advance the onboarding sale counter.

After paying for a physical delivery, `MelterServer` sends all clients [`MelterBatch(receiver, origin, amount)`](../src/house/replicated/SnowGame/Remotes/MelterBatch.model.json) with the receiving zone, character root position and amount of snow. Manhole payouts, AutoSell outside the zones and end-of-match sales trigger no batch.

[MelterClient](../src/house/client/MelterClient.client.luau) starts the animation and spatial audio only on the machine named by `MelterBatch`. The front melter waits `Config.MelterTossTime` for the clumps that [ShovelChunksClient](../src/house/client/ShovelChunksClient.client.luau) tosses into its hopper. The side melter starts immediately. Both move the gauge needle, release steam and turn the valve. Water runs into the pan, ripples spread and two final drops fall. Deliveries before shutoff extend the flow without restarting the stream recording. The firebox uses static glowing coals from [DrainWorks](art.md#плавилки). Reduced motion skips the toss and its delay, keeps the smooth gauge movement and steady stream, and plays all machine sounds except the drips.

[PileServer](../src/house/server/SnowGame/PileServer.luau) pays the active pusher at any of the four manholes when the lid's zone is unlocked and the pile has a clear line to its center. The trigger distance is the lid radius plus half the pile radius. Yard has two lids, SideYard and Backyard one each. Driveway has none.

Buying a tool requires its shed prompt. Tool upgrades use `BuyToolUpgrade`. Backpack upgrades use `BuyUpgrade` or the stall prompt. A journal target only affects guidance. [Progression](progression.md) covers costs, rewards and server checks.

## Optional objectives

### Paths and the car

[Routes](../src/house/replicated/SnowGame/Routes.luau) defines a winding front path from the street to the porch and twin tire tracks from the parked car to the street. The front path samples 73 rows from Z 30 to −42. `Routes.offset` shifts each row by up to two studs along X. The snow profile, client hints, clearance checks and pile tests use the same bend. The branch to the tool shed is a visual shortcut and carries no route credit. [RouteProgress](../src/house/server/SnowGame/RouteProgress.luau) evaluates the first field of each route zone in three sections. Every sampled point in a row must be at or below 0.16 studs of server depth. A pile in the corridor can still block a section.

- `RouteMask` is a three-bit field. A value of 7 completes the route once. `RoutePercent` uses cleared rows and stays below 100 until the mask is complete. `RouteGap` and `RoutePile` drive the next marker.
- Yard's nine `RoutePatches` bits run from the garden gate to the porch. A blocking pile clears its bit until removed. The first Yard score warms the entrance lamps. Each short stretch builds up the light, with one spatial cue on its first clearance. Steady full light follows the original three sections. A late arrival sees the current light levels without replaying previous cues.
- Driveway's `RouteLanes` stores the cleared fraction for each wheel in a Vector2 (house side first, fence side second). Both rows can show 100% while a pile still blocks departure. The ticket then calls out the obstruction. The server still checks both tracks across each row and checks piles in the entire corridor. Run [the route fixtures](../scripts/studio-route-check.luau) to verify these distinctions.
- In Full, a profile with a previous qualifying full finish enables `Workspace.PorchShortcut` for the crew. Completing the Yard path while stage 1 is active can open Driveway early. SideYard still waits for all open work. On Departure the [two routes are required](#house-orders) regardless of past finishes.
- Finishing the tire tracks starts [DrivewayExit](../src/house/server/SnowGame/DrivewayExit.luau). It opens the street gate and sets `DepartureAt`. After the two-second warning the collider switches off. [DrivewayClient](../src/house/client/DrivewayClient.client.luau) follows [DrivePath](../src/house/replicated/SnowGame/DrivePath.luau) while the server schedules removal of the vehicle.
- The wagon's rear axle follows a quarter circle of radius 16.5 studs onto the street, heading toward +X at Z = 49.4. The front wheels steer up to 16°. Each wheel's rotation comes from its own travel distance and its `Rest` transform, so a vehicle that streams in during the turn picks up at the correct angle.
- At completion the server records route credit for players present with at least one portion of work in that zone. `RewardLightsClient` reads the route masks in front and the Backyard score in 20% increments up to 80%. The 18 festoon bulbs use orders 5–22 with three lamps behind the net lighting early for an open lane. `BackyardLights` handles the final fence display.
- [RinkLane](../src/house/server/SnowGame/RinkLane.luau) checks the strip from the faceoff spot to the back of the net, including piles. Clear the lane, then use the puck prompt for one shared shot. The server checks the strip again and sends the shot time. [RinkClient](../src/house/client/RinkClient.client.luau) animates the slide and rebound on each client. The shot has no gate, payout or timer effect. Desktop results show the local rink and the puck if scored. The original stamp remains if the geometry hasn't streamed in.
- [RinkGlints](../src/house/client/RinkGlints.client.luau) projects lit festoon bulbs onto the [Skate](studio-world.md#skate) ice. Each streak follows the ray from the camera to a mirrored bulb and fades within the shoreline. No reflections are allocated while the festoon is dark. Removing the streamed surface drops the effects. The glacier tint and blade cuts remain visible in Edit.

### Weather

On Full, [WeatherRound](../src/house/server/SnowGame/WeatherRound.luau) schedules up to three team jobs, one at a time. Yard gets either Thaw (circle) or Gust (lane). Driveway or SideYard gets the other. Backyard gets Aurora, a trail of up to three targets sharing one deadline.

The scheduler skips a job if the zone has reached 78% at selection. It samples available snow, caps each goal at 52% of the remaining volume in the target, in whole portions, and requires at least three. Only new cuts inside the mask count. The chain can finish early when no viable next target remains. Success raises the team's cut rate to 1.5× for 45 seconds. It leaves payouts per portion and pile pickup rates unchanged. Expiry never delays a gate.

`Workspace.SnowEvent` stores the current snapshot for joining players. `Weather.points` supplies the shared mask. `WeatherHudClient` shows the job. [WeatherTarget](../src/house/replicated/SnowGame/WeatherTarget.luau) draws a bright edge over a darker border for Aurora. Both snow renderers blend 16% of its target colour into the snow, compared with 48% for Thaw and Gust.

[WeatherClient](../src/house/client/WeatherClient.client.luau) changes the local light and snow colour. [AuroraSky](../src/house/replicated/SnowGame/AuroraSky.luau) prepares the [night panorama](art.md#сияние-в-house) when Backyard opens. During the six-second transition [SkyBlend](../src/house/replicated/SnowGame/SkyBlend.luau) fades in the night panorama behind the valley. The six native `WinterSky` faces switch while the overlay is opaque and atmospheric scattering is at its minimum. The orientation stays fixed. The same transition runs backwards on exit and can reverse partway. The overlay leaves Workspace and releases its render connection at either endpoint.

Eight local, unlit `SurfaceGui` ribbons use the same `Threads` image. The client preloads it as an `ImageLabel`. In Studio a `Beam` requested a missing texture representation even when content fetch ultimately reported success. The surfaces drift independently and follow camera position, with collision, queries and shadows disabled. The panorama works independently of the filament texture. Reduced motion skips the blend, moving filaments and particles above the target.

Each new target brightens the filaments without restarting the sky or replaying the bell. [Soundscape](../src/shared/replicated/Ui/Soundscape.luau) softens the wind and plays the tail of the zone bell at entry and exit. The sky persists through the bonus. When the event clears or the match ends, the client removes the ribbon surfaces, disconnects their render callback and restores the original sky, atmosphere, lighting, snowfall and wind.

### Finds

[FindServer](../src/house/server/SnowGame/FindServer.luau) places buried finds in each selected zone's first field. Cutting a sample to zero triggers its find. Final cleanup claims anything remaining.

| Find | Behavior |
| --- | --- |
| Ice | Goes straight into cargo, even beyond capacity or when using the Snow Pusher. |
| Golden snowflake | Spawns in Driveway or SideYard on a successful roll. A nearby cut reveals the tilted mesh. A direct final cut briefly lifts a copy for the finder unless reduced motion is enabled. Zone cleanup also grants the find. |
| Lost item | A direct digger qualifies immediately. Other players qualify at one portion of work in that zone, including later helpers. Automatic cleanup only uses the work threshold. Each eligible user can claim that instance once. |
| Gnome | Rests at one random hiding spot. The client lifts its face above deep snow and settles it back as snow clears. The server checks distance at the original spot. `GnomeFound` keeps the local prompt off across streaming and respawns. |

[FindVisuals](../src/house/replicated/SnowGame/FindVisuals.luau) places the centred meshes, compensates for the raised rink and paving, and excludes the high rim of the pond. Ice and exposed gold use the `SnowCrystal` tag. The client samples `CutSurface` every 0.1 seconds to align them with the active layer. Each lost item stays transparent on the server. An eligible client shows the mesh and a small marker that hides near pickup range.

`FindClient` handles local prompts on `SharedLostFind` objects and displays `FindEvent` feedback. A missing `Eligible_<userId>` attribute means locked and false means claimed. A true flag allows a first-time pickup. Full draws up to two different regular items without replacement. [Collection clues](progression.md#collection-clues) can adapt those draws for missing items. Before the final stage payout the server collects revealed, eligible new items for players still present. Duplicate Cash and the gnome still require pickup. Owners of a shared item can collect a duplicate only until `DuplicatePaid` is set for that instance. [Finds](../src/house/replicated/SnowGame/Finds.luau) holds item IDs, rarity weights and spawn parameters. Retain existing item IDs in saved collections.

## Player guidance and controls

Tap a patch in Career to pin a personal goal for this session. Tap it again to clear the pin. The client keeps `CareerFocus` across Lobby and House transfers with the teleport setting `SCS.CareerFocus.v1`. The pin changes guidance only. It never switches the crew's order, writes a profile or awards progress. [Career.personalGoal](../src/shared/replicated/Career.luau) suggests an available milestone when the pin cannot advance on this order. A placed collection clue can direct the player to a specific zone on Full.

[OnboardingServer](../src/house/server/SnowGame/OnboardingServer.server.luau) polls [Onboarding](../src/house/server/SnowGame/Onboarding.luau) every quarter second. Collect five portions, sell five, buy the Shovel, clear Veranda, upgrade the backpack, then clear Shed and Yard. The saved step is positional, so append new tasks at the end. Collection and sale counters measure gains since the current step started. Equipment and zone checks can recognize conditions the player or crew already met.

Each poll awards consecutive completed steps up to the first unmet condition. The HUD combines rewards during the stamp animation. Full and Departure run one final check before paying out and closing the match. Departure can leave Shed and Yard unfinished. The automatic sale at match end pays Cash and counts toward results and career sales. It leaves the Sell task unchanged. Purchases with match Cash close when play ends.

Run [the offline regression checks](../scripts/check-house-onboarding.ps1) with `pwsh -File scripts/check-house-onboarding.ps1 -Luau <path-to-luau>`. These use simulated players, a match clock and the real poll loop. For the [late purchase check](../scripts/studio-finished-purchases-check.luau), finish solo House TestSave with `StartCash = 1000`, an available backpack upgrade, enough Cash and no Hold upgrade. Run it on the client after the final sale. It requests both upgrades and checks that the server rejected them.

Hold costs 6 Cash. If bought before the Shovel in the same match, that amount counts toward the 68 Cash price. The journal and shelf reflect the 62 Cash price. The Full task card shows the remaining Cash and reveals the shovel illustration as the gap closes. A player with 8 Cash still needs 60 immediately after buying Hold. The server checks its own upgrade levels at purchase and equips the new Shovel when the player's hands are empty.

[GameHudClient](../src/house/client/GameHudClient.client.luau) shows the task, bag, timer and Cash. Full shows the local zone percentage. Departure tracks both the path and the porch, then each tire track. The five journal pages cover the crew and tasks, upgrades, collection, career and tips. Both places mount `CareerPanel` and use the same published profile. The lobby also provides entry to the calendar, permanent upgrades, shop and invite flow.

| House action | Keyboard or mouse | Controller |
| --- | --- | --- |
| Use tool | Left mouse | R2 |
| Journal | Tab | Y |
| Shop | B | L2 |

Touch players use `ToolTouchGui.UseGroup.UseTool` and the HUD buttons. [Guidance](../src/house/replicated/SnowGame/Guidance.luau) supplies the current equipment goal and selects a melter using the gates and approach distances. [SellPointerClient](../src/house/client/SellPointerClient.client.luau) first looks for the nearest lid in the pushed pile's own unlocked zone, then considers a deposit or shelf. The pointer shows a deposit when the player carries enough snow to finish the active sale task, unless the backpack is full and AutoSell is enabled. Only manual sales use the 90% capacity reminder. The first gesture follows preferred input. An affordable shelf tool can appear as a secondary suggestion during zone work. Piles, last patches and explicit goals take priority.

## Presentation and sound

- [Ui](../src/shared/replicated/Ui/init.luau) owns Builder Sans styles, icon mappings, cards, toasts and windows. `Ui.window` chooses among the layouts supplied by its caller and refits on viewport changes. A portrait layout is optional. `Ui.Motion` checks the player's reduced motion preference. See [artwork sources](../assets/ui/) for the illustrated sets.
- Nearby players receive `BlowParticles` after a successful cut. The fourth argument measures contact with the layer before removal. A grazing cut below a quarter of the centre rate contributes proportionally less. [CutFeedback](../src/house/replicated/SnowGame/CutFeedback.luau) accounts for contact width and falls back to the local floor under each sample when depth is unavailable. The backpack gauge includes replicated fractional snow. Its count, full cue and sale still use whole portions.
- `SnowParticles` varies the hand scoop and the Snowblower discharge with contact. The sustained stream stops after 115 ms without another cut. `ShovelChunksClient` reuses pooled meshes and falls back to spheres. On the full effects path the shovel checks the surface again before a clump lands. Each shovel keeps the weight of its own impact for the following throw. Only the owner feels the camera impulse.
- `ToolSfxClient` combines local hold state with cut and pile feedback. The Snowblower motor follows the hold while the auger responds to loaded cuts. `ToolUse` expires stale local audio holds after 0.3 seconds. Lite effects apply on touch devices without a keyboard and at manually selected graphics levels 1–3.
- [Soundscape](../src/shared/replicated/Ui/Soundscape.luau) mixes interface cues and wind through `SoundService.WinterAudio`. Modal windows lower the tool groups. Losing window focus mutes the mix. `SnowfallClient` scales camera-local snowfall with frame rate. Each place stores its baseline lighting in Studio.
- [YardAudio](../src/shared/replicated/YardAudio.luau) routes local emitters through one listener on the camera into the same mix. House uses gate, falling snow, car engine, tires, puck and net effects. In Lobby the train follows the bridge and fades at the tunnels. The module lists the Creator Store recording IDs beside the cue names.
- Each melter has its own `Load` and `Pressure` at the hopper, `Valve` at the handwheel and `Stream` and `Drip` at the pan. [GameHudClient](../src/house/client/GameHudClient.client.luau) plays the separate `sale` cue only for the seller when `SnowSold` rises during play, including AutoSell.

### Localization

Use [Locale](../src/shared/replicated/Locale/init.luau) and [Strings](../src/shared/replicated/Locale/Strings.luau) for both places. Clients call `Locale.t`. Servers use `Locale.forPlayer` for a specific recipient. The first two characters of `Player.LocaleId` select the language, with English fallback. Keep `{name}` placeholders consistent between translations. Missing keys warn once and display the key.

`LocaleClient` watches the `Localized` tag. Labels use `LocaleKey` and optional JSON `LocaleArgs`. Prompts use `LocaleAction` and `LocaleObject`. The client also localizes tool names from the tool ID. The front melter streams with its localized print.

[ToolShopClient](../src/house/client/ToolShopClient.client.luau) updates four `PricePrompt` displays for the current player. [WorldUi.pricePrint](../src/house/replicated/SnowGame/WorldUi.luau) lays out the name and price on each enamel face. Tool prices remain visible after purchase. The note beside the price shows ownership first, then an available trial, then Buy if affordable. Otherwise the price stands alone. The backpack counter shows the next capacity gain and price until the last upgrade, then total capacity and MAXED OUT.

## Results and replay

[PlayerPresence](../src/shared/server/PlayerPresence.luau) handles existing and incoming players in both places. The first player whose `Presence` reaches `Connected` starts the House clock. Loading clients do not hold up the vote. Players who connect during voting may still choose. After it closes they return to Lobby.

When the [order](#house-orders) finishes, `MatchServer` captures the score and finish time. On Full every zone must finish, and the light sequence has a two-second lead before `ResultsAt`. On Departure the reveal waits until both two seconds after the finish and 5.5 seconds after `DepartureAt` so the car can leave. Players can choose early. `ReturnCountdown` allows 20 seconds after the reveal and can close sooner when everyone decides.

On Departure the camera follows the car until the reveal or until the player opens results. Reduced motion skips the delay. VR and existing scripted cameras keep their view. On desktop, [ShiftPhoto](../src/house/replicated/SnowGame/ShiftPhoto.luau) builds the results postcard from the departing wagon or the rink on Full. If the scene has not streamed in, the chalet illustration stays in place.

`PileHandoff` gives the helper and connected authors of delivered shares a short acknowledgement even on a fractional pickup or a manhole delivery. Each recipient has a four-second cooldown. The journal and results show cuts and assistance separately. Adding them would count some snow twice.

`MatchAction` accepts replay votes and cancellations during the choice period. An explicit Lobby request starts that player's transfer immediately. Remaining replay voters share one destination and undecided players return to Lobby. `MatchEndClient` itemizes Cash, explains what carries over and suggests a personal milestone or permanent upgrade. A teammate's vote invites the player to repeat the order. A conflicting pinned goal keeps the suggestion to switch orders in Lobby until the player votes.

The denominator counts distinct players offered replay (`ReplayOfferedTotal`), including anyone who has left. The live vote count excludes withdrawn votes. `FinalReplayVotes` freezes the decision at close, including zero. A choice, a pending write, a failed write and a confirmed save have distinct states. None proves arrival. See [the closed replay rehearsal](closed-replay.md).

[CrewReplay](../src/house/server/SnowGame/CrewReplay.luau) locks each destination before saving. If a profile is still loading, only that player waits for `leaderstats`. Leaving cancels the pending transfer. A failed save can retry only the same destination, including the original replay reservation and order. See [rejoins and exits](progression.md#rejoins-and-exits) for transfer and recovery rules.
