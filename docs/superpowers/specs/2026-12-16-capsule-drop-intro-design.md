---
date: 2026-12-16
project: "[[Outpost Turret Defense]]"
status: approved (user, 2026-12-17)
tags: [design, spec, cinematic]
---
# Capsule drop intro
Addendum to [[2026-12-15 Outpost Game Design]].

## Intent
Players see their own soldier arrive: sealed in a drop capsule, falling from orbit, slamming into the beachhead and stepping out ready to fight. It should make the first ten seconds feel like a big-studio game. The mood is Helldivers and Halo; the capsule and its markings are our own design.

## Decided by the user (2026-12-16)
- Players see themselves enter the game in a cinematic, dropping into the map in a capsule.
- The **first time ever, it can't be skipped.** Every time after that, there is an option to skip.

## Goals
**Full drop (about 12 s)** *(landing shots by the user, 2026-12-17: dramatic and intense)*

| Time | Shot |
|---|---|
| 0-2 s | Inside the capsule: your avatar strapped in, red light, countdown |
| 2-5 s | Outside: the capsule tears through the sky, heat shield glowing orange, with a fire-and-smoke trail |
| 5-7 s | From the ground: it streaks down, fires its cyan braking thrusters in the last 2 s, and slams in: shake, dust, boom |
| 7-8.5 s | Smoke hangs in the air and steam hisses from the vent and seams. The camera pushes in slowly on the hatch. A beat of quiet |
| 8.5-9.5 s | The hatch **ejects like a fighter-jet canopy**: explosive bolts flash orange, the hatch rockets off and tumbles away |
| 9.5-12 s | Your soldier climbs out of the hatchway; the camera pulls back to show them drop down and land on the ground, then moves into first person and you have control |

**Landing overhaul (user, 2026-12-20: "impactful, strong, like Michael Bay")** replaces the 7-12 s shots above. The full drop is now 13.2 s of real time *(pacing pass 2026-12-21)*: 12 s of shots plus two slow-motion beats (control limit 18 s). The pod hits at full speed (the burn brakes it from ~210 to ~35 studs/s, then it drops the last few studs); slow motion starts on contact. Shots are timed in story time; `DropRules.storyTime` maps real time to it.

| Story time | Shot |
|---|---|
| 0-1.2 | Establish *(user, 2026-12-20: the player is not seen until the end, so no cabin shot)*: 35 mm, the pod small against the planet's curve |
| 1.2-2.4 | Space: 85 mm slow track, only your pod, cold and dark |
| 2.4-4.4 | Entry *(user reference photo 2026-12-20: a capsule entering the atmosphere)*: 135 mm, side-on, the pod crossing the frame right-and-down at 20 degrees; still in space (black sky, stars), the planet's curve and blue atmosphere band below. A white-yellow glare wraps the shield rim; one smooth continuous wake trails up-left: white-yellow core, orange body, a wide translucent pink-violet fringe (glowing air, not red: red is enemies); no smoke or puffs up here. No orange grade: the heat lives in the glow and the wake. The heat peaks in a **white flash** *(hybrid pipeline)* |
| 4.4-7 | Hero wide *(live cut under the flash; replaces the chase shot, user 2026-12-20)*: 85 mm from the beach, focus on the pod, the operator trails it down through the cyan braking burn |
| 7-7.45 (0.35x) | Hard cut closer, still at ground level, for the slam: white flash, camera punch-in, shake, a dust shockwave racing along the ground, dirt chunks and embers hanging in the air |
| 7.45-8.6 (eject 0.5x) | Close from the side on the hatch through smoke and steam (user); the bolts flash and the hatch blasts clear |
| 8.6-9.5 | Boots: 35 mm on the ground with part of the pod behind; the soldier (first seen here) drops into frame and all you see are his boots (user) |
| 9.5-12 | Hero: focus pulls from the boots to the face as the camera cranes up (35 -> 50 mm); he rises and raises his weapon toward the enemy, turned 30 degrees so the rifle reads in profile; then first person |

**Cinema pass (user, 2026-12-21: "the flow of the craft in space needs to make sense, camera angles, positions, distance, focal length")** replaces everything before the slam and moves the rest 2.8 s later. The full drop is now 16 s real, 14.8 s story (control limit 21 s). The old space shots hung the planet on the camera and used 85-135 mm lenses, so nothing travelled and the stars turned into blobs. Space is now one real place (`Shared/Rules/DropFilm` = flight path and cameras, `client/Outpost/DropSet` = the set): one path, one sun, one planet, all fixed; only the pod and the cameras move.

| Story time | Shot |
|---|---|
| 0-2.4 | Launch: 20 mm inside the cradle, right above the pod. The clamps snap open at 0.5, ice shakes loose, the pod drops away toward the dark planet and the sun breaks over its edge |
| 2.4-4.6 | Pass: 28 mm, a camera hanging still beside the path. The pod tears past the lens and dwindles toward the sunrise; fires and gun flashes on the dark side show where it is going |
| 4.6-7.2 | Entry: 27 to 31 mm flying close alongside, pushing in as the heat builds: thin air, glowing shield, bow shock, flames along the hull, wake. White flash at 7.2 |
| 7.2-9.8 | Beach: 28 to 35 mm at a soldier's eye height, 112 studs out, wet rocks by the lens, smoke columns on the horizon; tilts down with the pod through the cyan burn |
| 9.8 on | Slam, hatch (bolts at 11), boots (11.4), hero (12.3) as in the table above, 2.8 s later |

Rules from this pass: put the camera in the world, never the world on the camera. A wide lens close to the subject makes it huge and keeps the stars small. One hard sun, near-black fill, small loose things for scale. In space the brightness stays 0 (lifting it turns black to grey); push with exposure. On phones the set's lamps and far glow are culled, so ambient is raised and the edge glow hangs 320 studs from the lens.

Sound *(2026-12-21)*: clamps release and a deep rumble in space, the re-entry roar, near silence at the white flash, the braking burn, 0.15 s of silence, then the slam, falling dirt, steam, bolts, boots, the gun being readied. Your own drop plays flat (the cameras sit up to 300 studs away); a partner's pod is heard from where it is.

Cinematography rules *(2026-12-20, "AAA")*: every shot has a lens (full-frame mm -> field of view), per-shot depth of field (off on low graphics), eased moves with lens-scaled handheld drift, an operator that trails moving subjects, and per-shot exposure and grade. Map lighting is the spec's twilight (sun just above the horizon, cool ambient, warm haze), so the cutscene and play match.

- Crater *(user)*: a pile of dirt around a crater. Real terrain, dug by the server at the slam (a 6-stud dish 1.5 deep inside a ring of mud piles, open toward the soldier's exit), so both players see and walk on the same ground.
- Cutscene-only colour grade and bloom; the heat shield glows (a neon shell) and is tinted scorched after the slam.

**When it plays** *(my calls)*

| Situation | What plays | Skip? |
|---|---|---|
| First time ever, even when joining mid-wave | full drop | no |
| Joining again between waves | full drop | yes |
| Joining again during a wave | short drop (3 s: impact, hatch ejects, climb out and drop) | yes |
| "Play again" after a defeat | short drop | yes |

**Rules** *(my calls)*
- "Seen" is saved to the profile only once the player has landed. Leaving halfway means the next join is still the first time.
- Skip is a button on screen plus a key, so it works on phones. It skips only your own drop.
- Landing *(user, 2026-12-17)*: the capsule buries its heat shield about halfway, so the cabin floor sits about 2 studs above the ground and the soldier has to drop down. The hatch is jettisoned, not hinged (user): it flies clear and lands on the ground, then sinks with the capsule. The climb-out-and-drop is a custom animation on the player's avatar copy.
- Each player has their own landing spot, so co-op players no longer spawn on top of each other. You see your teammate's capsule land.
- No wave can start until everyone present has landed. The server times this itself, so a frozen or slow player can't block the other one.
- While dropping you can't move or shoot.
- If anything fails to load, the player still gets control after 21 s at most.
- The empty capsule sinks into the ground after a few seconds.

## Look (approved by the user, 2026-12-17)
Reference: Gemini concept "Titan-Hawk heavy hybrid class" (`D:\osmels-Games\Assets\Capsule\DropCapsule_reference.jpg`), modelled to match in detail. Glow preview: `DropCapsule_glow_v2.png` in the same folder.

Glow only where a part has power or heat, so every light has a reason:

| Part (reference label) | Falling | Braking burn (last 2 s) |
|---|---|---|
| Retro-braking thruster clusters (shoulder pods) | dark | cyan jets, down and outward |
| Roof vent (plasma core cooling) | dim cyan | bright cyan |
| Fuel canisters | cyan gauge window, full | gauge drains |
| Hatch status lamp | small cyan dot | stays; the door blows with an orange flash |
| Ablative heat shield | orange-white heat | cools to scorched |
| Front lens (optical sensor) | unlit | unlit |

Colour rule: cyan = player tech, orange = heat, red = enemies only.

## Hybrid pipeline *(user, 2026-12-20)*
Blender makes offline assets; Roblox plays everything live. Asset slots live in `Shared/Config/CinematicAssets` and start empty: an empty slot keeps the built-in fallback, so the drop always plays.

| Slot | Asset | Fallback |
|---|---|---|
| `sky` (6 faces) | space sky for establish and space; the map's low sun stays up and lights the pod and planet | night sky (ClockTime 0, stars) |
| `planetMesh` | smooth planet MeshPart in `ReplicatedStorage.Assets` | dark Ball |
| `flipbooks.fire` | grayscale flame on black, 8x8, additive (LightEmission 1) | stock fire |
| `flipbooks.smoke` | RGBA smoke and dust, 8x8 | stock smoke |
| `flipbooks.explosion` | fireball on black, 8x8, one shot (hatch bolts) | stock fire |
| `flare` | glare with short rays around the shield rim, white on transparent (BillboardGui) | the particle glow only |
| `trailStreak` | 1024x128 soft-edged wake ribbon with fine lengthwise streaks (Trail, Stretch) | sixteen faint trails inside each other |
| `entryClip` | optional pre-rendered space + entry, max 4.4 s, ends on white. **On hold** (user 2026-12-20): each video upload costs 2,000 Robux and needs ID verification, so every tweak would cost again; Blender makes assets for the live shot instead | live space shots if not loaded by story 2 s |
| `gunRaiseAnim` | R15 draw animation for the avatar copy | coded draw pose (steps aside while an animation plays) |

### Lighting and colour
Per-shot values live in `Shared/Rules/CinematicGrade` (tested). Exposure is added to the map's own. The place uses `Lighting.LightingStyle = Realistic` *(2026-12-21, was Soft)*, and these values are tuned for it.

| Shot (story s) | Clock | Exposure | CC brightness / contrast / saturation | Tint | Atmosphere |
|---|---|---|---|---|---|
| Launch, pass (0-4.6) | own sun, light 4.5, ambient 13,16,26 | -0.2 | 0 / 0.1 / 0.05 | 232,238,255 | off |
| Entry (4.6-7.2) | as above | -0.2 -> +0.4 (u^3) | 0 / 0.2 / 0.1 -> 0.25 | cold -> neutral | off |
| Live wide shots (7.2-11.4) | map (twilight) | 0 | 0.02 / 0.1 / 0.12 | 255,236,218 | full |
| Boots and hero (11.4 on) | map (twilight) | -0.3 | 0 / 0.08 / 0.1 | 255,236,218 | full |

Set `Camera.Focus` to the subject every frame: the engine draws and lights around the Focus, so with it left on the ground low graphics never drew the pod in space. Judge every shot at graphics level 1 and at a high level.

White flash (overlay opacity, cut c = 7.2): rise u^3 over 0.22 s, hold 1 for 0.06 s (the cut happens under white), decay (1-u)^2 over 0.30 s.

Glow rules: only parts with heat or power glow (cyan player tech, orange heat, red enemies and damage only). No large opaque Neon: the heat shell is a tint, at most 0.22 opaque (0.48 still read as a solid orange cap under bloom and the entry exposure). Particle LightEmission at most 0.8 (sparks and additive flipbooks excepted), about 60 visible per emitter at most. Roblox has no HDRI: the Sky and ambient are the environment.

### Blender checklist
- **Flipbooks:** 8x8 frames on one 1024x1024 sheet (128 px a frame). Orthographic fixed camera, effect centred with a 10% margin. View Transform Standard. Fire and explosion: grayscale on black, no alpha. Smoke and dust: Film Transparent, PNG RGBA. Looping fire: 64 frames from the steady middle of the sim. Deliver the 64 PNGs; the sheet is tiled outside Blender.
- **Planet:** UV sphere 64 x 32 (~4k triangles), shaded smooth, origin at the centre, scale applied. UVs fill 0-1; the 2:1 surface map is squeezed to 1024x1024.
- **Debris:** 150-500 triangles, one material, origin at the centre of mass, transforms applied, `blender_checks.py` clean.
- **Export:** FBX, Apply Transform, Forward -Z, Up Y, 1 unit = 1 stud, one material slot per mesh, versioned names. The user imports; scale, axes and the 180-degree flip are checked in Studio.

## Non-goals
- Voice-over, story scenes or player-chosen landing spots.
- Capsule skins (a possible shop item later).
- Drops for mid-wave respawns. Those arrive with revives in Phase 3 and can reuse the short drop.

## Anti-goals
- Any copy of another game's capsule, logo or sounds.
- A first impression ruined by stutter: the capsule and sounds load before the first shot plays.
- Making players wait on every retry.

## Constraints
- The map is still flat ground, so the fall will look plain until the Phase 2 map and sky exist. Landing spots are tagged markers in the map, so the new map only has to move them.
- Capsule model: modelled from profiles in full detail first (no triangle cap on the source, user 2026-12-17). The game copy is baked down afterwards (high-to-low with normal maps) to the project limit of under 10k triangles per MeshPart, as separate Body, Door and Seat parts. The user imports the FBX.
- Effects stay inside the game's limits (2,000 live particles, 4 shadowed lights).
- Sounds: CC0 only.

## Approaches
1. **Played on each player's device (chosen, my call).** The server picks the landing spot and start time and tells everyone once. Each device animates the capsule, using a copy of the avatar for the shots inside it. Smooth, light on the network, and the same pattern the design already uses for explosions.
2. **A real capsule moved by the server.** Everyone shares one object, but it moves in visible jerks at that speed and costs server time.
3. **A pre-made video.** Best picture quality, but it can't show your own avatar.

## Left to the builder
- Exact camera paths, shake and timing within the shots above.
- Shorter shake for players who turn on Roblox's reduced motion setting.
- Landing spot positions until the Phase 2 map.

## Order
After the Phase 1 phone check, before the third-person camera. First step: concept pictures of the capsule for the user to pick from.
