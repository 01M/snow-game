# Pre-release checks

Use the [development guide](../CLAUDE.md#saves-and-testsave) before opening Play. These checks touch only test slots. Run one TestSave server at a time across **both** places. Each fresh TestSave server reseeds its participants. A local Studio session cannot establish a real cross-place handoff, platform payment or performance on physical hardware.

## Separate Studio clients

1. Open the cloud place in Edit with its matching Rojo connection. Check that the other place is idle, temporary attributes are clear and no one is editing or publishing during the test.
2. Run the following in PowerShell from the repository root. Substitute `lobby` for `house` to test the truck.

   ```powershell
   ./scripts/multiplayer/fixture.ps1 -Place house -Action Install
   ```

3. Wait for Rojo to add `ServerScriptService.CrewCheck` and `StarterPlayer.StarterPlayerScripts.CrewCheck`. Run [run.luau](../scripts/multiplayer/run.luau) in the Edit Command Bar. It uses StudioTestService and launches separate windows. Choose four clients or two for the pair test. Expect a PASS in Output and automatic removal of TestSave and TestSaveDeparture. A hang, a missing result, an unexpected warning or an unexpected disconnect needs investigation. If interrupted, stop all child sessions and verify that both Edit attributes were removed.
4. Back in Edit, remove both drivers. The helper refuses to overwrite an existing file or remove a changed file.

   ```powershell
   ./scripts/multiplayer/fixture.ps1 -Place house -Action Remove
   ```

5. Verify the two drivers are absent in Explorer and Git before building, staging or publishing. The [server](../scripts/multiplayer/CrewCheck.server.luau) and [client](../scripts/multiplayer/CrewCheck.client.luau) live outside both Rojo trees. Do not ship test commands or remotes.

| Run | Checks |
| --- | --- |
| Lobby, 4 | Board truck 03, select Departure, confirm, disconnect the owner during countdown. Check the successor and remaining time, unchanged order and a TestSave failure response at all three clients. |
| House, 2 | Departure. Verify a single payout each, vote and cancel, then opt in together. Simulate one lost response after a successful final write and one blocked write. A manual retry must target the original reservation. |
| House, 2, `pair = "split"` | Departure. One chooses Lobby, one retries a blocked save for a solo replay. Verify a 1/2 ticket and separate destinations. |
| House, 2, `pair = "disconnect"` | Departure. The only voter leaves. The remaining client times out. Verify 0/2, just one direct return, both awards and no locks. |
| House, 4 | Full. Repeat with one low contributor. Split 3 to replay and 1 to Lobby. Only qualifying players earn finishes. |

House clients dig with the Hand. The server stages a mixed pile with independent shares, splits the pickup and tests restoration via DebugRejoin. The helper previews post-sale guidance locally. Clients check the released pile marker, both acknowledgements, crew cards and the invitation. The server advances the remaining zones with DebugFinishZone and sets route masks on Departure. The tests inspect uncached test slots and observe outgoing server tickets just before TestSave stops travel. The replay receiver validates the ticket in-process. No reserved server is opened.

Run [the feedback checks](../scripts/studio-crew-feedback-check.luau) for mixed sources, marker priority, choice rendering and the final vote snapshot. In a separate TestSave Play, run [the results check](../scripts/studio-match-results-check.luau) on the client after the totals settle. Inspect text size visually on narrow screens even when `TextFits` is true.

Also run the [server checks](../CLAUDE.md#focused-checks), particularly crew, transfer, trip-seat, receipts, snow-sync and snow-surface. The [receipt audit and offline regression](progression.md#receipt-audit-and-offline-regression) explains the purchase scenarios. Keep real checkouts out of these runs.

## Frame intervals and network

Record device, viewport, rendering quality, background load and the original six network settings. For the standard 4G profile use 45 ms minimum delay, 20 ms jitter and 0.4% loss inbound, 55 ms, 30 ms and 0.5% outbound. Verify the readback and restore all six settings in Edit. Restore language and device overrides as well.

Run [studio-frame-check.luau](../scripts/studio-frame-check.luau) on a TestSave client for a 12-second sample. Record the route, tool and task being performed. Repeat a comparable run before interpreting any difference. Studio memory includes editor overhead. Frame intervals from the emulator cannot establish phone FPS. The [snow packet check](../scripts/studio-snow-sync-check.luau) compares payloads before transport compression using a synthetic burst on all configured fields. It separately verifies a sparse cut, rounding, stable snapshots and the last u16 index.

## Evidence from the release rehearsal

The Studio passes below used TestSave. Server travel stopped before `TeleportAsync`, including the fallback to Lobby after a replay failure. Zone completion was accelerated only after players had made actual cuts.

- House pair and full truck produced contributions of 20/20 and 20/20/20/1. All six final snapshots matched the work threshold and cleared their locks. Each server recovered from one deliberately lost acknowledgement. In Lobby three of four boarded players retained Departure after the owner disconnected.
- On a landscape iPhone 17 Pro preset with Russian UI and 4G simulation, the shop showed a live boost countdown, the full-job results matched 66 cut and sold, and the Lobby selector retained Departure. The same scripted vacuum route produced 860 frames with a 21.74 ms p95 before and 927 frames with an 18.23 ms p95 after. Both samples had 126 ms reported ping and zero frame intervals above 33.33 ms. The two snow fields differed slightly and the host was under other load. These observations cannot isolate a speedup or predict phone performance.
- Across nine field shapes the packet fixture used 41,915 bytes against 124,878 for the previous delta-only representation. This synthetic case includes dense replacement, full clearing and very small edits. Ordinary cuts still use sparse packets.
- With forced fallback in House, the previous surface started with 1,162 blocks. Two new starts used 546 and 537 strips. Counts vary with the shape of the remaining snow. A [client coverage comparison](../scripts/studio-snow-cover-check.luau) matched all 20,923 samples after digging. Completed stages freed the cover.
- Studio analytics printed local events. Arrival and first-cut attribution across servers was exercised with synthetic tickets. Real event delivery, reservations and behavior on physical phones remain open.

## Closed test before wider release

Use an isolated, owner-approved experience for real departures and receipts. Keep ordinary Studio and production profiles out of the test. Verify the place IDs, product ownership and save isolation for that environment before the first run. Follow [the two-person replay protocol](closed-replay.md) for shared and split choices.

- Recruit ten new players in four solos, one pair and one group of four. Include at least two physical phones, one lower-end. Record device and input changes, clipped text, frame spikes, loading, first cut and first shovel. Give no hints before the shovel and do not suggest replay.
- The initial target is eight of ten cutting within 30 seconds of gaining control and reaching the shovel unassisted. If three get stuck on the same gesture, prioritize that interaction. This small sample does not estimate long-term retention.
- Delay an invited player, disconnect and rejoin, split replay votes and repeat the job. Verify arrivals in the same server within 90 seconds of lobby departure and a fresh cut by every expected member. Investigate every unexplained separation before widening access. Compare real [analytics cohorts](analytics.md) with the observed groups.
- On both devices compare the final 5% of the lot, the time of the first machine cut, touch targets, Russian result and shop labels, the first reward, and the next lobby balance. Capture errors, device memory and sustained frame times after a full job.
- Check actual platform delivery separately with the owner. Confirm the price before a purchase, one fulfillment per receipt, behavior across reconnect and an interrupted final save, expiry and accurate messaging. Confirm pending receipts can resume. Keep match-only offers scoped to their intended jobs.

The [release checklist](../CLAUDE.md#roblox-release) stays with the owner. A green build does not publish either place.
