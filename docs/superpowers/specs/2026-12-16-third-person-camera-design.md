---
date: 2026-12-16
project: "[[Outpost Turret Defense]]"
status: approved
tags: [design, spec, camera]
---
# Optional third-person camera (Helldivers-style)
Addendum to [[2026-12-15 Outpost Game Design]]. Approved by the user 2026-12-16 ("lets do it"). Replaces the v1 non-goal "third-person".

## Intent
Players can switch between the current first-person view and an over-the-shoulder third-person view, any time. Seeing your soldier, the turrets and the crowd around you makes the beachhead fantasy land, especially on phones. First person stays fully supported; neither view is "the real one".

## Goals
- Toggle first ↔ third person at any time, including mid-wave: key **V**, gamepad **DPadUp**, a mobile button. The choice is saved in the player's profile.
- **Third person:** over-the-shoulder camera, offset right and slightly up, with a **shoulder swap** (key **Q**, gamepad **DPadLeft**, a mobile button). The camera pulls in when walls or cover would come between it and the player, and never clips through them.
- **Aim** (hold right mouse / gamepad L2 / mobile aim button): in third person, a tighter shoulder zoom (lower FOV, camera closer). In first person, a FOV zoom. Setting **"Aim in first person"** (off by default): aiming in third person switches to the first-person view while held.
- **Shots go where the crosshair points.** The client raycasts from the camera through the crosshair to find the aim point, then fires from the head toward that point. If something blocks the path from the head to the aim point, the shot hits it and the crosshair turns red.
- **The character faces the aim direction** while a wave is running (third person), so the body, gun and shots line up.
- **In third person, the gun is held by the character at a body-relative pose aimed at the aim point**, with full-size arms and hands still pinned by the existing solver. Other players see your aim pitch (AimReplicator), in both views.

## Non-goals
- A free/orbit camera, or zooming the third-person camera in and out.
- New aim-down-sights models or scopes (none exist yet; weapons in Phase 5 bring them).
- Third-person-specific animations beyond the existing hold pose and the aim pitch.

## Anti-goals
- A third-person camera that sees around corners the player can shoot through (the head-to-aim-point check prevents it).
- A choice that is worse on mobile: both views must pass the mobile UI audit and stay readable.

## Approaches considered
1. **Roblox default camera** (`CameraMode = Classic`, fixed zoom, `Humanoid.CameraOffset` for the shoulder, `MouseBehavior = LockCenter`): least code. But the built-in occlusion pull-in measures from the head and ignores the shoulder offset, so the camera can sit inside walls beside the player.
2. **Custom shoulder camera (chosen):** each render step, place the camera from a pivot at the head, offset to the shoulder, pulled in by a spherecast so it never clips; `CameraType = Scriptable` while in third person; first person keeps the current `LockFirstPerson` camera. Moderate code, full control of occlusion, aim zoom and shoulder swap.
3. **A camera framework package:** more features than needed, plus another dependency.

Chosen: **2** (my call; the user handed over the how).

## Parts of the how the user decided
- Optional, Helldivers-style, over the shoulder; aiming stays over the shoulder by default, with first-person aim as a setting.
- It's built right after Phase 1 (Task 7), before the map greybox, so cover heights and lane widths are designed for both views.

## Left to the builder
- Exact offsets, FOVs and smoothing (tune in playtests; start values: shoulder offset (1.6, 0.8, 7), aim offset (1.4, 0.6, 4), FOV 70 → aim 50, first-person aim FOV 55).
- The third-person hold pose of the gun relative to the torso.
- Mobile button positions (must pass the UIAudit check).
