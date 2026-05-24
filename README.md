# Roblox Obby (Rojo MVP)

A complete, code-only Roblox obby built as a [Rojo](https://rojo.space) project.
No `.rbxl` / `.rbxlx` files — everything (parts, GUI, gameplay) is generated at
runtime from Luau, so the repo is fully diff-friendly.

## Features

- 10 procedurally-built stages with distinct mechanics
  - Path / Moving / Disappearing / Spinning / Kill-tile platforms
  - Pulsing laser stripes (timing jumps)
  - Speed pads + Jump pads
  - Per-stage checkpoint, plus a final Finish zone
- Checkpoint respawn (drowning, falling into void, touching a kill part)
- `leaderstats` with **Stage**, **Coins**, **Wins** (Roblox default leaderboard)
- Coin rewards on every checkpoint + finish bonus, with a Win multiplier on replays
- HUD with stage / coins / wins counters and a notification toast
- Coin **Shop**: Speed Boost, Jump Boost, Double Coins, permanent Rainbow Trail
- **Donate / Robux** menu: Skip Stage, Donate 5 / 25 / 100, Speed Coil, Gravity Coil, VIP
- Persistent player data via `DataStoreService` (with auto-save + bind-to-close)
- Server-authoritative purchases (clients cannot grant themselves coins/items)
- Clean service / controller layout under `src/`, designed to grow

## Project layout

```
default.project.json
src/
  ReplicatedStorage/Shared/
    Config.luau          -- all tuning, stage list, shop & monetization IDs
    Remotes.luau         -- single registry of RemoteEvents/RemoteFunctions
    Types.luau           -- shared Luau type exports
  ServerScriptService/
    Main.server.luau     -- bootstraps and wires services
    Services/
      PlayerDataService.luau    -- leaderstats, persistence, boost state
      CheckpointService.luau    -- checkpoint/kill/finish wiring, respawns
      ObbyService.luau          -- procedurally builds the world
      ShopService.luau          -- coin-shop purchases (server authoritative)
      DonationService.luau      -- Dev Products + Game Passes via MarketplaceService
  StarterPlayer/StarterPlayerScripts/
    Client.client.luau   -- client bootstrap
    Controllers/
      UIController.luau       -- builds the HUD, listens to data updates
      ShopController.luau     -- shop & donate modals, purchase flow
      EffectsController.luau  -- client polish (Trail attachment, etc.)
  StarterGui/
    ObbyGui/                  -- ScreenGui (populated at runtime)
  Workspace/
    Obby/                     -- empty Folder; ObbyService fills it on startup
```

---

## Prerequisites

You need three things on your machine:

1. **Rojo CLI** — syncs the file tree into Roblox Studio.
2. **Roblox Studio** — the editor that runs the game.
3. **Rojo Studio plugin** — the connector inside Studio.

### Install the Rojo CLI

Pick whichever is easiest for your platform:

| Platform | Command |
| --- | --- |
| **Foreman** (recommended) | Install [Foreman](https://github.com/Roblox/foreman), then `foreman install` after copying the sample `foreman.toml` below. |
| **Aftman** | Same idea, with [`aftman`](https://github.com/LPGhatguy/aftman). |
| **Rust / Cargo** | `cargo install rojo` |
| **macOS (Homebrew)** | `brew install rojo` |
| **Windows (Scoop)** | `scoop install rojo` |
| **Manual** | Download a prebuilt binary from the [Rojo releases page](https://github.com/rojo-rbx/rojo/releases) and put it on your `PATH`. |

> Tested against Rojo **7.x**. Any 7.x version should work — the `default.project.json` uses only stable schema features.

Verify it works:

```bash
rojo --version
```

### Install the Rojo Studio plugin

Open Roblox Studio → **Plugins** tab → **Plugins Folder** → drop in the plugin
from the [Rojo releases page](https://github.com/rojo-rbx/rojo/releases)
(`Plugin.rbxm`), or run `rojo plugin install` from the CLI.

---

## Running the project

From the repo root:

```bash
rojo serve
```

You should see something like:

```
Rojo server listening on port 34872
```

In Roblox Studio:

1. Create or open a new baseplate place (any blank place is fine).
2. Open the **Rojo** plugin panel (top toolbar after install).
3. Click **Connect** (defaults to `localhost:34872` — match the port from `rojo serve`).
4. The tree under your DataModel will fill with the modules from `src/`.
5. Press **Play** (F5) — the obby builds itself and you spawn at Stage 1.

While the server is running, every save in your editor is hot-pushed into Studio.

---

## How to verify the obby works

Inside Studio after pressing **Play**:

1. The character should spawn on a green **SpawnLocation** labeled `Stage 1`.
2. The HUD at the top shows **STAGE / COINS / WINS**. Side buttons: **Shop**, **Donate**, **Skip Stage**.
3. Touching each next checkpoint should:
   - bump the `Stage` leaderboard value,
   - award coins (toast appears: "Stage N reached! +25 coins"),
   - become your new respawn anchor when you die.
4. Touching a red laser or a red kill tile kills you instantly. You respawn on your last checkpoint, not at Stage 1.
5. Falling off the world kills you the same way (void at Y < −100).
6. Yellow speed pads double your walk speed for 2 seconds. Cyan jump pads launch you upward.
7. Spinning red arms knock you off — they're tagged as kill parts.
8. The Finish (gold) increments **Wins** and gives a bonus, then puts you back at Stage 1.
9. Open the **Shop** → buy Speed Boost with coins → your walk speed visibly increases for 60s. Buy the Rainbow Trail → a colorful trail follows you across deaths.
10. Open **Donate** → the Robux buttons currently surface a “not published yet” toast (because all monetization IDs in `Config.luau` are placeholders). The rest of the flow is wired.

---

## Plugging in real Robux monetization

Open `src/ReplicatedStorage/Shared/Config.luau` and find the two tables:

- `Config.DevProducts.*.ProductId = 0` — replace each `0` with the numeric **Developer Product ID** from your Roblox Creator Dashboard.
- `Config.GamePasses.*.PassId = 0` — replace each `0` with the numeric **Game Pass ID**.

Each line is marked with a `-- TODO: replace with real ...` comment. No other code changes are required: `ShopService`, `DonationService`, and the `MarketplaceService.ProcessReceipt` handler already route through these IDs.

> The dashboard URLs that show these numbers are
> `https://create.roblox.com/dashboard/creations/experiences/<EXP_ID>/monetization/...`

### Enabling Studio Data Stores

Roblox blocks `DataStoreService` in Studio by default. To test save/load locally:

1. **Game Settings** → **Security** → enable **Enable Studio Access to API Services**.
2. Re-press **Play**. Coins, Stage, Wins will now persist across sessions.

In production (published place) Data Stores just work.

---

## Tweaking the obby

- Add or rearrange stages by editing `Config.Stages` in `Config.luau`. Each
  entry has a `name` and an `obstacles` array. Obstacle types are the keys
  of the `Obstacles` table in `src/ServerScriptService/Services/ObbyService.luau`
  (`Path`, `MovingPlatforms`, `DisappearingPath`, `SpeedPads`, `JumpPads`,
  `Lasers`, `Spinners`, `KillTiles`). Adding a new mechanic means adding one
  function to that table.
- Coin rewards, walkspeed/jump multipliers, and prices live in `Config.luau`.
- The HUD style is built in `UIController.luau` — change colors / fonts there.
