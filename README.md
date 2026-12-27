# Snow Cleaning Simulator

[![Check game](https://github.com/01M/snow-game/actions/workflows/check.yml/badge.svg?branch=main)](https://github.com/01M/snow-game/actions/workflows/check.yml)

A cooperative Roblox game for up to four players. Team up in the lobby, head to a snowy house, clear its grounds, earn Cash, and upgrade your tools during the match. Permanent Crystals unlock lasting stat upgrades between matches.

## The game

Clear snow with shovels and machines, collect it in your backpack or push it into piles, then sell it for Cash. Work through the house's zones together; when the lot is clear, choose to play another round as a group or return to the lobby.

The project contains two Roblox places:

| Place | Purpose | Rojo project |
| --- | --- | --- |
| Lobby | Queues, shops, daily rewards, permanent upgrades | `lobby.project.json` |
| House Map | Cooperative snow-clearing matches | `house.project.json` |

## Project layout

```text
src/lobby/   Lobby gameplay and interface
src/house/   Match gameplay, snow, tools, and interface
src/shared/  Saves, shop, localization, analytics, and shared UI
scripts/     Local checks and Studio playtest scenarios
assets/ui/   Artwork sources and generators
docs/        System notes, Studio world, plans, and audits
blender/     Source models and exports
```

Snow is simulated as server-owned height fields and rendered on clients with EditableMesh, with a block-based fallback.

## Run locally

You need Roblox Studio, [Rokit](https://github.com/rojo-rbx/rokit), and the Rojo Studio plugin. Install the pinned project tools, then start each place in its own terminal:

```powershell
rokit install
rojo serve lobby.project.json
rojo serve house.project.json
```

In Studio, connect the Rojo plugin to `localhost` using the port shown by the server. Open the matching place from Roblox so Rojo can verify the place ID.

## Verification

After `rokit install`, run the same checks as GitHub Actions from the repository root with PowerShell 7.

```powershell
pwsh -File scripts/check.ps1
```

The script checks formatting with StyLua, runs Selene with warnings treated as failures, analyzes shared code against both Rojo sourcemaps and builds both places into `.luau-lsp/build/`. The first run downloads the matching Roblox definitions. Use `stylua src` to apply formatting locally.

[Check game](https://github.com/01M/snow-game/actions/workflows/check.yml) runs on pushes to `main`, pull requests targeting `main` and manual dispatch. Gameplay changes also require Studio Play and Output review. See [the development guide](CLAUDE.md#before-committing) for testing with isolated saves.

## Git and Roblox releases

Each verified package is committed and pushed to GitHub. The owner publishes both places manually from Studio. Rojo builds include the synced sources only. Keep separate backups of the Studio world, including Workspace, terrain and lighting.

## Project notes

- [Development guide](CLAUDE.md) — repository conventions, save testing, and release checks.
- [Game systems](docs/systems.md) — how the main systems fit together.
- [Studio world](docs/studio-world.md) — map and assets stored in the Roblox place.
- [Plans and audit](docs/) — design plans and technical review notes.

Code synced by Rojo lives in `src/`. The map, lighting, and other Studio-managed content are stored in the Roblox place and are not represented by the Rojo projects.
