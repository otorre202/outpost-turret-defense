---
date: 2026-12-17
project: "[[Outpost Turret Defense]]"
status: approved (user, 2026-12-17)
tags: [design, spec, retention, rewards]
---
# Reasons to return and to keep playing
Addendum to [[2026-12-15 Outpost Game Design]].

## Intent
Give players a reason to come back tomorrow and to play one more wave today, in our own sci-fi military style. Rewards should feel earned and be worth chasing, without making the game easy or making paying feel required.

## Decided by the user (2026-12-17)
- Find ways to keep players coming back and staying. The TikTok playtime-rewards clip was an example of the goal, not the look.
- Liked all four ideas: Daily Orders, a deployment streak, supply drops while playing, and a service record with medals.
- **Aegis Serum** (name is my call; rename freely): bought, earned or rewarded. Using it instantly refills health and armor, and the player takes no damage for 30 s. Limits, chosen "to not ruin the game":
  - it protects the player only, **never the Command Core**;
  - **one use per wave** per player, and a player carries **at most 2**;
  - it **can't be used while downed** (Revive Kits do that);
  - its points price is high, so it is mostly earned as a reward.
- Rewards include **cosmetics** as well as useful items (I proposed this; the user didn't object).

## Goals
### 1. Daily Orders
- 3 orders a day from Command, e.g. "Down 2 dropships", "Survive wave 8", "Get 150 kills", "Win a wave without the Force Field".
- A new set at **00:00 UTC** every day *(my call: one fixed time for everyone; 7 pm in New York)*. One free swap of an order per day.
- Only orders the game can already do are offered: an order about dropships appears once dropships exist.
- Each pays points + XP. Completing all 3 adds a bonus (an Aegis Serum or cosmetic token).
- **Weekly Order:** one bigger goal (e.g. "Reach wave 15"), resets Monday 00:00 UTC, pays a cosmetic.
- Co-op: orders are personal. Your own kills count for you; "survive wave X" counts for everyone present.

### 2. Deployment streak
- Claim a reward once a day. Days 1-7 grow in value; day 7 is a cosmetic or an Aegis Serum. Then the ladder starts again.
- Missing a day resets to day 1. *(My call; no paid streak savers, which would feel like pressure.)*

### 3. Supply drops while playing
- After **10, 20, 40 and 60 minutes of fighting** in a day, a supply capsule slams down near the player's spot at camp. It reuses the capsule drop's model and impact.
- Only time in a running, unpaused wave counts, so leaving the game idle earns nothing.
- Counted **per day, saved in the profile**, so leaving and rejoining can't farm the early drops.
- Walk to it and press E or tap to open. Each tier has fixed contents (points, ammo, armor refill; the 60-minute drop holds an Aegis Serum). Unopened capsules wait at camp until the next intermission ends.

### 4. Service record and medals *(after 1-3)*
- A career screen: kills, best wave, waves survived, dropships downed, days deployed.
- Medals for milestones (e.g. "100 dropships downed"), each paying a cosmetic or title.

### 5. Cosmetics
- Armor colour, capsule paint, plasma glow colour on your gun and armor, and titles under your name.
- Equipped in a **Locker** screen between waves; your co-op partner sees them.
- **No red or orange plasma glow,** because red marks enemies.
- Earned through orders, streaks and medals. Some can be sold for Robux later, but every one that can be bought can also be earned.

### 6. Aegis Serum
- An inventory item (key 4, a mobile button), usable during a wave.
- Effect: health and armor to full, no damage for 30 s, a plasma shimmer on your armor and a soft screen glow. Your teammate sees the shimmer.
- Points price: about the cost of two weapon upgrades *(placeholder)*. Robux price as a Developer Product, like other consumables.

### Where it all shows
- One **Command** button on the HUD opens a panel with tabs: **Orders**, **Streak**, **Record**, **Locker**.
- A red dot on the button when something can be claimed.
- A short toast when an order completes mid-wave; claiming happens between waves.

## Non-goals
- Random prizes, loot boxes or spin wheels.
- A battle pass (maybe later, once there's enough cosmetic content).
- Leaderboards (separate work).
- Gifting or trading.

## Anti-goals
- Rewards so big that waves become easy.
- Pressure tactics: countdown alarms, paid streak saves, "last chance" pop-ups.
- Paying to beat the game: the serum's limits stay as above.
- Anything that copies another game's look, names or logos.
- A cluttered HUD: one button, one panel.

## Constraints
- All rewards are given by the server; the client only asks. Dates come from server time (UTC), never the player's clock.
- Everything is saved in the player's profile through DataService (`OutpostProfile_v1`), with new fields added by the template so old saves still load.
- Health and armor don't exist yet: the serum is built in Phase 3, when they do.
- The panel must pass the phone layout check (44-pixel touch targets, text 14 or larger).

## Approaches
1. **Everything in the player's profile, checked on the server (chosen, my call).** Orders, streak, playtime and cosmetics are profile fields; dates use server UTC time. One save, protected by the existing session lock, so nothing can be claimed twice across servers.
2. **A separate daily data store.** Keeps the profile smaller, but two saves can disagree and double rewards.
3. **Orders chosen by a live service from outside Roblox.** Lets you change orders without updating the game, but needs a web server and adds a point of failure. Not worth it at this size.

## Build order (my call)
1. Daily Orders + streak + supply drops, paying points and XP (after the capsule drop, which they reuse).
2. Locker and the first cosmetics (armor and glow colours need no new models).
3. Aegis Serum, with health and armor in Phase 3.
4. Service record and medals.

## Left to the builder
- The full order list, numbers and reward amounts (placeholders until playtesting).
- Panel layout within the rules above.
- Serum effects and sound.
