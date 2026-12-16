# SDD ledger — plan: docs/superpowers/plans/2026-12-15-phase1-foundation.md
Spec: docs/superpowers/specs/2026-12-15-outpost-game-design.md
Environment: executor has file write access to D:\rojo (device_commit_files) and Studio MCP; NO shell on the device (no git, no task-start/task-done scripts, no file deletion). Tests run in Studio Edit via MCP execute_luau -> TestRunner.runAll(). Commits/branching are done by the user.

Pre-flight:
- T4 (DataService) -> T5/T6: get/spend/addPoints/addXP/setRunWave consumed as declared. OK.
- T5 vs T6: T5 binds the 4 upgrade remotes while OutpostDefense (deleted in T6) still binds them and writes player Points/Salvage. Ruling: execute order T1,T2,T3,T4(code+unit tests),T6,T5; T4's playtest runs after T6 — the old script and DataService would both write player attributes `Points` — cost if wrong: one task out of order, no code impact.
- T3 -> T5/T6: Net.on binds existing remotes; safe once OutpostDefense is unmapped (T6).
Ruling: new shared modules go in `src/common` mapped to ReplicatedStorage.Shared (plan said src/shared/...) — mapping src/shared as a folder would duplicate GunneryConfig/GunRig/UIHelpers inside Shared — cost if wrong: path names differ from plan text only.
Ruling: ServerScriptService.Server is mapped file-by-file (Boot, Services/, OutpostGunnery) instead of the whole src/server folder — executor cannot delete files on the device, so OutpostDefense/init stubs/Hello stay on disk unmapped; user deletes them after the phase — cost if wrong: dead files on disk until deleted.
Ruling: no git branch can be created by the executor; user is asked to create branch `phase1-foundation` before committing — cost if wrong: commits land on main if user forgets.
Ruling: Rojo live sync was disconnected at start (plugin "[Rojo-Warn] Disconnected… WebSocket error"); executor cannot restart `rojo serve`. Pure-logic tests run against an unparented in-memory copy of src/common + src/tests built from the exact files (tools/mount.py, kept in _G.__mount), not the synced tree — cost if wrong: a file that maps differently under Rojo would pass here and fail live; re-run `require(game.ServerStorage.Tests.TestRunner).runAll()` once Rojo reconnects.
Ruling: spec modules may return function(Shared) -> cases; TestRunner.runAll(folder?, shared?) clones Shared per run (fixes BUG-015 cache for shared modules too) — cost if wrong: none beyond API shape.
Task 1: complete (no commits — user commits; tests: TestRunner.runAll in Studio Edit → "PASS 2"; injected failing spec → "FAIL 1/3" proves failure path). Live check of Boot/mapping deferred until Rojo reconnects.
Task 2: complete (tests: runAll → "PASS 16"; RED seen first: "Config is not a valid member of Folder Shared"). Files src/common/Config/GameConfig.luau, Progression.luau (+ specs). Milestone(5).bonusPoints pinned at 200 (100+20w).
Task 3: Ruling: Net only creates remotes when RunService:IsRunning() on the server (template created them at require time) — requiring it in Edit for tests must not add instances to the place — cost if wrong: none; play/live servers still ensure on require.
Task 3: complete (tests: runAll → "PASS 24"; RED seen first: "Net is not a valid member of Folder Shared"; Remotes count in Edit unchanged 14/14). File src/common/Net.luau (+ Net.spec).
Paused after Task 3: asked user how commits should happen (GitHub push vs local Claude Code vs device shell) and to reconnect Rojo.
Rojo reconnected (23:29). Live check: require(ServerStorage.Tests.TestRunner:Clone()).runAll(ServerStorage.Tests) → "PASS 24" on the synced tree; ServerScriptService.Server has Boot + Services; Shared has Config/GameConfig, Config/Progression, Net; no duplicate scripts. Ruling: runAll() with no args falls back to ServerStorage.Tests when the runner is a parentless clone (failed with "attempt to index nil with GetDescendants") — cost if wrong: none.
Still no device shell (no device_bash tool) — commits remain the user's until a commit route is chosen.
