---
date: 2026-12-15
project: "[[Outpost Turret Defense]]"
status: draft-for-approval
tags: [design, spec]
---
# Outpost Turret Defense: Game Design v1

## 1. Intent
A first-person, sci-fi **beachhead defense**. Enemy dropships come in over the sea at twilight and land bots and tanks, then circle overhead giving fire support. You hold a cliff-top camp with your own weapons, turrets you place and aim, a patrol hovercraft, and called-in air strikes. Between waves you choose what to buy, where to build, and when the next wave starts. The fantasy is *Beach Head*, rebuilt as a modern Roblox shooter: readable, punchy, and smooth on mid-range phones.

**Success looks like:** a run you want to push one more wave; every purchase changes how the next wave plays; 60+ enemies, aircraft and explosions on screen without frame drops.

### Goals
- Solo or co-op with a friend, in the same server and the same camp.
- Survive timed waves; progress persists (weapons, upgrades, turrets, hovercraft, strikes). Only the wave count resets on defeat, and enemies keep getting stronger.
- Meaningful prep phase: shop, build, aim turrets, then start the wave yourself.
- Air threat as a core pillar: dropships must be answered with rockets, SAMs, the hovercraft or strikes.

### Non-goals (v1)
- PvP, matchmaking with strangers, more than 2 players.
- Multiple maps (one handcrafted beachhead; the systems allow more later).
- Vehicles the player drives.
- *(Third person was a non-goal until 2026-12-16; it is now an optional view: see [[2026-12-16 Third-Person Camera Design]].)*

### Anti-goals (would be a failure even if it works)
- Robux that makes the game *required* to pay for: everything bought with Robux must also be earnable with points or by levelling up (user's decision 2026-12-15: Robux can buy weapons, support systems, ammo, upgrades and armor at any time).
- Frame drops in big waves, and waves that are slideshows on phones.
- Turrets doing all the work so the player can stand still (turret caps and enemy counter-play exist for this).
- Unreadable combat: enemies and aircraft must stand out against the twilight scene.

## 2. Approaches considered (enemy and unit architecture)
1. Humanoid characters + PathfindingService (today's code): fastest to build, but the ceiling is ~25–30 units and aircraft still need separate code.
2. **Lightweight agent system (chosen):** one server loop moves all units along authored lanes and flight splines; bots use AnimationController (no Humanoid); hits register against simple hitbox parts. It handles ~60–100 units with one pattern for ground and air. It costs about a week of extra upfront work and replaces the current robot code.
3. Server state with client-rendered units: the best performance and the most complexity; not needed at a 2-player scale.

Chosen by the user: **option 2**.

## 2b. First-time player: tutorial wave
- A brand-new profile starts with the **starter loadout: Plasma Rifle (primary) + Plasma Pistol (secondary)**. The existing Plasma MG is repurposed: its rig, belt and reload systems become the Plasma Rifle's foundation, and the MG itself returns later as an unlockable heavy weapon.
- **Wave 0 (tutorial):** a short, easy guided wave with on-screen prompts, in this order:
  1. move, aim and shoot (a few slow troopers);
  2. reload and swap weapons;
  3. armor vs health;
  4. a single dropship to shoot down (the launcher is lent for this step only);
  5. place a free Laser Gun Turret and aim its sweep;
  6. open the shop and buy an upgrade with the points earned;
  7. start Wave 1.
- It can't be failed (the Core can't drop below 50%, and the player is revived instantly). It is shown once per profile and can be replayed from Settings.
- After the tutorial the real waves begin, with a shop visit before Wave 1.

## 3. Core loop
```
INTERMISSION (no time limit) -> shop / build / aim turrets / repair -> [Start Wave] (co-op: both Ready)
WAVE (timer) -> dropships land squads + tanks, dropships circle for support -> timer ends: survivors retreat
WAVE SUMMARY -> salvage + milestone rewards -> INTERMISSION
DEFEAT -> wave count resets to 1, everything owned is kept -> enemies scale with career power
```
- **Wave timer** *(my call)*: 2:30 at wave 1, +10 s per wave, capped at 5:00. Spawning stops at 75% of the timer. At 0:00 the surviving ground units retreat to the beach and get extracted; dropships leave. Surviving to the timer = wave survived. Kills during the wave still pay.
- **Milestones:**
  - every 5 waves: a salvage bonus + a full ammo refill;
  - every 10: a chance (25%) of a free Strafing Run;
  - every 25: a free Bombing Run (rare);
  - shown in the wave summary.

## 4a. Health and armor
- Two meters: **Armor** (absorbs damage first) and **Health**.
- **Health** refills to full at the end of every survived wave.
- **Armor** does **not** refill by itself. Lost armor is refilled by **buying an armor refill** in the shop between waves (points, or Robux at any time).
- **Armor durability upgrade:** raises max armor, from 50 (first purchase) to a cap of **150** across 5 levels *(cap is my call; you asked for a limit)*. Upgrades are permanent; refills are consumable.

## 4. Players, death and revive
- **1–2 players** per server *(my call, from "a friend"; the systems allow up to 4 later)*. Private server or invite; MaxPlayers = 2.
- **Downed state:** at 0 HP you go down and get a **30 s** bleed-out timer *(my call)*. While downed you can crawl slowly and can't shoot.
- **Co-op revive:** the teammate holds Interact (E / tap) for 4 s within 6 studs; the reviver can't shoot while reviving. The revived player gets 40% HP.
- **Revive Kits** (bought with salvage, carry 2 max): in solo they auto-use when you go down; in co-op they let you self-revive.
- **Timer runs out:** you **spectate** your teammate (or the camp camera in solo) until the wave ends, then respawn free at intermission. Or buy **Instant Redeploy** (Robux Developer Product) to respawn now at the camp.
- **Defeat:** the Command Core reaches 0 HP, **or** no player is still in the fight (solo: you bled out without redeploying; co-op: both players are down or spectating at the same time).

## 5. Progression and persistence (DataStore, session-locked profile)
- **Saved per player:**
  - salvage;
  - unlocked weapons + their upgrade levels;
  - owned turrets + upgrade levels + their pad placements;
  - hovercraft + upgrades;
  - strike inventory;
  - revive kits;
  - reserve ammo;
  - best wave; career stats;
  - the current run's wave number (saved at every intermission).
- **On defeat:** only `RunWave` resets to 0. Destroyed turrets and the hovercraft are restored at the next intermission (repair cost waived after a defeat).
- **Enemy scaling:** `EnemyLevel = wave + floor(CareerPower / 10)`, where CareerPower is the sum of all upgrade levels you own. Health, damage, armour and squad budget scale from EnemyLevel. In co-op, budget ×1.6 and health ×1.25.
- **Co-op ownership:** salvage, weapons and turrets are personal. The camp, Core and pads are shared. The host's turrets load onto their saved pads first, the guest's fill the free pads, and any leftovers wait in the guest's inventory. Kills pay the killer; wave and milestone rewards pay both.

## 6. Economy (all numbers are tuning placeholders in one config module)
- **Two ways to pay:** in-game **Points** (earned) and **Robux** (bought). Every item has a points price; most also have a Robux price.
- **Player Level (XP):** XP from kills, waves survived and milestones. Each weapon and support system has an **unlock level**; reaching it unlocks the item **free**. Before that level you can buy it early for a **higher points price**, or with Robux.
- **Points shop: between waves only. Robux shop: any time**, including mid-wave (weapons, support systems, ammo, armor refills, upgrades), per your decision.
- Upgrades bought for any weapon are **kept forever**, including the starter Plasma Rifle and Pistol.
- (The design text below says "salvage"; read it as **Points**.)
- **Salvage**, earned from kills (trooper 10, heavy 25, tank 60, dropship 120), the wave-survive bonus (50 + 15×wave) and milestones. Spent **only in intermission**.
- **Score** is for display and the leaderboard only.
- Price bands *(placeholders)*:

| item | price |
|---|---|
| weapon unlock | 600–2,500 |
| weapon upgrade level | 150 → ×1.35 per level |
| reserve ammo | priced per magazine |
| turret | 800–2,000, upgrade levels 200 → ×1.4 |
| Force Field (per wave) | 500, rising slowly with wave; durability/radius upgrades 300 → ×1.4 |
| hovercraft | 3,000; rockets add-on 1,500; salvo upgrades 2,000 and 3,500 |
| Strafing Run | 2,500 |
| Bombing Run | 4,000 |
| Revive Kit | 400 |
| Core repair | per 10% |

## 7. Arsenal (loadout: Primary + Secondary + Launcher, keys 1 / 2 / 3)
| slot | weapons | notes |
|---|---|---|
| Primary | **Plasma Rifle (starter)**, Plasma MG (repurposed, unlockable), Assault Rifle, LMG, DMR, Sniper Rifle | DMR and Sniper use scopes; MGs use belts or boxes |
| Secondary | **Plasma Pistol (starter)**, SMG | the Pistol has infinite reserve; it's the safety net |
| Launcher | Rocket Launcher (dumb-fire) | upgrade: lock-on vs aircraft, blast radius, reload |
- **Per-weapon upgrades:** damage, fire rate, magazine, reload speed, reserve capacity, plus one special per weapon (e.g. Sniper pierce, LMG belt size).
- **Reserve ammo runs out**; it's refilled in the shop (milestone refills too). The Sidearm never runs dry.
- **Damage types:** small arms deal **25%** to air armour; rockets and SAMs 100%. **Hit location never matters for rockets:** a player rocket does the same damage anywhere on a tank (no front/rear armour). Small arms deal reduced damage to tanks (25%).
- Built with the roblox-fps-weapon and roblox-fps-gunplay skills: server-authoritative fire, pose stack, recoil patterns, per-gun settings tables.

## 8. Defenses (placed on pads around the camp, intermission only)
- **Build zone:** 16 pads on a ring around the camp (10 ground pads, 6 high pads on bunker roofs) *(my call)*. Turrets snap to pads, with range rings shown while placing. The pad count can be raised by a camp upgrade.

| turret | targets | how it works | upgrades |
|---|---|---|---|
| Laser Gun Turret | **foot soldiers only** (no tanks, no aircraft) | **Sweeps like a radar** left↔right across a direction **you choose** (center direction + sweep width set on the tactical map). Fires at the first trooper or heavy its sweep finds within a **fixed detection limit** (short by default: 30 studs). | detection range (→70), damage, fire rate |
| Mortar | ground | **Fixed:** fires automatically when an enemy enters its detection **bubble** (radius around the turret); no aiming. Shells fly a ballistic arc. | detection radius, damage, fire rate, **splash radius** |
| SAM Site | aircraft only | auto, inside its detection radius | detection radius, damage, reload |

**Mortar damage rules:**
- Splash damage is aimed at foot soldiers, who take full splash damage.
- A tank caught in the splash takes **a little** damage (15% of the splash value).
- A **direct hit** on a tank does more (50% of shell damage), but **a single shell can never kill a tank**: one hit can't take a tank below 1 HP. Tanks are finished by rockets, the hovercraft's rockets or strikes.

**Force Field (camp shield, consumable per wave):**
- Bought during intermission; covers the camp in a dome. It is active for **one wave only**: it switches **off when that round ends**, and you must **buy it again** before the next wave if you want it.
- **Durability:** enemy fire hitting the dome drains it. The dome visibly weakens (flicker, colour shift from blue to red) and **turns off** at 0.
- **Effect:** enemy fire can't pass through while it's up. Enemies that **walk into the bubble take damage** over time.
- **Upgrades** (persistent): durability (more HP), **radius** (covers more of the camp and pads).

- Enemies fight back: Heavy bots and tanks prioritize turrets and the hovercraft. Turrets have HP; destroyed turrets come back at the next intermission for a repair fee.
- **Tactical map:** a top-down view of the battlefield, used to set each laser turret's sweep direction and width, and to call air strikes. Opened from the build menu (intermission) or the strike item (during a wave).

## 9. Air
- **Enemy Dropship:**
  1. flies in from the sea on a spline;
  2. hovers at a landing zone and drops a squad (or a tank, for the heavy variant);
  3. then circles the battlefield on a support orbit, firing at players and turrets;
  4. leaves when the timer ends.

  It has health and armour: small arms 25%, rockets / SAMs / hovercraft rockets 100%. Shot down = a crash effect on a spline + a salvage burst.
- **Player Hovercraft (Guardian):**
  - patrols a set loop around the camp and engages enemies;
  - when first bought it has **only its machine gun**, which engages all ground enemies;
  - the **Rocket Pods** are a separate purchase. Rockets fire **only at tanks and enemy dropships/hovercraft**, never at foot soldiers;
  - the salvo upgrade goes **2 → 4 → 6** rockets per volley (6 max);
  - upgrades: damage, health, rocket pods add-on, salvo size;
  - enemies can shoot it down;
  - out of rockets: returns to base and rearms. It is back at the next intermission, or after **5:00** of wave time, whichever comes first.
  - Shot down: rebuilt at the next intermission (repair fee).
  - Co-op: one per player, so at most 2 in the air.
- **Air strikes** (inventory items, bought in intermission, used any time during a wave):
  - **Strafing Run:** on the tactical map, drag a line (fixed length). A gunship flies it 3 s later and hits the ground along the line.
  - **Bombing Run:** tap a point. A bomber drops a carpet of bombs along a short line through that point, 4 s later.
  - Both hit enemies only (no friendly fire on players or turrets). Strike aircraft can't be shot down.

## 10. Enemies (lightweight agents, server-simulated)
**Every vehicle and craft hovers.** Enemy tanks, dropships and the player hovercraft float above the ground on thrusters (bob, tilt into turns, dust and wash under them). They touch the ground **only when destroyed.** Infantry bots walk.
| unit | role | weak to |
|---|---|---|
| Trooper Bot | rifle infantry; pushes along lanes toward turrets and the Core | everything |
| Heavy Bot | slow; shoulder rockets aimed at turrets and the hovercraft | DMR/sniper headshots |
| Hover Tank | hovers along the central road; cannon vs turrets and the Core | rockets (same damage anywhere), strikes |
| Dropship | delivery + air support | SAM, rockets, hovercraft |
- **Waves are built from a budget** (EnemyLevel-scaled) spent on squads; tanks appear from wave 4 and Heavies from wave 3.
- **Movement:** authored lanes (3 ground approaches) from the beach landing zones, with flocking spacing.
- **Fire:** units shoot with server raycasts at intervals with spread; effects are drawn on clients.
- **LOD:** full animation within ~150 studs, reduced animation rate beyond, low-poly model past ~300.

## 10b. Destruction and wreck cleanup
- **Aircraft shot down** (dropships, the player hovercraft): they break off their path, roll and fall on a short spline with a **trailing smoke and fire plume**, then **explode on impact** with a ground flash, debris and a scorch decal.
- **Tank destroyed:** a main explosion, then an ammunition cook-off: the **turret is blown into the air** (a T-72-style "jack-in-the-box") trailing smoke, tumbles and **lands beside the hull**. The hull drops to the ground (hover off), burns, and a **smoke column** rises from it.
- **Bots destroyed:** collapse with a spark burst (no ragdoll physics simulated on the server; a canned collapse animation).
- **Cleanup (performance):** after a short linger (wrecks 8 s, bots 3 s) wrecks and bodies **fade out and sink into the ground**, then return to an object pool. No physics debris stays in the world. Smoke and fire emitters stop first so the fade looks natural.
- All destruction effects run **on clients** from one server "Destroyed(id, kind, pos)" event. The server only does the damage and the gameplay state.

## 11. Map: sci-fi beachhead at twilight
- **Layout:** the camp on a raised **bluff** facing the sea to the south; Command Core at the centre with bunkers, the pad ring and an ammo/shop terminal. Below it, a **beach** with 3 dropship landing zones; three approaches up the bluff:
  - west ravine (tight, verticality);
  - central causeway road (the tank lane);
  - east dunes (open, long sightlines).

  The sea and offshore rock spires are the air approach. Cliffs, wrecked landing craft and energy barriers on the flanks close the play space.
- **Scale** *(my call)*: ~700 × 700-stud playable area. Camp ~90 studs across. Beach-to-Core ~250 studs, so ~25 s for a trooper.
- **Twilight look:**
  - a low alien sun on the horizon;
  - a teal/orange palette;
  - a **custom skybox**: a ringed gas giant + a second moon + a dense starfield, rendered in Blender as a 6-face cubemap;
  - client-side **shooting stars** (occasional sky streaks), an aurora shimmer, sea haze (Atmosphere);
  - bioluminescent shoreline accents;
  - camp lights with a few shadowed lights only.
- **Environment art:**
  - terrain beach, wet sand, rock cliffs (layered large rocks);
  - sparse alien flora (low triangle count, instanced);
  - sci-fi modular kit: bunkers, walls, barriers, landing-craft wrecks, comms towers, all from Blender with clean topology.
- Built with roblox-map-builder (greybox from layout data → terrain → kit → lighting preset → dress → audit).

## 11b. Visual theme (player tech)
All player-side tech (guns, turrets, mortar, SAM, the force field, the hovercraft) is **plasma-themed, grounded in realism**. Real-world forms and mechanics (receivers, belt feeds, barrels, recoil, hydraulic mounts, armour plates) are combined with plasma elements: glowing cyan/teal energy cells and coils, plasma bolts and tracers, heat vents and shimmer, emissive panel lines. Enemy tech uses a contrasting palette (red/orange optics, dark gunmetal) so friend and foe read instantly.

## 12. UI
- **HUD:** health, ammo (magazine / reserve), weapon slots, wave timer, Core HP, salvage, squadmate status, airstrike items.
- **Intermission terminal** (walk-up or key): Shop tabs (Weapons, Upgrades, Defenses, Air, Support, Supplies), Build mode, Tactical map, Ready / Start.
- **Downed / revive** prompts; the spectate bar with Redeploy (Robux); the wave summary with milestone rewards.
- **Mobile:** full touch controls plus a scope/aim button and strike buttons; passes the UIAudit checks.

## 13. Monetization (Roblox rules)
- **Robux can buy, at any time:** weapons, support systems (turrets, hovercraft, strikes, force field), ammo, armor refills, armor and weapon upgrades, and the Instant Redeploy.
- Permanent items (weapon unlocks, upgrade levels) are Developer Products whose grant is written to the player's profile. Consumables (ammo, armor refills, strikes, redeploy, force field) are Developer Products too.
- One idempotent `ProcessReceipt` handler records each purchase id in the profile *before* granting, so a retry never double-grants and a crash never loses a purchase.
- Prices are shown in the shop beside the points price. Nothing is random (no loot boxes).
- Everything bought with Robux can also be earned (points or level), so free players can reach everything.
- **Shop rules (user, 2026-12-17):** Robux **points packs** and a cheap (under 10 Robux) **2× points pass**. Tapping something you can't afford shows the shortfall ("You need 40 more points") with a **Get points** button that opens the purchase of the smallest pack that covers it; the Roblox prompt never opens by itself (user: "not too pushy"). After a pack is bought for an item, the server grants and saves the points first, then buys the item if it still can; otherwise the points stay.
- **Visible offers:** paid and unlockable things show in the game, not only in menus: cosmetics your partner sees, capsule paint during the drop, and empty turret pads showing a hologram of a turret you could place.

## 14. Performance budgets (checked by the game-audit skill)
| item | budget |
|---|---|
| active ground units | ≤ 70 solo / ≤ 90 co-op |
| aircraft | ≤ 6 enemy + 2 player |
| unit triangles | trooper ≤ 2.5k, heavy ≤ 3.5k, tank ≤ 6k, dropship ≤ 8k (+ low LODs) |
| projectiles | pooled; tracers as Beams; no per-bullet server Parts |
| effects | ≤ 2,000 live particles; ≤ 4 shadowed lights |
| world | ≤ 12k parts in the map (bake modular pieces); terrain for the ground; StreamingEnabled with the camp persistent |
| client frame time | P99 ≤ 33 ms in a stress wave (phone emulator for layout, real phone for performance) |
| server heartbeat | ≤ 16 ms |

## 15. Technical architecture (roblox-game-architecture skill)
- **Rojo layout:** Shared / Server / Client services, one boot script per side, the Net module (remotes created in code, validated, rate-limited), ProfileStore-style session-locked data.
- **Services:**
  - Server: RunService (phases, timer), ProfileService, EconomyService, ShopService, BuildService, TurretService, AgentService (ground units), AirService (dropships, hovercraft, strikes), CombatService (hits, damage types), ReviveService, MonetizationService.
  - Client: Input, Weapon (existing GunClient folded in), UI, TacticalMap, Build, Spectate, FX.
- **Existing code:** GunRig / GunReload / gunnery are kept and moved into the Weapon service. `OutpostDefense.server.luau` is replaced by the RunService + AgentService (its working pause/phase logic is ported).

## 16. Build phases (each ends with a playtest and a game-audit run before the next starts)
1. **Foundation:** restructure into services, Net, data profile; port the current gun and wave loop.
1b. **Optional third-person camera** (added 2026-12-16): shoulder camera, view toggle, aim zoom, crosshair-true shots, aim replication.
2. **Map greybox + lighting:** beachhead layout, terrain blockout, camp and pads, twilight lighting + skybox placeholder.
3. **Agents + waves:** troopers, heavies and tanks on lanes, the wave timer and retreat, Core damage, downed / revive / spectate.
4. **Defenses:** pads, build mode, the Laser Gun Turret / Mortar / SAM, the Force Field, the tactical map.
5. **Arsenal:** loadout, the new weapons (greybox models first), reserve ammo, shop UI.
6. **Air:** dropships (delivery + support), SAM, rocket lock-on, the player hovercraft.
7. **Strikes + monetization:** strafing / bombing runs, Instant Redeploy.
8. **Art pass:** Blender models (weapons, units, aircraft, kit), skybox, environment dressing.
9. **Balance + performance:** simulated waves, stress tests, tuning.

## 17. Left to the builder (decided during implementation, logged in the vault)
- Exact numbers in the config tables (damage, HP, prices, timers): playtest-tuned.
- Spline shapes, landing zone positions and pad positions: set during greybox.
- Model art details within the budgets.

## 18. My calls (please check)
2-player cap; a 30 s bleed-out; the 2:30→5:00 wave timer; milestone frequencies; 16 pads; small arms at 25% vs air; Sidearm with infinite reserve; strikes can't be shot down and have no friendly fire; one hovercraft per player; repair costs waived after a defeat.

Changes after review 3 (2026-12-15): first-time tutorial wave; starter Plasma Rifle + Plasma Pistol (Plasma MG repurposed); Player Level with free unlocks and early buy at higher points prices; Robux can buy weapons, support systems, ammo, armor and upgrades at any time; armor meter + health meter, armor refilled by purchase, armor durability upgrade capped.

Changes after review 2 (2026-12-15): rockets do the same damage anywhere on a tank (no directional armour); all vehicles and craft hover and only touch the ground when destroyed; crash smoke trails + impact explosions; T-72-style turret cook-off; wrecks fade and sink for performance; plasma + realism theme for all player tech.

Changes after review (2026-12-15):
- The **Sentry and Laser turrets are now one turret**, the **Laser Gun Turret**: a radar sweep in your chosen direction, foot soldiers only.
- The **mortar is fixed** (bubble-triggered) and its splash damage is mostly against infantry; a single shell can't kill a tank.
- The **hovercraft starts MG-only**; rockets are an add-on that targets tanks and aircraft only.
- Added the **Force Field**, a per-wave consumable with persistent durability and radius upgrades.
- **My calls in these changes:** tank splash at 15%, a direct hit at 50% (a single shell can never take a tank below 1 HP), and enemies inside the dome taking damage over time.
