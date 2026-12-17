# Optional Third-Person Camera Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Players can switch at any time between the current first-person view and a Helldivers-style over-the-shoulder view, aim with a zoom in either view, and have shots land where the crosshair points. The choice is saved per player.

**Architecture:** Keep Roblox's default camera (`CameraMode = Classic` in third person) for rotation input on mouse, touch and gamepad. A client `ShoulderCamera` module then repositions the camera every frame, right after the camera update: a shoulder offset from the head, pulled in by a spherecast so it never clips. Pure math and validation live in `Shared/Rules/CameraRules` (unit-tested). `GunClient` gets a view mode: third person skips the arm thinning and aims the gun at the crosshair's world point. The shot direction becomes head → aim point in both views, so the server is unchanged. Preferences live in the profile (`Settings`) and are set through a validated `SetCameraPrefs` remote. Other players see your aim pitch through `AimService` (the roblox-fps-gunplay AimReplicator pattern).

**Tech Stack:** Luau `--!strict`, Rojo 7.7.1, Roblox Studio MCP, existing Net / DataService / ProfileStore.

**Spec:** `docs/superpowers/specs/2026-12-16-third-person-camera-design.md` (addendum to `2026-12-15-outpost-game-design.md`)

## Global Constraints
- Keys and buttons:
  - V / gamepad DPadUp: toggle the view;
  - Q / DPadLeft: swap shoulders;
  - hold right mouse / L2: aim;
  - mobile: a touch button for each.
- Start values (tunable):
  - shoulder offset (±1.6, 0.8, 7);
  - aim offset (±1.4, 0.6, 4);
  - FOV 70, third-person aim 50, first-person aim 55;
  - camera pull-in padding 0.25, minimum distance 0.5.
- Settings: `CameraView` "First" (default) or "Third"; `Shoulder` "Right" (default) or "Left"; `AimFirstPerson` false (default).
- The server stays authoritative. `SetCameraPrefs` accepts only the exact enum strings and a boolean, at most 4 per second. Fire validation is unchanged.
- First person must behave exactly as today when `CameraView = "First"`.
- Read the Pre-Flight Checklist (Rojo, Roblox FPS) first. A `default.project.json` change needs a `rojo serve` restart (BUG-022).

## Review Focus
1. **Camera against a wall, under an overhang, or with the player backed into a corner:** the camera never ends up inside geometry or behind a wall.
2. **Switching views mid-reload or while firing:** arm sizes, IK, gun grip and the reload pose stay correct, with no thin arms in third person and no fat arms in first person.
3. **Death and respawn in third person:** the new character starts in the saved view, and AutoRotate, CameraOffset and the arm sizes are clean.
4. **Phase changes while aiming** (wave ends, pause): the aim is released, the mouse is freed as before, and the camera stays steady.
5. **Mobile:** the view, shoulder and aim buttons don't overlap the fire and reload buttons, and pass the UIAudit check on a phone-sized screen.

---

## File Structure
| File | Responsibility |
|---|---|
| `src/common/Rules/CameraRules.luau` | pure: offsets, FOV, effective view, pull-in distance, blocked-shot test, prefs validation |
| `src/common/Data/ProfileTemplate.luau` | add `Settings = {CameraView, Shoulder, AimFirstPerson}` |
| `src/common/Net.luau` | add the remotes `SetCameraPrefs` and `AimPitch` (unreliable) |
| `src/server/Services/DataService.luau` | mirror `CameraView`, `Shoulder`, `AimFirstPerson` attributes |
| `src/server/Services/SettingsService.luau` | handle `SetCameraPrefs` (validate, save) |
| `src/server/Services/AimService.luau` | receive aim pitch, store the `AimPitch` character attribute |
| `src/client/Camera/ShoulderCamera.luau` | client module: post-camera shoulder placement, pull-in, aim zoom, aim ray |
| `src/client/Camera/AimView.luau` | client module: apply other players' aim pitch to Waist/Neck (PreSimulation) and send your own |
| `src/client/GunClient.client.luau` | view modes, aim input, crosshair-true shots, character facing, mobile buttons |
| `default.project.json` | map `StarterPlayer.StarterPlayerScripts.Camera` ← `src/client/Camera` |
| `src/tests/CameraRules.spec.luau`, `ProfileTemplate.spec.luau`, `Net.spec.luau` | tests |

---

### Task 1: CameraRules (pure math and validation)

**Files:** Create `src/common/Rules/CameraRules.luau`; test `src/tests/CameraRules.spec.luau`.

**Interfaces — Produces:**
- `offset(shoulder: "Right"|"Left", aiming: boolean): Vector3`;
- `fov(view: "First"|"Third", aiming: boolean): number`;
- `effectiveView(view, aiming: boolean, aimFirstPerson: boolean): "First"|"Third"`;
- `pullIn(desired: number, hitDistance: number?): number`;
- `shotBlocked(aimDistance: number, firstHitDistance: number?): boolean`;
- `validPrefs(view: any, shoulder: any, aimFirstPerson: any): boolean`;
- `DEFAULTS = {CameraView="First", Shoulder="Right", AimFirstPerson=false}`.

- [ ] **Step 1: Write the failing tests:**
  - `offset("Right",false) == Vector3.new(1.6,0.8,7)`; `offset("Left",false) == Vector3.new(-1.6,0.8,7)`; `offset("Right",true) == Vector3.new(1.4,0.6,4)`;
  - `fov("Third",false)==70`; `fov("Third",true)==50`; `fov("First",true)==55`; `fov("First",false)==70`;
  - `effectiveView("Third",true,true)=="First"`; `effectiveView("Third",true,false)=="Third"`; `effectiveView("First",false,true)=="First"`;
  - `pullIn(7,nil)==7`; `pullIn(7,3)==2.75`; `pullIn(7,0.4)==0.5`;
  - `shotBlocked(50,nil)==false`; `shotBlocked(50,49.8)==false` (the hit is the target itself); `shotBlocked(50,10)==true`;
  - `validPrefs("Third","Left",true)==true`; `validPrefs("third","Left",true)==false`; `validPrefs("Third","Up",false)==false`; `validPrefs("Third","Left","yes")==false`.
- [ ] **Step 2: Run** `require(game.ServerStorage.Tests.TestRunner:Clone()).runAll()`. Expected: FAIL (`CameraRules is not a valid member`).
- [ ] **Step 3: Implement it.** `shotBlocked` is true when `firstHitDistance < aimDistance - 0.5`. `pullIn` is `max(0.5, min(desired, hit - 0.25))`.
- [ ] **Step 4: Run.** Expected: PASS.

### Task 2: Saved camera settings (profile + remote + service)

**Files:** Modify `ProfileTemplate.luau`, `Net.luau`, `DataService.luau`; create `SettingsService.luau`; tests in `ProfileTemplate.spec.luau` and `Net.spec.luau`.

**Interfaces:**
- Consumes `CameraRules.validPrefs`, `CameraRules.DEFAULTS`, `DataService.update`.
- Produces:
  - profile `Settings`;
  - player attributes `CameraView`, `Shoulder`, `AimFirstPerson`;
  - remote `SetCameraPrefs(view: string, shoulder: string, aimFirstPerson: boolean)`;
  - remote `AimPitch` (unreliable, `{"number"}`).

- [ ] **Step 1: Write the failing tests:**
  - `TEMPLATE.Settings.CameraView=="First"`, `TEMPLATE.Settings.Shoulder=="Right"`, `TEMPLATE.Settings.AimFirstPerson==false`;
  - `Net.REMOTES.SetCameraPrefs` exists; `Net.REMOTES.AimPitch.unreliable==true`.
- [ ] **Step 2: Run.** Expected: FAIL.
- [ ] **Step 3: Implement it:**
  - add `Settings` to the template;
  - add the two remotes;
  - DataService mirrors the three settings attributes;
  - `SettingsService:Start()` binds `Net.on("SetCameraPrefs", {"string","string","boolean"}, …, 4)`, checks `validPrefs`, then calls `DataService.update`.
- [ ] **Step 4: Run.** Expected: PASS. Restart `rojo serve` is not needed (no project change).

### Task 3: ShoulderCamera module

**Files:** Create `src/client/Camera/ShoulderCamera.luau`; modify `default.project.json` (map the `Camera` folder; ask the user to restart `rojo serve`).

**Interfaces — Produces:**
- `ShoulderCamera.setMode(view: "First"|"Third", shoulder: "Right"|"Left")`;
- `ShoulderCamera.setAiming(on: boolean)`;
- `ShoulderCamera.aimRay(): (Vector3, Vector3)` (origin, unit direction through the screen centre);
- `ShoulderCamera.aimPoint(exclude: {Instance}): Vector3` (raycast 1000 studs, or the far point).

- [ ] **Step 1: Spike (assumption check).** The default camera keeps its own rotation if only the camera *position* is changed after its update.
  - Bind a test RenderStep at `Camera.Value + 1` that moves the camera 1.6 studs to the right.
  - Mouse rotation should still work, with no drift or jitter, on mouse and gamepad, and touch in the mobile emulator.
  - If it drifts, fall back to `CameraType = Scriptable` with yaw/pitch read from input. Record the outcome as a ruling.
- [ ] **Step 2: Implement it:**
  - **Third person:** `player.CameraMode = Classic`; `CameraMinZoomDistance = CameraMaxZoomDistance = 8` (no wheel zoom).
  - **Each frame** at `Camera.Value + 1`:
    - pivot = head position + 0.5 up;
    - desired = pivot + camera rotation × lerped offset;
    - spherecast (radius 0.4) from the pivot toward the desired point, excluding the character;
    - place the camera at `CameraRules.pullIn`;
    - `UserInputService.MouseBehavior = LockCenter` while the wave input mode is on;
    - lerp the FOV to `CameraRules.fov`.
  - **First person:** restore `LockFirstPerson` and do nothing per frame.
- [ ] **Step 3: Verify in a playtest** (MCP, Client) for each case:
  - stand against a wall, under the bunker roof, and backed into a corner;
  - `(camera.CFrame.Position - head.Position)` never passes through a part: a raycast from the head to the camera hits nothing (Review Focus 1);
  - screenshot each case.

### Task 4: GunClient view modes and crosshair-true shots

**Files:** Modify `src/client/GunClient.client.luau`.

**Interfaces:** Consumes ShoulderCamera and CameraRules, plus the player attributes `CameraView`, `Shoulder` and `AimFirstPerson`.

- [ ] **Step 1: Make the view a property of `equipped`:**
  - `applyView(view)` in first person: thin the arms (current code), `CameraOffset = FPS_CAMERA_OFFSET`, force the arms visible each frame.
  - `applyView(view)` in third person: restore `armSizes`, `CameraOffset = 0`, no forced visibility.
  - Call it on equip, on the attribute change, and while aiming (`effectiveView`).
  - On unequip and death, restore everything (Review Focus 2 and 3).
- [ ] **Step 2: Gun pose in third person:**
  - `goal = CFrame.lookAt((upperTorso.CFrame * HOLD_3P).Position, aimPoint) * bob * sway * stepReload() * recoil`;
  - `HOLD_3P = CFrame.new(0.55, 0.35, -1.1)` (tunable);
  - the hand solver is unchanged, because it reads `GunGrip.C0`.
- [ ] **Step 3: Facing.** In third person while the wave input mode is on, set `humanoid.AutoRotate = false` and yaw the HumanoidRootPart to the camera's yaw each frame. Restore AutoRotate otherwise.
- [ ] **Step 4: Fire.** `tryFireOnce` sends `(aimPoint - head.Position).Unit`, in both views.
  - Each frame, raycast from the head to the aim point. If `CameraRules.shotBlocked`, tint the crosshair red; otherwise use the normal colour.
- [ ] **Step 5: Inputs** (ContextActionService; touch buttons created only on touch devices, positioned clear of fire and reload):
  - `ToggleView` (V, DPadUp): flips `CameraView` and fires `SetCameraPrefs`;
  - `SwapShoulder` (Q, DPadLeft);
  - `Aim` (MouseButton2, ButtonL2, hold): calls `ShoulderCamera.setAiming`.
  - Aim is released when the wave input mode turns off (Review Focus 4).
- [ ] **Step 6: Playtest** (Client + Server via MCP):
  1. first person unchanged (compare screenshots with before);
  2. V switches mid-wave and the setting survives a respawn;
  3. aiming zooms, and "AimFirstPerson" switches the view while held;
  4. shooting at a robot partly behind cover from the shoulder: a red crosshair and the shot hits the cover;
  5. switching mid-reload keeps the reload going (Review Focus 2).

### Task 5: Aim pitch for other players

**Files:** Create `src/server/Services/AimService.luau`, `src/client/Camera/AimView.luau` (from the roblox-fps-gunplay `templates/AimReplicator.luau`; uses `Net` instead of a raw remote); start AimView from GunClient.

- [ ] **Step 1:** AimService: `Net.on("AimPitch", {"number"}, …, 20)` clamps to ±80° and sets the character attribute `AimPitch`.
- [ ] **Step 2:** AimView: sends your own camera pitch at 10/s while equipped. For other characters, it smooths `AimPitch` onto the Waist and Neck `Transform` in PreSimulation (split 0.5 / 0.5).
- [ ] **Step 3: Playtest** with 2 players (Test → Clients and Servers): player A looks up and down, and player B sees A's torso and gun pitch follow.

### Task 6: Verification and logging
- [ ] **Step 1:** `runAll()`: every spec PASS.
- [ ] **Step 2:** roblox-game-audit `UIAudit` on phone and tablet sizes in both views (Review Focus 5); `SimProbe` over one wave in third person: no errors, frame time in budget.
- [ ] **Step 3:** ponytail-review of the changed files; fix anything Critical or Important with a failing test first.
- [ ] **Step 4:** Log in the vault (bugs, wins, project note, plan progress). Refresh the Project docs. The user commits with `git add -A` and pushes; Claude checks the push file by file.
