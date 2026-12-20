---
date: 2026-12-19
project: "[[Outpost Turret Defense]]"
status: approved (user, 2026-12-19)
tags: [design, spec, core-loop]
---
# Ship + extraction loop (replaces waves)
Changes the core loop of [[2026-12-15 Outpost Game Design]] (spec v1) — **everything in spec v1 and concept sheets 01–03 still stands unless this doc says otherwise** (see "Carried over from spec v1"). Keeps [[2026-12-16 Capsule Drop Intro]] (the drop now starts from the ship).

## Intent
Each match becomes a risk-versus-reward mission: drop from your ship, hold a beachhead with turrets while the planet gets more dangerous every minute, then decide when to fight your way to a portal and get home with your haul. "One more minute" is the hook. The ship gives upgrades, cosmetics and the shop a real home and makes the game feel bigger than one arena. Inspired by Helldivers and Halo in mechanics only: our own names, art and sounds.

## Decided by the user (2026-12-19)
- Players start on a ship orbiting the planet; both co-op players are on it together.
- On the ship: upgrade armor, weapons, turrets and more.
- Deploy to the planet by drop pod.
- No waves: survive as long as you dare; it gets harder over time; the longer you stay, the more points and XP.
- Get back to the ship through a portal to keep what you earned.
- You never lose items or upgrades, but there must be real stakes: something the player doesn't want to lose.
- Approved my proposals: threat levels, turrets as the beachhead, a portal you must hold, co-op revives, a small part of the points kept on death.
- Going down for good also costs **25% of the XP** earned that run.
- Enemies arrive by **enemy craft** (the spec v1 dropship, plus tanks). The enemies and their craft get a redesign pass.
- Reminded (2026-12-19): dropships, tanks, enemy air support, the SAM site, the rocket launcher and shoot-down crashes are **already designed in spec v1 and concept sheets 02–03**; they carry over. Every enemy craft and tank can be destroyed by players.
- Approved my additions to turret placement (placement rules, range ring, phone buttons, server check, once-per-run with cooldown, petal pod).
- Names: the players are the **Tideline Corps**; their ship is the ***Long Watch***.
- Turret placement: pick a turret, a **hologram** shows its size and where it may go — **amber outline = can't place here, light blue = can place**. On confirm, a **drop pod falls on that exact spot**, breaks apart, and the turret turns and starts scanning for enemies.

## Tutorial (user, 2026-12-19)
- The first time a player spawns on the ship, they **receive their starter weapons first** (spec v1: Plasma Rifle + Plasma Pistol), before any choice, so skipping never costs a weapon (user).
- Then they choose: **do the training deploy** or **skip it**. The choice screen shows exactly what skipping gives up — the XP and points amounts — so they understand the risk before deciding (user). *(my call: pressing Skip asks once more, "Skip and lose 500 XP + 300 points?", with Do training as the highlighted button.)*
- Doing it pays **free XP and upgrade points**; skipping gives those up for good. *(my calls: 500 XP + 300 points, enough for a first weapon upgrade; the training can be replayed later from a ship terminal, without the reward.)*
- **Training starts on the ship: "Check your gear"** (user). Lights on the ship's walls and a guide strip on the floor lead the player, station by station:
  1. **Weapons locker**: see your weapons and change your loadout (Primary / Secondary / Launcher, spec v1).
  2. **Gunsmith**: customize and buy weapons. *(my call: the 300 training points are paid here, so the player buys their first upgrade for real; the 500 XP is paid when they extract at the end.)*
  3. **Turret workshop**: pick the turret you'll take down. *(my call, so the planet part can teach placement.)*
  4. **Drop bay**: step into a pod.
  *(my calls: the guide strip and station lights are cyan (player tech) and pulse toward the next station; a short objective line on the HUD says what to do, e.g. "Check your gear at the weapons locker"; stations are big, labelled and easy to reach on phones.)*
- Players who skip don't get this walkthrough; every station is labelled so they can find it on their own.
- The training deploy is then the player's **first drop ever** (the full, unskippable capsule cinematic), then a short guided run: move and shoot, place a turret with the hologram, survive a small push, call the portal and extract. Nothing can be lost during training. *(my calls)*
- Replaces spec v1's tutorial wave. The save's `TutorialDone` flag is reused; the reward is paid once (`TutorialRewardPaid`).

## Stakes *(my calls, built on the user's rules)*
What's at risk is the run, never your gear:

| On the run | Extract through the portal | Go down for good |
|---|---|---|
| **Haul** (points earned this run) | 100% banked + extraction bonus (+5% per threat level reached) | keep 25% ("insurance") |
| **Xenite** (rare planet-only material) | all banked | **all lost** |
| **XP** (earned this run) | all kept | keep 75% (user) |
| **Extraction streak** (multiplier x1.0 to x1.5, +0.1 per extraction in a row) | +0.1 | reset to x1.0 |
| Items, upgrades, cosmetics | kept | kept |

- **Xenite is the thing you don't want to lose.** It only drops from elite enemies and supply caches on the planet. The higher upgrade tiers (turret tier 2+, armor tier 2+, weapon mods) cost points **and** Xenite. More of it drops at higher threat levels, so staying longer is tempting.
- The haul, Xenite and streak show on the HUD the whole time, so the player always knows what they'd lose.

## The ship *(my calls)*
- Same Roblox place as the planet, parked in the sky out of view: no teleport loading, and co-op stays together.
- The ship is the ***Long Watch***, home of the players' faction, the **Tideline Corps** (names chosen by the user 2026-12-19; checked: not used by a known game). Rooms, compact, readable on phones:
  - **Hangar / spawn**: where you appear on joining; a big window showing the planet.
  - **Weapons locker** (user): see your weapons and change your loadout.
  - **Gunsmith** (user): customize and buy weapons; weapon upgrades (today's upgrade menu moves here). *(my call: armor upgrades live here too until a separate armor station is needed; "customize" means spec v1's per-weapon upgrades now, and cosmetic skins when the retention design's Locker + cosmetics arrive.)*
  - **Turret workshop**: choose and upgrade the turrets you bring down.
  - **Drop bay**: two pods. Step in and the capsule drop plays from inside the pod.
- Co-op: both players ready up in the drop bay and drop together. A player who joins mid-run can drop in to their partner (short drop).

## On the planet *(my calls)*
- **Threat level** 1 to 10, up one every 2 minutes (tunable). Each level adds more enemies, tougher types (elites from level 3) and faster attacks. Rewards per kill scale with it.
- **Beachhead**: you land at your drop zone and build a defense around it with the turrets you brought. That's the tower-defense layer.
- **Turret placement** (user's flow):
  1. Open the turret wheel and pick a turret from your loadout.
  2. A hologram of that turret follows your aim at its real size. **Light blue** = allowed here; **amber outline** = not allowed. *(my calls)* Allowed means: ground slope under 20°, nothing overlapping (turrets, players, capsules, walls), open sky above for the pod, and within 45 studs of your landing zone. A small range ring shows how far it will shoot.
  3. Confirm, and a turret pod falls on that exact spot (≈3 s). It slams in, the shell breaks apart, and the turret powers up, turns and scans for enemies.
  - *(my calls)* Phone: the hologram sits where the screen centre points, with big **Rotate**, **Place** and **Cancel** buttons. The server re-checks the spot before the pod drops (server authority). Each loadout slot can be called once per run; a destroyed turret can be called again after a cooldown.
  - The turret pod is a new, smaller model in the Titan-Hawk's style (same plating and markings), built so its shell splits into petals. It reuses the capsule's fall-and-impact code.
- **Enemies arrive by enemy craft** (user; spec v1 §9–10, concept sheet 03): the **Dropship** flies in from the sea on a spline, hovers and drops a squad (or a Hover Tank, heavy variant), then circles giving fire support at players and turrets. **Hover Tanks** and **Heavy Bots** join at higher threat levels. You see and hear them coming, which warns you before each push. With no Core, landed units go for the nearest player or turret.
- **Shooting them down** (spec v1, concept sheets 02–03): the **SAM Site** (auto, aircraft only), the player's **Rocket Launcher** (launcher slot; lock-on upgrade vs aircraft) and the Guardian's rocket pods. Small arms do 25% to air armour; rockets/SAMs 100%. Destruction follows sheet 03: hit → turret cook-off → burning wreck; aircraft fall trailing smoke, explode on impact, the wreck fades and sinks. *(New, user: a dropship downed before it unloads takes its squad with it — my call: bonus haul + a Xenite chance.)*
- **Enemy redesign** (user, 2026-12-19): sheet 03's Trooper Bot, Heavy Bot, Hover Tank and Dropship are the starting point; they get a redesign pass (concept pictures first, the user may bring references as with the capsule), keeping gunmetal + red optics and the "everything hovers" rule. Whether ground carriers become a separate unit is decided in that pass.
- **Supply drops** (retention design) still land after 10/20/40/60 minutes of fighting per day, and can contain Xenite.
- **Extraction**: from minute 3, either player can call the portal. It opens at one of several extraction points away from the beachhead (60–100 studs). Reach it, then hold the area for **20 s** while it charges and enemies surge. Everyone standing in it when it finishes goes home. Leaving your turrets behind is the tense part.
- **Going down**: in co-op, a downed player can be revived by holding interact for 3 s within 20 s; after that they're out. Solo, going down ends the run. Out = stakes table above, then back on the ship.
- **Result screen** on the ship: time survived, threat reached, haul banked or lost, Xenite, XP, streak.

## Goals
- One run lasts 8–20 minutes for most players.
- Every run gives some progress (at worst 75% of the run's XP and 25% of its haul).
- Phone-friendly: one big "Call extraction" button; portal and haul readable at 667×375.

## Non-goals (this version)
- Multiple planets or mission types (later).
- Losing items, upgrades or cosmetics.
- More than 2 players.
- Story or voice-over.

## Anti-goals
- Copying names, logos, silhouettes, UI layouts, sounds or signature controls from Helldivers or Halo (e.g. no "Hellpod", "Super Destroyer", "Spartan", arrow-code inputs).
- A loss that feels unfair: no instant deaths without warning; the haul at risk is always visible.
- Paying **Robux** to avoid losses (no Robux insurance or revives). The spec v1 Revive Kit bought with points stays.

## Constraints
- Server authority as everywhere: haul, Xenite, streak, threat and extraction are decided and saved by the server. A player who leaves mid-run counts as going down (stops "leave to save" exploits).
- Performance: enemy cap stays within the spec budgets (live particles, shadowed lights); the ship is a small interior.
- The map needs to grow back from the 30% test size, with extraction points and edge spawns tagged in the map.

## Approaches
1. **Ship and planet in one place (chosen, my call).** Instant deploys, co-op stays in one server, reuses all current services. Costs some memory for the ship model.
2. **Ship as a separate Roblox place (teleport).** Clean separation and room for a bigger hub, but loading screens on every deploy, harder co-op and saves across places.
3. **No ship: a menu screen.** Cheapest, but loses the hub feel the user asked for.

## Carried over from spec v1 (adapted to runs instead of waves)
- **Arsenal** (§7, sheet 01): Primary / Secondary / Launcher, starter Plasma Rifle + Plasma Pistol, Plasma MG, LMG, DMR, Sniper, SMG, Rocket Launcher; per-weapon upgrades kept forever.
- **Defenses** (§8, sheet 02): Laser Gun Turret (infantry, radar sweep), Mortar (fixed bubble), SAM Site (air), Force Field. Changes: placed anywhere valid with the hologram + turret pod instead of fixed pads; bought and upgraded **on the ship** instead of in intermission; the Force Field lasts **one deploy** (one run) instead of one wave.
- **Air** (§9, sheets 02–03): Guardian Hovercraft (MG first, rocket pods add-on) and the strikes (Strafing Run, Bombing Run) are kept and called during a run; the tactical map is opened on the planet.
- **Enemies** (§10, sheet 03): as above; their budget now grows with the threat level instead of the wave number.
- **Economy and progression** (§6): points and Robux shop rules, Player Level unlocks, prices; spending moves to the ship. Kill rewards (trooper 10, heavy 25, tank 60, dropship 120) feed the **haul**.
- **Dropped with the waves:** the Core and its repairs, intermission, the wave-survive bonus and wave milestones (replaced by threat levels, haul and extraction bonus).

## What changes in the code we have
- **Kept:** drop pod (model, DropService, cinematic), gun, upgrades, DataService/ProfileStore, Net, retention design, supply drops.
- **Replaced:** PhaseService's waves (Tutorial / Intermission / Wave / Defeat) become a run flow: Ship → Deploying → OnPlanet (threat rising) → Extracting → Result. The robots' fixed routes to the Core become edge spawns that hunt players and turrets.
- **New in this doc:** the ship, threat director, haul/Xenite/streak (saved), portal and extraction, revives, result screen, turret hologram placement + turret pod. **Already designed in spec v1, not built yet:** the other weapons, turrets (incl. SAM), Force Field, hovercraft, strikes, enemy units and crashes.
- **Current plan** (2026-12-17 capsule + retention): finish the drop pod tasks (DropService, cinematic), then stop; the rest moves into the new plan so nothing is built for waves twice.

## Build order *(my call — too big for one plan, so three plans in this order)*
1. **Run flow**: the ship (blockout first), deploy from the drop bay, threat director, haul/Xenite/XP/streak saved, portal + extraction, revives, result screen. Uses today's robots as stand-in enemies.
2. **Turrets**: hologram placement, turret pod (new model), then the spec v1 turrets (Laser Gun Turret, Mortar, SAM Site) and the Force Field.
3. **Enemies and air**: redesign pass from sheet 03 (user picks), then Trooper/Heavy Bots, Dropship, Hover Tank, the Rocket Launcher, crashes per sheet 03, then the Guardian hovercraft and strikes.

## Left to the builder
- Exact threat curve, enemy mix per level, Xenite drop rates, upgrade costs and turret cooldowns (balanced in playtests).
- Ship layout details, extraction point positions.

