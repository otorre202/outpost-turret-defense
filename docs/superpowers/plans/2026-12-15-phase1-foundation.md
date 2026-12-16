# Phase 1: Code Foundation Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Restructure Outpost Turret Defense onto the service architecture, with a persistent per-player profile, config-driven timed waves, a first-time tutorial wave, and per-player upgrades, while the current plasma gun, robots and UI keep working.

**Architecture:** Each side has one boot script, and it starts the services in `src/server/Services`. Pure logic (config formulas, phase rules, profile template) lives in ModuleScripts under `src/shared`, so it can be unit-tested in Studio Edit mode through the MCP command runner. The old `OutpostDefense.server.luau` is replaced by `PhaseService` + `DataService` + `UpgradeService`; its robot-spawning code is kept as `RobotSpawner` until Phase 3 replaces the robots. The existing client scripts (GunClient, OutpostUI, OutpostSound) stay and get small, targeted edits.

**Tech Stack:** Luau (`--!strict`), Rojo 7.7.1, Roblox Studio MCP (execute_luau, start_stop_play, get_console_output), ProfileStore (MIT, vendored), Obsidian vault, Graphify.

**Spec:** `docs/superpowers/specs/2026-12-15-outpost-game-design.md` (vault copy: `Design/2026-12-15 Outpost Game Design.md`)

## Global Constraints
- Rojo files under `D:\rojo\src` are the source of truth. Never edit Rojo-managed scripts in Studio. Naming: `.server.luau`, `.client.luau`, `.luau`.
- The server is authoritative: every client request is validated (types, phase, cost) on the server.
- Points (in-game currency) are spent **only between waves** (Intermission); Robux purchases are a later phase.
- Wave timer: 2:30 at wave 1, +10 s per wave, capped at 5:00; spawning stops at 75% of the timer; at 0:00 surviving enemies retreat.
- Enemy level = wave + floor(CareerPower / 10). Co-op (2 players): budget ×1.6, health ×1.25.
- Milestones: every 5 waves a points bonus + an ammo refill; every 10 waves a 25% chance of a free Strafing Run; every 25 waves a free Bombing Run.
- Wave-survive reward = 50 + 15 × wave points. Kill rewards: trooper 10, heavy 25, tank 60, dropship 120.
- Armor max = 50 + 20 × durability level, capped at 150 (level 5). Health refills to full after each survived wave.
- On defeat only the run wave count resets; everything owned is kept.
- Max 2 players per server.
- Data: one session-locked profile per player (ProfileStore); never two writers to one player's data.
- Before any task: read `Knowledge/Pre-Flight Checklist.md` (Rojo section). After the phase: log bugs and wins in the vault.

## Review Focus
1. **The player leaves mid-wave and rejoins:** expect them to resume from the last *intermission* wave number, with no points lost or doubled.
2. **The DataStore is unavailable in Studio (API access off) or ProfileStore fails to load:** expect the player to be kicked with a clear message, never to play on a blank profile that then overwrites real data.
3. **Upgrade or start-wave requests are spammed during a wave:** expect them to be rejected server-side with one notice, and no points spent.
4. **Legacy players (OutpostPlayerState_v1 data):** expect their old Salvage to become Points exactly once, even across repeated joins.
5. **Two players, one leaves during Intermission while the other is Ready:** expect the wave to start for the remaining player without waiting forever.

---

## File Structure
| File | Responsibility |
|---|---|
| `default.project.json` | maps the new folders; removes the `OutpostDefense` mapping |
| `src/server/Boot.server.luau` | requires every module in `Services`, calls `Init` then `Start` |
| `src/server/Services/DataService.luau` | profile load/release, mirrors profile fields to player attributes, legacy import |
| `src/server/Services/UpgradeService.luau` | per-player weapon upgrade purchases (points, Intermission only) |
| `src/server/Services/PhaseService.luau` | phases, wave timer, readiness, Core health, rewards, defeat |
| `src/server/Services/RobotSpawner.luau` | the current robot spawn/route/attack code, moved out of OutpostDefense |
| `src/shared/Config/GameConfig.luau` | every number above as pure functions |
| `src/shared/Config/Progression.luau` | XP and level math |
| `src/shared/Data/ProfileTemplate.luau` | the profile shape, reconcile, legacy migration |
| `src/shared/Rules/PhaseRules.luau` | pure phase/readiness/Core damage rules |
| `src/shared/Net.luau` | code-created remotes in `ReplicatedStorage.Remotes`, validation, rate limits |
| `src/shared/Packages/ProfileStore.luau` | vendored ProfileStore (MIT) |
| `src/tests/TestRunner.luau` + `src/tests/*.spec.luau` | tiny spec runner, run in Edit through MCP |
| edits | `OutpostGunnery.server.luau`, `GunClient.client.luau`, `OutpostUI.client.luau` (levels from the player, not GameState; Salvage→Points, Points→Score) |

Existing modules stay at their current `ReplicatedStorage` paths (GunneryConfig, GunRig, GunReload, UIHelpers, GameAudio) so no `WaitForChild` paths break.

---

### Task 1: Layout, boot script and test runner

**Files:**
- Modify: `default.project.json`
- Create: `src/server/Boot.server.luau`, `src/server/Services/` (folder), `src/shared/` subfolders, `src/tests/TestRunner.luau`, `src/tests/Sanity.spec.luau`

**Interfaces:**
- Produces: `TestRunner.runAll(folder: Instance?): string`, which runs every `*.spec` ModuleScript under `folder` (default `ServerStorage.Tests`) and returns a summary whose last line is `PASS n` or `FAIL n/m`. A spec module returns `{ [testName]: (t: T) -> () }` with `t.eq(actual, expected, msg?)`, `t.ok(cond, msg?)`, `t.near(a, b, eps, msg?)`.
- Produces: `Boot` behaviour: each `Services` module may export `Init(self)`, `Start(self)` and `Priority: number?` (higher boots first). The boot prints `[Boot] <n> services started`.

- [ ] **Step 1: Map the folders.** In `default.project.json`:
  - `ServerScriptService.Server` → `src/server` (holds `Boot.server.luau` and `Services/`);
  - `ReplicatedStorage.Shared` → `src/shared` (new folder, alongside the existing root modules);
  - `ServerStorage.Tests` → `src/tests`;
  - remove the separate `OutpostDefense` and `OutpostGunnery` mappings; both files are already in `src/server`, so they now sit inside `Server` (OutpostDefense is deleted in Task 6).
  - Delete the unused `init.server.luau` and `init.client.luau` "Hello" stubs and `src/shared/Hello.luau`.
- [ ] **Step 2: Write `Sanity.spec.luau`** with one passing test (`t.eq(1 + 1, 2)`) and one test asserting `t.near(0.1 + 0.2, 0.3, 1e-9)`.
- [ ] **Step 3: Implement `TestRunner.runAll`.** Require `module:Clone()` so the MCP command runner's module cache never serves stale code (Knowledge BUG-015). Each test runs in `pcall`; a failure records the name and the message.
- [ ] **Step 4: Implement `Boot.server.luau`** from the roblox-game-architecture skill's `templates/Boot.luau` (pcall per phase, warns with the service name).
- [ ] **Step 5: Verify.** With Rojo serving, MCP `execute_luau` (Edit): `return require(game.ServerStorage.Tests.TestRunner).runAll()`. Expected: last line `PASS 2`. Check in the Explorer that `ServerScriptService.OutpostDefense` is gone and `Server.Boot` exists, and that no duplicate scripts are present (BUG-014).
- [ ] **Step 6: Commit** (user, VS Code Source Control): `phase1: service layout, boot script, test runner`

### Task 2: GameConfig and Progression (pure numbers)

**Files:**
- Create: `src/shared/Config/GameConfig.luau`, `src/shared/Config/Progression.luau`
- Test: `src/tests/GameConfig.spec.luau`, `src/tests/Progression.spec.luau`

**Interfaces:**
- Produces (GameConfig):
  - `waveDuration(wave: number): number` (seconds);
  - `spawnCutoff(wave: number): number`;
  - `enemyLevel(wave: number, careerPower: number): number`;
  - `coopScale(playerCount: number): {budget: number, health: number}`;
  - `waveSurviveReward(wave: number): number`;
  - `KILL_REWARD: {Trooper: number, Heavy: number, Tank: number, Dropship: number}`;
  - `milestone(wave: number): {bonusPoints: number, ammoRefill: boolean, strafeChance: number, bombingRun: boolean}`;
  - `armorMax(level: number): number`;
  - `TUTORIAL_CORE_FLOOR = 50`;
  - `MAX_PLAYERS = 2`.
- Produces (Progression):
  - `xpToNext(level: number): number`;
  - `addXP(level: number, xp: number, gain: number): (number, number)`, returning the new level and the leftover xp.

- [ ] **Step 1: Write the failing tests.**
```lua
waveDuration:  eq(waveDuration(1),150) eq(waveDuration(5),190) eq(waveDuration(16),300) eq(waveDuration(40),300)
spawnCutoff:   eq(spawnCutoff(1),112.5)
enemyLevel:    eq(enemyLevel(3,0),3) eq(enemyLevel(3,25),5)
coopScale:     eq(coopScale(1).budget,1) eq(coopScale(2).budget,1.6) eq(coopScale(2).health,1.25)
rewards:       eq(waveSurviveReward(4),110) eq(KILL_REWARD.Tank,60)
milestone:     m=milestone(5): ok(m.ammoRefill) ok(m.bonusPoints>0) eq(m.strafeChance,0)
               eq(milestone(10).strafeChance,0.25) ok(milestone(25).bombingRun) eq(milestone(7).bonusPoints,0)
armorMax:      eq(armorMax(0),50) eq(armorMax(5),150) eq(armorMax(9),150)
progression:   eq(xpToNext(1),100) eq(xpToNext(2),150); local l,x=addXP(1,90,70); eq(l,2) eq(x,60)
               local l2,x2=addXP(1,0,260); eq(l2,3) eq(x2,10)
```
- [ ] **Step 2: Run** `runAll()`. Expected: FAIL (modules missing).
- [ ] **Step 3: Implement both modules.**
  - The milestone bonus is `100 + 20 * wave` on multiples of 5 *(placeholder value, tunable)*.
  - `xpToNext(level) = 100 + 50 * (level - 1)` *(placeholder)*.
  - `addXP` loops while the xp covers the next level.
- [ ] **Step 4: Run** `runAll()`. Expected: `PASS`.
- [ ] **Step 5: Commit:** `phase1: GameConfig and Progression`

### Task 3: Net module

**Files:**
- Create: `src/shared/Net.luau`
- Test: `src/tests/Net.spec.luau`

**Interfaces:**
- Produces:
  - `Net.on(name: string, types: {string}, handler: (Player, ...any) -> (), maxPerSecond: number?)`;
  - `Net.fireClient(player, name, ...)`, `Net.fireAll(name, ...)`, `Net.fire(name, ...)`, `Net.listen(name, fn)`;
  - `Net._validArgs(types: {string}, args: {any}, n: number): boolean` (exported for tests).
- REMOTES: the existing names (`StartWave`, `SetPaused`, `RestartRun`, `UpgradeDamage`, `UpgradeFireRate`, `UpgradeAmmo`, `UpgradeReloadSpeed`, `UINotice`, `PointsGained`, `HitConfirmed`, `EnemyDamaged`, `FireGun`, `ReloadGun`, `TracerShot`).

- [ ] **Step 1: Write the failing tests:**
  - `ok(_validArgs({"number"},{5},1))`;
  - `ok(not _validArgs({"number"},{0/0},1))`;
  - `ok(not _validArgs({"number"},{math.huge},1))`;
  - `ok(not _validArgs({"boolean"},{true,1},2))` (extra args);
  - `ok(_validArgs({"any","string"},{nil,"x"},2))`.
- [ ] **Step 2: Run.** Expected: FAIL.
- [ ] **Step 3: Implement it** from the roblox-game-architecture `templates/Net.luau`, with `FOLDER_NAME = "Remotes"`. On the server, `ensure` creates each listed remote **only if missing**, so the hand-made remotes already in the place and the existing `WaitForChild` calls keep working.
- [ ] **Step 4: Run.** Expected: `PASS`.
- [ ] **Step 5: Commit:** `phase1: Net remotes module`

### Task 4: Profile data (ProfileStore + template + legacy import)

**Files:**
- Create: `src/shared/Packages/ProfileStore.luau` (vendored from `github.com/MadStudioRoblox/ProfileStore`, with its MIT licence header kept), `src/shared/Data/ProfileTemplate.luau`, `src/server/Services/DataService.luau`
- Test: `src/tests/ProfileTemplate.spec.luau`

**Interfaces:**
- Produces (ProfileTemplate):
  - `TEMPLATE` with fields `Points, Score, XP, Level, TutorialDone, RunWave, BestWave, CareerPower, LegacyImported, Weapons = {PlasmaMG = {Damage=0, FireRate=0, Ammo=0, Reload=0}}, Armor = {Durability=0, Current=0}, Purchases = {}`;
  - `migrateLegacy(old: {Salvage: number?, Points: number?}): {Points: number, Score: number}`.
- Produces (DataService):
  - `get(player): Data?`;
  - `addPoints(player, n): ()`;
  - `spend(player, n): boolean`;
  - `addXP(player, n): ()`;
  - `setRunWave(player, wave): ()` (also raises BestWave);
  - `onLoaded: Signal-like {Connect}`.
  - The mirrored player attributes are `Points, Score, Level, XP, RunWave, BestWave, TutorialDone` plus `DamageLevel, FireRateLevel, AmmoLevel, ReloadLevel` for the PlasmaMG.

- [ ] **Step 1: Write the failing tests:**
  - `migrateLegacy({Salvage=340, Points=900})` gives `Points=340, Score=900`;
  - `migrateLegacy({})` gives `0, 0`;
  - the `TEMPLATE` PlasmaMG upgrade levels are all 0.
- [ ] **Step 2: Run.** Expected: FAIL.
- [ ] **Step 3: Implement ProfileTemplate.** Vendor ProfileStore.
- [ ] **Step 4: Implement DataService:**
  - store `"OutpostProfile_v1"`, key `"Player_" .. UserId`; `StartSessionAsync` with cancel-on-leave; `Reconcile`;
  - on load failure, `player:Kick("Could not load your save. Please rejoin.")`;
  - if `LegacyImported` is false, read `OutpostPlayerState_v1` (`"player_" .. UserId`) in `pcall`, apply `migrateLegacy` (add to Points and Score), and set `LegacyImported = true`;
  - mirror the fields to attributes after every change; `EndSession` on `PlayerRemoving`.
- [ ] **Step 5: Run** `runAll()`. Expected: `PASS`.
- [ ] **Step 6: Playtest.** With Studio API access to DataStores on (Game Settings → Security), start Play and check that the player attributes `Points`, `Level` and `TutorialDone` exist. Stop, Play again: values are kept.
  - Review Focus 2: with API access off, check that ProfileStore's mock mode loads and the console says so, rather than kicking.
  - Review Focus 4: re-join twice; Points from the legacy import are added once.
- [ ] **Step 7: Commit:** `phase1: session-locked player profile`

### Task 5: Per-player upgrades (replace the shared world upgrades)

**Files:**
- Create: `src/server/Services/UpgradeService.luau`
- Modify: `src/server/OutpostGunnery.server.luau` (lines reading `state:GetAttribute("FireRateLevel"|"DamageLevel"|"ReloadLevel")` → read the firing player's attribute); `src/client/GunClient.client.luau` (`state:` → `Players.LocalPlayer:` for the same three levels); `src/client/OutpostUI.client.luau` (levels and costs from `player` attributes; currency label from `Points`; the old score display from `Score`)
- Test: `src/tests/Upgrade.spec.luau`

**Interfaces:**
- Consumes: `DataService.get/spend`, `PhaseService.phase(): string` (Task 6; until then, read the `GameState` attribute `Phase`), `GunneryConfig.MaxLevel`, `GunneryConfig.NextCost`.
- Produces:
  - `UpgradeService.costFor(stat: "Damage"|"FireRate"|"Ammo"|"Reload", level: number): number` (base 100 for Damage/FireRate, 80 for Ammo/Reload, with `NextCost` applied `level` times);
  - `UpgradeService.purchase(player, stat): (boolean, string)`;
  - mirrored attributes `<Stat>Level` and `<Stat>Cost` on the player.

- [ ] **Step 1: Write the failing tests:**
  - `costFor("Damage",0)==100` and `costFor("Ammo",0)==80`;
  - `costFor("Damage",2)==GunneryConfig.NextCost(GunneryConfig.NextCost(100))`.
- [ ] **Step 2: Run.** Expected: FAIL.
- [ ] **Step 3: Implement UpgradeService.**
  - Bind the four existing upgrade remotes with `Net.on(name, {}, …, 4)`.
  - `purchase` refuses outside Intermission (notice "Upgrades are only available between waves."), refuses at max level ("That upgrade is already maxed out."), and refuses without enough points ("Not enough points."); otherwise it spends, increments the level, raises `CareerPower` by 1, mirrors the attributes and calls `applyMaxAmmo` for Ammo.
  - Move `applyMaxAmmo` from OutpostDefense, reading the player's `AmmoLevel`.
- [ ] **Step 4: Edit the three readers** as listed under Files.
- [ ] **Step 5: Run** `runAll()`. Expected: `PASS`.
- [ ] **Step 6: Playtest.**
  - Buy Damage in Intermission: Points drop, `DamageLevel` = 1, and hits deal more damage (watch the EnemyDamaged numbers).
  - Review Focus 3: spam the upgrade button during a wave. Expect one notice per press, Points unchanged, and no warnings in the console.
- [ ] **Step 7: Commit:** `phase1: per-player persistent upgrades`

### Task 6: PhaseService (timed waves, tutorial, readiness, defeat) + RobotSpawner

**Files:**
- Create: `src/shared/Rules/PhaseRules.luau`, `src/server/Services/PhaseService.luau`, `src/server/Services/RobotSpawner.luau`
- Delete: `src/server/OutpostDefense.server.luau`
- Test: `src/tests/PhaseRules.spec.luau`

**Interfaces:**
- Produces (PhaseRules):
  - `canStart(phase: string, paused: boolean): boolean` (true only in `Intermission` or `Tutorial` when not paused);
  - `allReady(ready: {[number]: boolean}, userIds: {number}): boolean`;
  - `applyCoreDamage(phase: string, health: number, dmg: number): number` (the Tutorial floor is `GameConfig.TUTORIAL_CORE_FLOOR`; elsewhere the minimum is 0);
  - `retreatDue(elapsed: number, wave: number): boolean`.
- Produces (RobotSpawner): `spawn(nodes: {BasePart}, wave: number, healthMult: number, hooks: {onDied: (Player?) -> (), onCoreHit: (number) -> ()}): Model`, `retreatAll(): ()` (fade and sink every live robot over 1 s, then destroy), and `aliveCount(): number`.
- Produces (PhaseService):
  - `phase(): string`;
  - GameState attributes `Phase` (`Tutorial|Intermission|Wave|Defeat`), `Wave`, `WaveTimeLeft`, `OutpostHealth`, `OutpostMaxHealth`, `Paused` (same names the UI already reads).

- [ ] **Step 1: Write the failing tests:**
  - `canStart("Intermission",false)` true; `canStart("Wave",false)` false; `canStart("Intermission",true)` false;
  - `allReady({[1]=true},{1,2})` false; `allReady({[1]=true,[2]=true},{1,2})` true; `allReady({},{})` false;
  - `applyCoreDamage("Tutorial",55,20)==50`; `applyCoreDamage("Wave",10,20)==0`;
  - `retreatDue(149,1)` false; `retreatDue(150,1)` true.
- [ ] **Step 2: Run.** Expected: FAIL.
- [ ] **Step 3: Implement PhaseRules.**
- [ ] **Step 4: Move the robot code into RobotSpawner.**
  - Move `spawnRobot`, the route loading and the freeze logic out of OutpostDefense unchanged, except:
    - health is scaled by `healthMult`;
    - kills call `hooks.onDied(lastGunner)`;
    - attacks call `hooks.onCoreHit(5)`.
- [ ] **Step 5: Implement PhaseService:**
  1. **Start:** `Tutorial` if any present player has `TutorialDone == false`, else `Intermission` with `Wave` = the player's `RunWave` (co-op: the host's, meaning the first player to join).
  2. **StartWave:** marks the sender ready, and starts when `allReady` holds for the current players. On `PlayerRemoving`, re-check `allReady` (Review Focus 5).
  3. **Tutorial wave:** wave 0, 4 robots, `applyCoreDamage` floor. When the robots are gone, set `TutorialDone = true` for the players present and go to `Intermission`.
  4. **Wave n:**
     - spawn `math.min(5 + 2n, 28) * coopScale.budget` robots (rounded) until `spawnCutoff(n)`, with health multiplied by `coopScale.health`;
     - count `WaveTimeLeft` down from `waveDuration(n)` (pause-aware: reuse `activeWait`);
     - at 0, call `retreatAll`.
  5. **Wave survived:**
     - give each player `waveSurviveReward(n) + milestone(n).bonusPoints` and refill their health;
     - call `DataService.setRunWave(player, n)` and `addXP(player, 20 + 5n)` *(placeholder XP)*;
     - fire a `UINotice` summary; go to Intermission.
  6. **Kills:** give the killer `GameConfig.KILL_REWARD.Trooper` points and 10 XP, and keep the existing `PointsGained`, `HitConfirmed` and `EnemyDamaged` events.
  7. **Defeat** (Core reaches 0): set `RunWave = 0` for every player and keep everything else; go to `Defeat`. `RestartRun` returns to Intermission at wave 0.
- [ ] **Step 6: Run** `runAll()`. Expected: `PASS`.
- [ ] **Step 7: Playtest** with a fresh profile (reset `TutorialDone` with an attribute debug hook or a test DataStore key):
  1. The Tutorial wave plays and the Core never drops below 50.
  2. Intermission follows; Start Wave runs wave 1 with a 2:30 timer.
  3. Robots stop spawning at 1:52; at 0:00 the survivors fade and sink.
  4. The wave reward is added.
  5. Leave and rejoin: Intermission at wave 1 (Review Focus 1).
  6. Let the Core fall: `Defeat`, `RunWave` back to 0, upgrades kept.
  7. Co-op check (Test → Clients and Servers, 2 players): both must press Start; one leaves while the other is Ready, and the wave starts.
- [ ] **Step 8: Commit:** `phase1: timed waves, tutorial wave, phase service`

### Task 7: Phase verification and logging

**Files:**
- Modify: the vault notes `Outpost Turret Defense.md`, `Knowledge/…`

- [ ] **Step 1:** `runAll()`: `PASS` for every spec.
- [ ] **Step 2: Run a game audit** (roblox-game-audit skill: SimProbe server + client over one full wave and the exploit pass on the upgrade remotes). Expected: 0 errors, and no growth in the instance count after the retreat.
- [ ] **Step 3: Log in the vault:** a Phase 1 entry in the project note (what moved where, the new data store name), a bug note for each bug found, and the prevention rules added to the Pre-Flight Checklist. Refresh Graphify for the moved files.
- [ ] **Step 4: Commit and push** (user): `phase1: verification and notes`, then push, so Graphify re-indexes.
