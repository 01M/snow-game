# Snow Cleaning Simulator

[![Check game](https://github.com/01M/snow-game/actions/workflows/check.yml/badge.svg?branch=main)](https://github.com/01M/snow-game/actions/workflows/check.yml)

A cooperative Roblox game for one to four players. Form a crew at the depot and choose a [House order](docs/systems.md#house-orders). Clear the whole property or take a short job to get the car out. A replay keeps the same order. Cash, tools and backpack upgrades last for the match. Crystals, career progress and collections carry over.

## Project guide

| I want to… | Start here |
| --- | --- |
| Understand the match, including gates, routes, events and replay | [Game systems](docs/systems.md) |
| Measure first use, crew returns and departures | [Game analytics](docs/analytics.md) |
| Trace a payout, collection clue, career goal, save or rejoin | [Progression and persistence](docs/progression.md) |
| Locate an object in Studio or check a tool icon, material or package | [Studio world · RU](docs/studio-world.md) |
| Rebuild artwork or identify a model and its earlier versions | [Art sources and exports · RU](docs/art.md) |
| Run a safe test, review a change or prepare a release | [Development guide](CLAUDE.md) |
| Work with Codex | [Agent instructions](AGENTS.md) |
| Look up historical design decisions, audits and measurements | [Archive](docs/archive/README.md) |

## Places

Both places belong to experience `10769386775`. Open them from Roblox Studio. The complete map, terrain, lighting, storage templates and place settings live in Studio. Keep separate place backups. A clean Git checkout can build the Rojo trees but cannot restore the world on its own.

| Place | Place ID | Local port | Project | Source |
| --- | ---: | ---: | --- | --- |
| Lobby · entry point | `91608833946402` | 34872 | [lobby.project.json](lobby.project.json) | [src/lobby](src/lobby/) |
| House Map · match | `77433112786408` | 34873 | [house.project.json](house.project.json) | [src/house](src/house/) |

Both projects include [src/shared](src/shared/). [Lobby.Maps](src/lobby/replicated/Lobby/Maps.luau) lists the playable destinations. The lobby currently offers House Map.

## Run locally

Install [Rokit](https://github.com/rojo-rbx/rokit) and Roblox Studio. From the repository root, run `rokit install` to install the [pinned versions](rokit.toml). If the Rojo plugin is missing, run `rojo plugin install`.

Start one server per place, each in its own terminal. Reuse a running server when it already serves the matching project.

```powershell
rojo serve lobby.project.json
```

```powershell
rojo serve house.project.json
```

In each open place choose **Rojo → Connect** on `localhost` with the port above. Before pressing Play for a data test, follow [Saves and TestSave](CLAUDE.md#saves-and-testsave). Both places share the same test key per user.

## Verification

Run the local checks with PowerShell 7.

```powershell
pwsh -File scripts/check.ps1
```

[Check game](.github/workflows/check.yml) runs the [same checks](scripts/check.ps1) on pushes to `main`, pull requests targeting `main` and manual dispatch. StyLua checks formatting, Selene checks lint, Luau analyzes both places with fresh sourcemaps and Rojo builds both source trees into `.luau-lsp/build/`. The first run fetches the matching Roblox definitions.

Gameplay changes also need [Studio verification](CLAUDE.md#before-committing). The [pre-release guide](docs/release-check.md) covers automated multiplayer sessions, shop receipts, mobile measurements and the private playtest. Verified packages are committed and pushed to GitHub. **Only the owner publishes the Roblox places**, following the [release checklist](CLAUDE.md#roblox-release).
