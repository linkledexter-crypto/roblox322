# Obby MVP (Rojo + Luau)

A Roblox obby project built as a proper Git/Rojo workspace — no `.rbxl`
binary, all gameplay code is plain Luau under `src/`. The world geometry
(stages, kill parts, lasers, moving/vanishing/spinning/speed/jump
platforms, checkpoints, finish) is built procedurally by the server at
runtime, so the entire repo stays diff-friendly.

## Features

- **8 stages** with distinct mechanics:
  basic jumps, lasers, moving platforms, vanishing tiles, spinning beams,
  speed pads, jump pads, kill-floor with safe tiles, plus a Finish pad.
- **Checkpoints** + auto-respawn at last checkpoint (saved across sessions
  via DataStoreService).
- **Kill parts / lasers** kill the player on touch.
- **Leaderstats**: `Stage`, `Coins`, `Wins`.
- **Coin rewards** on every checkpoint + finish bonus.
- **HUD**: live stats, Shop / Donate / Skip Stage / Respawn buttons,
  effect timer chips, toast notifications.
- **Coin shop**: Speed Boost, Jump Boost, Mega Speed (timed), Rainbow
  Trail (permanent).
- **Robux donate menu**: VIP / Speed Coil / Gravity Coil gamepasses,
  Skip-Stage + Donate-5/25/100 dev products. Real IDs are placeholders in
  [`Config.luau`](src/ReplicatedStorage/Shared/Config.luau).
- **Server-authoritative** purchases (the client never grants itself
  coins or effects).

---

## Repository layout

```
default.project.json
src/
  ReplicatedStorage/Shared/
    Config.luau              # all tunables + placeholder Robux IDs
    Remotes.luau             # RemoteEvent/Function registry
    Types.luau
  ServerScriptService/
    Main.server.luau         # bootstrap
    Services/
      PlayerDataService.luau # DataStore + leaderstats
      CheckpointService.luau # checkpoint registration / respawn
      ObbyService.luau       # procedurally builds Workspace.Obby
      EffectService.luau     # walk-speed / jump / trail buffs
      ShopService.luau       # coin purchases
      DonationService.luau   # Marketplace (gamepasses + dev products)
  StarterPlayer/StarterPlayerScripts/
    Client.client.luau
    Controllers/
      UIController.luau      # builds the HUD at runtime
      ShopController.luau    # Shop + Donate modals
      EffectsController.luau # effect chips
  StarterGui/ObbyGui/        # ScreenGui placeholder (UI is built at runtime)
  Workspace/Obby/            # populated procedurally at run
```

---

## Running the project

### 1. Install Rojo

Rojo syncs the files in this repository into a running Roblox Studio
session. Pick **one** of the install methods below — they all work.

**Option A — `aftman` (recommended):**
```bash
aftman add rojo-rbx/rojo
aftman install
```

**Option B — `cargo` (Rust toolchain):**
```bash
cargo install rojo --version "^7"
```

**Option C — prebuilt binary:**
Download the latest release from <https://github.com/rojo-rbx/rojo/releases>
and put the `rojo` executable on your `PATH`.

Verify the install:
```bash
rojo --version
# rojo 7.x.x
```

### 2. Install the Rojo Studio plugin

In Roblox Studio: **Plugins → Manage Plugins → Find from the Toolbox →
"Rojo"** (by `rojo-rbx`). Install it. A new "Rojo" toolbar button will
appear in Studio.

### 3. Start the Rojo server

From the root of this repository:
```bash
rojo serve
# Rojo server listening on port 34872
```

Leave that terminal running.

### 4. Connect from Roblox Studio

1. Open Roblox Studio with a **new Baseplate place** (any empty place
   works).
2. Click the **Rojo** plugin button in the toolbar.
3. Click **Connect** (address `localhost`, port `34872` — the defaults).
4. Studio's Explorer should now contain the same tree as this repo:
   `ReplicatedStorage.Shared`, `ServerScriptService.Services`,
   `StarterPlayer.StarterPlayerScripts.Controllers`,
   `StarterGui.ObbyGui`, `Workspace.Obby`, etc.

### 5. Play-test

Press **F5** (or the Play button) in Studio.

You should see:
- `[ObbyMVP] Server ready.` and `[ObbyMVP] Client ready.` in the Output.
- An obby line of platforms stretching along +X starting at the spawn.
- A HUD in the top-left (Stage/Coins/Wins) and four buttons on the
  right (Shop / Donate / Skip Stage / Respawn).
- Walking onto a checkpoint flag → toast "Checkpoint N reached!", coins
  go up, the stage counter increments, dying respawns you there.
- Touching a laser, a spinning beam, or the red kill-floor kills you.
- The Shop modal lists items priced in coins; the Donate modal lists
  gamepasses + dev products marked **(placeholder)** until you fill in
  real IDs.

---

## Wiring up real Robux IDs

After you publish the place to Roblox and create gamepasses /
developer products in the Creator Dashboard, edit
[`src/ReplicatedStorage/Shared/Config.luau`](src/ReplicatedStorage/Shared/Config.luau)
and replace each `id = 0` under `Config.Gamepasses` and
`Config.DeveloperProducts` with the real asset id. No other code changes
required.

Until those IDs are real, the Donate modal will still open and the
buttons will show a friendly "Product not configured" toast — which is
expected in Studio.

---

## Build a standalone `.rbxlx` (optional)

If you want a one-shot place file (e.g. for upload), run:
```bash
rojo build -o ObbyMVP.rbxlx
```
That file is **not** committed (see `.gitignore`); use `rojo serve` for
day-to-day iteration so saves in your editor live-reload Studio.

---

## Extending

- Add a stage by appending an entry to `Config.Stages` (and a builder in
  `ObbyService` if you invent a new `kind`).
- Add a shop item by adding an entry to `Config.ShopItems`. The shop
  catalog and item handling are fully data-driven.
- Add a donation tier by adding an entry to `Config.DeveloperProducts`
  (or `Config.Gamepasses` for one-time perks).

Everything else (leaderstats, datastore, UI, server validation,
purchase prompts) is generic and will pick the new entries up
automatically.
