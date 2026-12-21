# Capsule Drop + Retention v1 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Players arrive by capsule drop (full / short / skippable per the rules), and get reasons to return and stay: Daily + Weekly Orders, a 7-day deployment streak and supply drops after 10/20/40/60 minutes of fighting, all behind one Command button.

**Architecture:** Rules live in pure `Shared` modules (TDD). Two server services own state: `DropService` (who drops, where, when they land) and `RetentionService` (orders, streak, playtime, supply crates), both saving through `DataService`. One client script plays every capsule (player drops and supply drops share the same code and model) and one adds the Command panel, built with the existing `UIHelpers`.

**Tech Stack:** Luau `--!strict`, Rojo 7.7.1, Roblox Studio MCP, existing Net / DataService / ProfileStore / UIHelpers, Blender MCP for the capsule.

**Specs:** `docs/superpowers/specs/2026-12-16-capsule-drop-intro-design.md`, `docs/superpowers/specs/2026-12-17-retention-rewards-design.md` (both approved 2026-12-17). Not in this plan (their build order puts them later): Locker + cosmetics, Aegis Serum (needs Phase 3 health), service record + medals.

## Global Constraints
- First drop ever can't be skipped; every later one can. "Seen" is saved only once the player has landed.
- Full drop ≈ 10 s; short drop 3 s (impact, door, step out). Control returns after 15 s at most, whatever fails.
- Joining between waves: full drop. Joining mid-wave (not first time): short. "Play again" after defeat: short.
- No wave starts until everyone present has landed; the server times this itself.
- While dropping: no moving, no shooting.
- Orders and streak reset at 00:00 UTC; weekly order resets Monday 00:00 UTC; dates from server time only.
- Supply drops at 10, 20, 40, 60 minutes of fighting per UTC day; only time in a running, unpaused wave counts; saved in the profile.
- No random rewards. No paid streak savers. No pressure pop-ups.
- A short toast when an order completes mid-wave; **claiming happens between waves** (orders and streak are refused during a wave; supply crates can be opened any time).
- Rewards that need later systems wait for them: the all-orders bonus and weekly order pay points + XP until cosmetics and the Aegis Serum exist; supply crates pay points + XP + an ammo refill (armor refill and serum come with Phase 3).
- Capsule model ≤ 6k triangles incl. door and seat; traced profiles, not stacked primitives; our own design. User imports the FBX.
- Effects within 2,000 live particles and 4 shadowed lights. CC0 or Roblox-library sounds (check each licence).
- All new client code lives in one new folder `src/client/Outpost` mapped to `StarterPlayerScripts.Outpost` (one `rojo serve` restart). Ruling: the third-person camera plan puts its modules in this same folder instead of a separate `Camera` mapping, so there is only one restart for both.
- Reuse: supply drops reuse the capsule client and model; the panel uses `H.dialog`/`H.button`; sounds go through one recipe player.

## Review Focus
1. **Leaving mid-drop** (first time): next join is still the first time, unskippable. → test in Task 3.
2. **A frozen or slow client never sends "done"**: the server still lands them at the planned time, and the other player can start the wave. → test in Task 4.
3. **Crossing midnight UTC mid-session**: orders, supply minutes and the streak roll to the new day without a rejoin. → test in Task 6.
4. **Spamming the streak claim or the crate prompt, or a second player opening your crate**: one reward, owner only. → tests in Tasks 6 and 8.
5. **Rejoining to farm early supply drops**: claimed tiers and minutes survive the rejoin. → test in Task 6.

---

### Task 1: Capsule concept pictures (user picks one)

**Files:** none in the repo (pictures go on the "Outpost concept art" Design canvas, new "Drop capsule" page).

- [ ] **Step 1:** Using the "director" checklist idea (vault TikTok note §3), draw 3 capsule concepts in our plasma-and-steel style: silhouette, door that blows off, seat with harness, heat-shield underside, cyan plasma vents. None may resemble another game's pod.
- [ ] **Step 2:** Show them to the user and record the pick (and any changes) in the vault project note. **Stop here until the user picks.**

### Task 2: Capsule model in Blender, imported

**Files:** `D:\osmels-Games\Assets\Capsule\DropCapsule_v01_source.blend`, `DropCapsule_v01.fbx`; Studio `ReplicatedStorage.Assets.DropCapsule` (imported by the user).

**Interfaces:**
- Produces: `ReplicatedStorage.Assets.DropCapsule` (Model). PrimaryPart `Body`, pivot bottom-centre; parts `Body`, `Door` (hinged, own pivot at its lower edge), `Seat`; Attachments `SeatAttachment` (where the avatar sits), `ThrusterAttachment` (heat trail), `DoorAttachment`.

- [ ] **Step 1:** Load the blender-roblox-model skill; model the picked concept from traced profiles (1 Blender unit = 1 stud; capsule ≈ 6 studs tall, room for an R15 avatar seated).
- [ ] **Step 2:** Run `blender_checks.py`: ≤ 6k triangles total, 0 floating parts, clean topology and shading. Expected: all checks pass.
- [ ] **Step 3:** Export FBX; the user imports it to `ReplicatedStorage.Assets.DropCapsule`. Verify on the imported model: height ≈ 6 studs, upright, door pivot on its hinge, attachments present (MCP `inspect_instance`). Save the place.

### Task 3: Drop rules (pure)

**Files:**
- Create: `src/common/Rules/DropRules.luau`
- Test: `src/tests/DropRules.spec.luau`

**Interfaces:**
- Produces: `DropRules.kind(seenIntro: boolean, reason: "join" | "restart", phase: string): "full" | "short"`; `DropRules.canSkip(seenIntro: boolean): boolean`; `DropRules.DURATION = { full = 10, short = 3 }`; `DropRules.MAX_WAIT = 15`; `DropRules.landingIndex(taken: { [number]: boolean }, count: number): number` (lowest free spot, wraps to 1 when all taken).

- [ ] **Step 1: Write the failing tests** (`DropRules.spec.luau`, same shape as `Timing.spec.luau`):
  - `kind(false, "join", "Wave") == "full"` (first time ever, even mid-wave);
  - `kind(true, "join", "Intermission") == "full"`; `kind(true, "join", "Wave") == "short"`; `kind(true, "restart", "Intermission") == "short"`;
  - `canSkip(false) == false`; `canSkip(true) == true`;
  - Review Focus 1: a profile that left mid-drop still has `seenIntro == false`, so `kind(false, "join", "Intermission") == "full"` and `canSkip(false) == false`;
  - `landingIndex({}, 2) == 1`; `landingIndex({[1]=true}, 2) == 2`; `landingIndex({[1]=true,[2]=true}, 2) == 1`.
- [ ] **Step 2: Run** `require(game.ServerStorage.Tests.TestRunner:Clone()).runAll()`. Expected: FAIL (module missing).
- [ ] **Step 3: Implement** `DropRules`.
- [ ] **Step 4: Run.** Expected: `PASS 60` (52 + 8).
- [ ] **Step 5: Commit** (user): `drop: rules`.

### Task 4: DropService (server)

**Files:**
- Create: `src/server/Services/DropService.luau`
- Modify: `src/common/Data/ProfileTemplate.luau` (add `SeenIntro: boolean = false`), `src/common/Net.luau` (add `CapsuleDrop`, `DropDone`), `src/server/Services/PhaseService.luau` (start-wave gate, restart hook)
- Test: `src/tests/ProfileTemplate.spec.luau` (new field default)
- Map: tag 2 Parts `DropSpot` in `Workspace.OutpostArena` (CollectionService), attribute `Index` 1 and 2, about 12 studs apart beside the Core.

**Interfaces:**
- Consumes: `DropRules` (Task 3), `DataService.get/update/onLoaded`, `PhaseService` phase via the `GameState.Phase` attribute.
- Produces:
  - Server → all: `CapsuleDrop(owner: Player?, kind: "full" | "short" | "supply", spot: CFrame, startTime: number)` (`startTime` = `workspace:GetServerTimeNow()` when it starts; `owner` nil for supply).
  - Client → server: `DropDone()` (types `{}`, 2/s): "I skipped or finished". Accepted only if `DropRules.canSkip(seenIntro)` or the planned land time has passed.
  - `DropService.dropping(player: Player): boolean`, `DropService.allLanded(): boolean`, `DropService.drop(player: Player, reason: "join" | "restart")`, `DropService.playCapsule(kind: "supply", spot: CFrame): number` (fires CapsuleDrop to all, returns the land time).
  - Player attribute `Dropping` (boolean) for the client scripts.

- [ ] **Step 1: Write the failing test:** `TEMPLATE.SeenIntro == false`. Run: FAIL. Add the field. Run: PASS.
- [ ] **Step 2: Implement `DropService`:**
  - on `onLoaded` + first `CharacterAdded`, call `drop(player, "join")`; `PhaseService`'s restart handler calls `drop(p, "restart")` for each present player;
  - hold the character: anchor `HumanoidRootPart` 20 studs below the landing spot (hidden underground; keeps streaming around the spot), set `Dropping`;
  - fire `CapsuleDrop`, then land at `start + DURATION[kind]`, or earlier on an accepted `DropDone`, and never later than `start + MAX_WAIT`: move the root to the spot facing the Core, unanchor, clear `Dropping`, set `SeenIntro = true`;
  - free the landing index on `PlayerRemoving`.
- [ ] **Step 3: Gate waves:** in `PhaseService.onStartWave`, if `not DropService.allLanded()`, send `UINotice` "Waiting for everyone to land." and don't mark ready; `tryBegin` also requires `allLanded()`.
- [ ] **Step 4: Gun lock:** in `OutpostGunnery` `FireGun`/`ReloadGun` handlers, ignore while the player's `Dropping` attribute is true.
- [ ] **Step 5: Playtest** (Review Focus 2): 2-player test (Server & Clients, 2). Freeze Player2's client drop script (attribute debug hook `DebugNoDropDone` on the player, off by default); Player2 still lands at `start + 10` server time; Player1 presses Start alone after both landed, and the wave waits for Player2's ready as before. Expected console: no errors.
- [ ] **Step 6: Run** `runAll()`: PASS. **Commit:** `drop: server service, wave gate`.

### Task 5: Capsule client (cinematic + supply impact) and sound recipes

**Files:**
- Modify: `default.project.json` (map `StarterPlayer.StarterPlayerScripts.Outpost` ← `src/client/Outpost`; ask the user to restart `rojo serve`)
- Create: `src/client/Outpost/Drop.client.luau`, `src/client/Outpost/SoundRecipes.luau`

**Interfaces:**
- Consumes: `CapsuleDrop`, `DropDone` (Task 4), `ReplicatedStorage.Assets.DropCapsule` (Task 2), `DropRules.canSkip`.
- Produces: `SoundRecipes.play(name: string, at: Vector3 | Instance)`; recipes table `{ [name]: { { id: string, volume: number, pitch: number, delay: number? } } }`, max 3 live copies per layer (drop the quietest first). Recipes now: `CapsuleBurn`, `CapsuleImpact`, `DoorBlast`. GunClient/OutpostSound switch to it later (not this plan).

- [ ] **Step 1: Shot list** (director checklist: one idea per shot, shot size, angle, hold time), written as a table at the top of `Drop.client.luau`, timed to the design: 0-2 s inside (avatar copy from `Players:CreateHumanoidModelFromDescription(humanoid:GetAppliedDescription(), Enum.HumanoidRigType.R15)` seated at `SeatAttachment`, red light, countdown); 2-5 s outside (sky, heat trail); 5-7 s ground view, impact (shake, dust, `CapsuleImpact`); 7-10 s door blows (`DoorBlast`), soldier steps out, camera eases into first person. Short drop = the last 3 s.
- [ ] **Step 2: Implement** `Drop.client.luau`: for your own drop, scripted camera + skip button (bottom-right, ≥ 44 px, plus key Space; hidden when `canSkip` is false; sends `DropDone`); for others' drops and supply drops, only the falling capsule + impact at their spot. Preload the capsule and sounds with `ContentProvider:PreloadAsync` before shot 1. Reduced motion (`GuiService.ReducedMotionEnabled`): halve the shake. Hand the camera back (`CameraType = Custom`) when `Dropping` clears, also on errors. Leftover capsules sink and are destroyed after 5 s.
- [ ] **Step 3: Playtest** each case, screenshot every shot: first join (no skip button, ~10 s), second join (skip works), mid-wave join (3 s), "Play again" (3 s), phone size 667×375 (skip button clear of the jump button). Expected: control returns ≤ 15 s in every case; console clean.
- [ ] **Step 4: Commit:** `drop: client cinematic, sound recipes`.

### Task 6: Retention rules and data (pure)

**Files:**
- Create: `src/common/Config/RetentionConfig.luau`, `src/common/Rules/RetentionRules.luau`
- Modify: `src/common/Data/ProfileTemplate.luau`
- Test: `src/tests/Retention.spec.luau`

**Interfaces:**
- Produces (config, all placeholders):
  - `ORDERS = { { id: string, text: string, stat: "Kills" | "WavesSurvived" | "ReachWave" | "CleanWave", goal: number, points: number, xp: number } }` with at least: kills 50/100/150, survive 3 waves, reach wave 5 and 8, a wave with no Core damage (`CleanWave`);
  - `WEEKLY = { … same shape }` with reach wave 15 and 1,000 kills; `ORDERS_PER_DAY = 3`; `ALL_DONE_BONUS = { points: number, xp: number }`;
  - `STREAK = { [1..7]: { points: number, xp: number } }`, rising;
  - `SUPPLY = { { minutes = 10, points, xp }, { minutes = 20, … }, { minutes = 40, … }, { minutes = 60, … } }`.
- Produces (rules):
  - `day(t: number): number` = `t // 86400`; `week(t: number): number` (Monday-based: `(day(t) + 3) // 7`);
  - `pickOrders(seed: number, n: number): { string }` (deterministic, no repeats; seed = `day * 1e7 + userId % 1e7`);
  - `rollover(r: Retention, now: number): Retention` (new day → new orders, swap reset, `ActiveSeconds = 0`, `SupplyClaimed = {}`; new week → new weekly);
  - `addProgress(r: Retention, stat: string, amount: number, setTo: boolean?): { string }` (returns order ids newly completed; `ReachWave` sets the max instead of adding);
  - `claimStreak(r: Retention, today: number): number?` (reward day 1-7, or nil if already claimed today; missed a day → 1);
  - `supplyDue(r: Retention): { number }` (tier indexes reached and not claimed).
- Profile field `Retention = { Day = -1, Orders = {}, Progress = {}, Done = {}, Swapped = false, Week = -1, Weekly = "", WeeklyProgress = 0, WeeklyDone = false, StreakDay = 0, LastClaimDay = -1, ActiveSeconds = 0, SupplyClaimed = {}, Claimed = {} }`.

- [ ] **Step 1: Write the failing tests:**
  - `day(0) == 0`, `day(86399) == 0`, `day(86400) == 1`; `week` changes between Sunday 23:59:59 and Monday 00:00:00 UTC (use `os.time({year=2026,month=12,day=21,hour=0})`, a Monday, minus 1 and plus 0);
  - `pickOrders(s, 3)` returns 3 distinct ids, the same list twice for the same seed;
  - Review Focus 3: `rollover` at day N+1 gives new orders, `ActiveSeconds == 0`, `SupplyClaimed` empty; at the same day it changes nothing;
  - `addProgress(r, "Kills", 60)` completes the 50-kill order once; a second call doesn't return it again;
  - `claimStreak(r, 10)` → 1; again on day 10 → nil (Review Focus 4); day 11 → 2; day 13 (skipped 12) → 1; after day 7 the next is 1;
  - Review Focus 5: `supplyDue` with `ActiveSeconds = 1250` and `SupplyClaimed = {[1]=true}` → `{2}`;
  - `TEMPLATE.Retention.LastClaimDay == -1`.
- [ ] **Step 2: Run.** Expected: FAIL.
- [ ] **Step 3: Implement** config, rules and the template field.
- [ ] **Step 4: Run.** Expected: PASS.
- [ ] **Step 5: Commit:** `retention: rules and profile data`.

### Task 7: RetentionService (orders, streak, playtime)

**Files:**
- Create: `src/server/Services/RetentionService.luau`
- Modify: `src/common/Net.luau` (add `RetentionSync`, `ClaimStreak`, `ClaimOrder`, `SwapOrder`), `src/server/Services/PhaseService.luau` (record calls)

**Interfaces:**
- Consumes: `RetentionRules`, `RetentionConfig` (Task 6), `DataService.update/addPoints/addXP`.
- Produces:
  - `RetentionService.record(player: Player, stat: string, amount: number)`, `RetentionService.recordAll(stat: string, amount: number)`;
  - Server → client `RetentionSync(snapshot: { day: number, orders: { { id, text, progress, goal, done } }, weekly: { … }, streakDay: number, canClaim: boolean, activeMinutes: number, nextSupply: number? })`, sent on load, on every change and at rollover;
  - Client → server `ClaimStreak()` (`{}`, 2/s), `ClaimOrder(id: string)` (`{"string"}`, 4/s; a completed, unclaimed order in today's list or the weekly; refused during a wave) and `SwapOrder(id: string)` (`{"string"}`, 2/s; only an order in today's list, once per day).
  - Player attribute `CommandAlert` (boolean): something can be claimed (drives the red dot).
- [ ] **Step 1: Implement:** rollover on load and once a minute; `PhaseService` calls `recordAll("WavesSurvived", 1)`, `recordAll("ReachWave", n)` and, if the Core took no damage that wave, `recordAll("CleanWave", 1)` in `waveSurvived`; `record(killer, "Kills", 1)` in `onDied`. A completed order shows a `UINotice` toast and sets `CommandAlert`; its points + XP are paid on `ClaimOrder` between waves; claiming the third pays `ALL_DONE_BONUS`. Playtime: every 1 s while Phase is `Wave` and not paused, `ActiveSeconds += 1` for each present, loaded, not-dropping player.
- [ ] **Step 2: Playtest:** kill robots until a kill order completes (toast once; claim refused mid-wave, paid once between waves); claim the streak twice (second refused, one reward); swap an order twice (second refused). Expected console clean.
- [ ] **Step 3: Run** `runAll()`: PASS. **Commit:** `retention: service`.

### Task 8: Supply drops

**Files:** Modify `src/server/Services/RetentionService.luau`.

**Interfaces:**
- Consumes: `RetentionRules.supplyDue`, `DropService.playCapsule("supply", spot)` (Task 4), the capsule client (Task 5).
- Produces: crate Model `SupplyCrate` at the player's camp spot (their `DropSpot` + 6 studs toward the Core), attribute `OwnerUserId`, a `ProximityPrompt` ("Open supply drop", E / tap, hold 0.5 s).
- [ ] **Step 1: Implement:** when a tier is due, mark it claimed in the profile first (save before reward), call `playCapsule`, and at the land time place the crate. `Triggered`: only the owner (Review Focus 4), only once (disable the prompt before paying); pays the tier's points + XP and refills ammo (`CurrentAmmo = MaxAmmo`, as `waveSurvived` already does). Unopened crates are destroyed when the next intermission ends.
- [ ] **Step 2: Playtest:** debug attribute `DebugActiveSeconds` on the player (server only, off by default) sets `ActiveSeconds` to 599; within 1 s of wave time a capsule lands, the crate opens once for its owner and not for Player2 (2-player test). Rejoin: the 10-minute tier doesn't come again (Review Focus 5).
- [ ] **Step 3: Commit:** `retention: supply drops`.

### Task 9: Command panel (client)

**Files:** Create `src/client/Outpost/Command.client.luau`.

**Interfaces:**
- Consumes: `RetentionSync`, `ClaimStreak`, `SwapOrder` (Task 7), `CommandAlert`, `UIHelpers` (`H.screen`, `H.dialog`, `H.button`, `H.label`, `H.list`, `H.keepClearOfTouch`), the OutpostUI style sheet tags (`Panel`, `Card`, `PrimaryButton`, `QuietButton`, `Word`, `Title`, `Gold`).
- [ ] **Step 1: Implement:** a **Command** button in the HUD's right stack (key C, gamepad DPadRight) with a red dot when `CommandAlert`; a dialog with two tabs, **Orders** (3 daily + weekly, progress bars, Claim and Swap buttons) and **Streak** (7 day tiles, Claim button). Record and Locker tabs come with their later plans. Verify the button's icon by rendering it on screen first (BUG-030).
- [ ] **Step 2: Phone check** on iPhone 7, iPhone 16 Pro Max and iPad 10th gen (vault WIN-010 scan): no overlaps, nothing off screen, buttons ≥ 44 px, text ≥ 14 px; a real tap claims the streak.
- [ ] **Step 3: Commit:** `retention: command panel`.

### Task 10: Audit, review and logging

- [ ] **Step 1:** `runAll()`: PASS for every spec.
- [ ] **Step 2:** Audit (roblox-game-audit): fake-player bots from the TikTok lessons, scripted: speedrunner (spam DropDone on a first drop → refused; spam StartWave while dropping → refused), hacker (ClaimStreak and SwapOrder with bad arguments and bursts, opening another player's crate), masher. Bad connection (3G) pass: a full drop still lands and hands control back.
- [ ] **Step 3:** ponytail-review of the branch; fix what must be fixed.
- [ ] **Step 4:** Log in the vault (bugs, wins, project note, this plan's progress table), update START HERE. **Commit and push** (user): `drop + retention v1`.

## Progress (updated 2026-12-20)
| Task | Status | Commit | Evidence |
|---|---|---|---|
| 1 Concept pictures | done | — | User picked Gemini's "Titan-Hawk" heavy hybrid (2026-12-17); reference `D:\osmels-Games\Assets\Capsule\DropCapsule_reference.jpg` |
| 2 Capsule model | done | — | Modelled from profiles, imported to `ReplicatedStorage.Assets.DropCapsule` (SurfaceAppearance Hull/Door/Armor/Top/Shield/Seat) |
| 3 Drop rules | done | `659effb` → `4e1be71` | `DropRules` (14 s full / 3 s short, MAX_WAIT 18, story time, crater shape); tests PASS 70 with CinematicGrade |
| 4 DropService | done | `659effb` | `SeenIntro` saved on landing only; `DropSkippable`; skip refused before the first landing; crater dug on the server |
| 5 Capsule client | playtested 2026-12-20; sound check open | `1fcadab` … (next push) | Phone 667×375: SKIP clear (touch controls hidden during the drop, BUG-036); real SKIP tap lands and hands back the camera; short drop frames checked; boots/hero shots reframed (gun reads level, face in frame); no leftover avatar copies (BUG-037). First-ever drop has no SKIP: covered by `DropRules.canSkip` tests + `DropSkippable` gate (no fresh profile to replay live). Open: the user listens to the drop sounds against the picture |
| 6 Retention rules | moved | | Moved to the ship + extraction plans (spec 2026-12-19: "finish the drop pod tasks, then stop") |
| 7 RetentionService | moved | | as above |
| 8 Supply drops | moved | | as above |
| 9 Command panel | moved | | as above |
| 10 Audit + logging | done 2026-12-20 (drop part) | push after 2a31e6d | bots: StartWave spam refused, bad DropDone args ignored, masher lands in 0.25 s; 0.35 s lag pass; ponytail-review fixes 1-2 done (late drop, phone quality), 3-4 deferred; BUG-038/039 hold fix; vault logged. START HERE update with this push |

**Ruling (2026-12-20):** this table was not kept up to date while the drop was built; rebuilt from git history and the vault. Rule: update it in the same turn as the work.
