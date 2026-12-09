# Changes in this version

## Overworld dungeon entrance is a normal door again
- The first dungeon entrance in `scenes/maps/world.tscn` no longer spawns the staircase visual. `scripts/dungeon/dungeon_entrance.gd` now draws the normal 96x96 `dungeon_entrance.png` door/portal at the collision point instead, while keeping the proximity `Press F` prompt and travel behavior.
- Internal room doors and floor exits still use the torch-lit staircase system; only the overworld entrance was changed.

## Intense battle music
- Regular battles (`enemy_battle`, `dodge_battle`) now use an intense battle mix instead of the calmer exploration-style battle loop: the `battle` music id plays the heavier boss track with a slight pitch raise and louder mix.
- Boss battles still use the boss theme at its normal pitch (and a bit louder), so boss fights remain distinct from regular encounters.
- `AudioManager.play_music()` now supports per-track pitch via `MUSIC_PITCH`, and non-battle tracks reset to normal pitch.

## Login input casing fix
- Login/register inputs no longer appear forced-uppercase: the `login_register.tscn` font resource that was mislabeled as Nunito but pointed to the all-caps Upheaval font now points to `Nunito-Bold.ttf`, so typed usernames/passwords keep their entered casing while the UI keeps the same bold styling.

## Staircase doors, hover outlines, and full dungeon connections
- Interior dungeon/room doors are now lit staircases: `scripts/dungeon/staircase_door_visual.gd` reuses the dungeon staircase art, adds two aligned torches with warm flickering `PointLight2D`s, and fades in a glowing outline while the player is within the door trigger.
- `scripts/dungeon/room_door.gd`, `floor_exit.gd`, and `dungeon_entrance.gd` all share the new `DoorPrompt` (Nunito Bold, dark outline, centered above the staircase). Prompts only appear on proximity, keep their lock text/colour, and the collected `interact` action still travels through `DungeonManager`.
- Floor 2 rooms D/E/F/G/H gained return staircases to the hub (`ReturnToFloor2` + `RoomDReturn`..`RoomHReturn` markers). The hub gained `RoomEEntrance`..`RoomHEntrance` staircases for those markers plus a `ReturnToFloor1` staircase, and Floor 1 gained a `Floor2Return` spawn marker.
- Removed the old flat door-pad polygons and the duplicated hand-placed `Floor2Entrance*` staircase props; the staircase visual is now generated at each door position. Room D's `Floor2EntranceE` prop was removed the same way.
- The Floor 1 `Floor2Entrance2` floor exit is no longer invisible and now shows its locked/unlocked prompt and staircase. Added `DungeonManager.can_enter_boss_floor()` so floor exits can style the locked state before entering.
- Random enemy spawners now keep their distance from every `room_door`/`floor_exit` staircase, not only the room's main entrance, so enemies do not spawn on top of the new doors.

## Priestess smarts, Hellboss finale, ending & credits, Antichristos nerf
- **Priestess support rework** (`enemy_battle.gd`, `priestess.gd`):
  - Her skills panel is **hidden by default**; press **P** to show/hide it. Her support keeps working while it is hidden.
  - She now **levels faster than the hero** (2 levels per player level + 1) and every ability scales harder per level (Mend +4 HP, Aegis +6 shield, Blessing +2% per level). Her out-of-battle healing also grows with her level.
  - She **chooses the skill the hero needs most** instead of cycling: low HP -> Mend, then Siphon if Mend is recharging; wounded -> Siphon; healthy -> Aegis when unshielded, Blessing when unbuffed. Siphon is now an active drain that heals and chips the enemy (never the killing blow).
  - Buffs are consistent: Aegis stacks as a shield, Blessing always refreshes to its full 3-turn duration, and each skill uses one shared cooldown.
- **Final boss: Nick Bielzabub, Lord of the Catwalk** (`scenes/enemies/hellboss.tscn`, `hellboss.gd`, `NickBielzabub.tres`):
  - New Hellboss Layer map (`scenes/maps/levels/Floor 3/hellboss_layer.tscn`) reached from a gate in the Sanctum (`room_h.tscn`). The Sanctum is now the "Sanctum of the Stolen Princess".
  - His Pokemon girlfriends join the battle: **Casiphia** resurrects him **once** at 50% HP, and **Porcillion** heats up every other boss turn, raising his horniness damage and adding aimed heart shots to the dodge patterns.
  - New hell-themed dodge patterns (catwalk runways, homing hearts, hellfire rain) and boss speech lines.
- **Ending & credits** (`scenes/main/ending.tscn`, `ending.gd`): the Hellboss Layer hands over to a full ending after the final win, with a scrolling credits roll and a return-to-menu button. The same scene doubles as a Credits screen from the main menu (no spoilers before the finale).
- **Story**: the main quest is now explicitly to rescue the Princess from the demon Nick Bielzabub. The Priestess's tutorial and companion dialogue, the Sanctum banner, the Room H objective, and the final boss dialogue all point to it. The Princess appears in the Hellboss Layer as a captive.
- **Antichristos Petros Kapunis nerfed** (`dodge_battle.gd`): he now uses **3 unique patterns** - Sigil (medium), Judgment (hard) and Sermon (hardest) - on a `medium -> hard -> medium -> hardest` rotation, so the hard patterns only appear every 2nd enemy turn. Speeds, projectile counts, rage acceleration and read windows were all softened.

## Dungeon autosave, Antichristos battle presence, Priestess UI, slower EXP
- Entering a dungeon or moving into a new room now autosaves: full progress is written and the respawn checkpoint is refreshed (`dungeon_manager._autosave_area_entry`), including room-to-room door transitions and floor changes.
- Antichristos Petros Kapunis now appears in `enemy_battle.tscn` at the player's own sprite scale, wearing the same pulsing violet-black aura (with drifting wisps) as his world encounter.
- Antichristos now lines up with the regular enemy model by default; `EnemyBattle.antichristos_battle_position` in the Inspector overrides his position when set.
- The Priestess battle panel was redesigned to match the battle HUD: framed portrait, name/level header, role subtitle, divider, and color-coded shield/blessing status with icons.
- The Priestess panel now lists her support abilities (Mend, Aegis, Blessing, Siphon) with level-scaled values.
- The player EXP curve is now much steeper (150 + 100*(N-1) + 20*(N-1)^2), so leveling is slow and the player stays well below the level of dungeon enemies.

## Priestess battle support, depth fix, and Antichristos rework
- Fixed the Priestess companion draw order: the player and companion now sit on a raised depth layer (player z 4, companion z 3/5 with hysteresis), so she can no longer vanish behind walls or enemies that share the world's z 0, and she still sorts correctly in front of/behind the player.
- The Priestess now joins battles as a support ally (visible beside the player):
  - Heals every player turn, scaled with her level (her level always equals the player's).
  - Converts 0.4% of the damage the player deals into healing (accumulated so small hits still count).
  - Every 2 turns she alternates a damage-absorbing shield and an attack blessing, both scaling with her level.
  - Each assistance shows a speech bubble with a unique line per action (shuffle-bag so lines don't repeat until exhausted), plus a status readout for active shield/blessing.
- Antichristos Petros Kapunis no longer uses the 2.2x dungeon scale (now 1.0, normal size); the Minotaur's 2.0x scale is untouched. He also gained a pulsing violet-black aura with drifting dark wisps.

## Room G boss: Antichristos Petros Kapunis
- New boss scene `scenes/enemies/antichristos.tscn` using the existing Antichristos sprite set (`resources/mobs/Antichristos.tres`), placed at the Gilded Vault boss spawn.
- Approaching him locks player control, plays an intro dialogue, then forces the boss battle. The Sanctum door (`room_h`) stays locked until `f2_antichristos_defeated` is recorded.
- Unique dodge ritual in `dodge_battle.gd`: sigil cross, confession wall, aimed judgment spears, genuflection ring, and sermon lanes. Rage increases projectile speed.
- `enemy_battle.gd` gives him rage stacks (+7% damage each, capped at 10) and a small self-heal every time he hits the player, plus battle speech bubbles about his "true god". His counterattacks rotate through a named litany (Profane Lance, Triad of Idols, Crown of Stars, Martyr's Wrath) that grows extra spectral spears with rage, and at half HP he enters a phase-2 rage burst.
- Added `scenes/maps/levels/Floor 2/rooms/room_h.tscn` as the Sanctum of the Final God, with a return door to the Gilded Vault and a final-boss dais/spawn marker.

## Dungeon level scaling: room clears and boss kills raise boss + enemy levels (all floors)
- One shared `Session.dungeon_level` starts at **1 on floor 1** and **CONTINUES across floors/rooms**; it is never reset when changing floors. Floor 2 carries Floor 1's level forward and adds one step for the new floor.
- **The last level of Floor 1 is 4:** 1 at entry, then +1 per trial room — room_a → 2, room_b → 3, room_c → **4**. **Floor 2 starts at 5** (+1 on entry), **defeating the Minotaur adds +1 → 6**, then each Floor 2 room clear adds +1: room_d → 7, room_e → 8, room_f → 9, room_g → **10**.
- **+1 dungeon level every time a player clears a room or defeats a boss** (clamped to `Session.MAX_DUNGEON_LEVEL` = **10**; tracked once per room via `cleared_spawns` `room_cleared:*`, persisted in saves). `DungeonManager.FLOOR1_LAST_LEVEL` (= 4) / `FLOOR2_FIRST_LEVEL` (= 5) pin the floor boundary, and completing the Floor 1 trials sets the level to exactly 4.
- **Floor 2 rooms:** puzzle rooms D/E/F raise the level on `puzzle_solved`; room G when its enemies are all defeated. The Minotaur spawns at the Floor 2 entry level (5) and its defeat raises the level to 6. A completed-boss save that is still below 6 is lifted to 6 on the next Floor 2 load.
- **Enemies and bosses gain 2 levels for every dungeon level** (`Session.get_enemy_level` / `Session.scale_enemy_stat`). Dungeon levels 1→4 give enemy levels 1, 3, 5, 7; the Floor 2 entry Minotaur is enemy level 9, and the level cap of 10 gives enemy level 19. The battle HUD shows this derived enemy level. Enemy HP/damage scale +10% per enemy level over base.
- New `Session.dungeon_level_changed` signal; `Session.add_dungeon_level()`, `Session.set_dungeon_level()`, `record_cleared_room()`, `is_room_cleared()`. (`record_cleared_floor()`/`is_floor_cleared()` remain as generic helpers.)
- **Save migration:** saves written by the short-lived build that granted floor-clear bonuses carry `floor_cleared:floor_1` / `floor_cleared:floor_2` markers; `Session.load_analytics()` removes each marker and subtracts its one spurious level exactly once. Floor 2 saves that still start at level 4 are lifted to 5 on load, and completed-boss saves are lifted to at least 6. Saves from before that build have no markers and are untouched.

## 4 side maps (Floor 2 hub -> glowing pads on the floor, press F)
| Map | File | Music |
|---|---|---|
| Frost Crypt  | scenes/maps/levels/Floor 2/rooms/room_d.tscn | frost |
| Venom Cellar | .../room_e.tscn | venom |
| Ember Forge  | .../room_f.tscn | ember |
| Gilded Vault | .../room_g.tscn | vault |
Each has its own layout, color theme, 4-5 enemy spawns, candles, a title banner and a return door to Floor 2.
They live in `Floor 2/rooms/` so saving/loading and battle-return work unchanged.
Regenerate/modify with `tools/build_maps.gd` (see header). Note: regeneration rewrites the room scenes and removes the hand-wired puzzle nodes/doors in rooms D, E, and F, so re-add them afterward.

## Room F - Ember Forge puzzle
- `scenes/puzzles/ember_mirror_puzzle.tscn` + `scripts/puzzles/ember_mirror_puzzle.gd`: an ember emitter fires a beam that the player routes with four rotating mirrors (plus one decoy) into a target crystal beside the Gilded Vault door.
- The beam is grid-marched against the room's wall layers, so it stops on walls instead of clipping through them; mirrors rotate 90 degrees on F between `/` and `\`, and the beam recolors when it reaches the crystal.
- Solving lights the crystal, records `f2_room_f_puzzle` through `PuzzleBase`, and opens the `PuzzleDoor` before `RoomGEntrance`. Solved reloads restore the mirror orientations, lit beam, and open gate.
- `scenes/maps/levels/Floor 2/rooms/room_f.tscn` wires the puzzle instance, reward door, and door collision.

## Room E - Venom Cellar puzzle
- `scenes/puzzles/poison_vial_puzzle.tscn` + `scripts/puzzles/poison_vial_puzzle.gd`: five shuffled vials and a harder clue set; press F at the vials in the safe order the clues describe.
- Correct vials stay lit; a wrong vial poisons the player (halved speed for 2.5s) and resets the sequence.
- Solving unlocks the gate to Room F and records `f2_room_e_puzzle` through `PuzzleBase` (analytics/leaderboard compatible).
- Pop-out screen UI: the puzzle renders in a screen-fitted CanvasLayer panel sized to the player's viewport instead of rendering on the dungeon floor; it re-fits on window resize. On-screen vials are clickable; pressing F beside an in-world (invisible) vial still works.
- Player-controlled panel: on this floor the panel starts closed; press Tab or K (`toggle_venom_panel`) to OPEN and CLOSE it yourself, or use the X close button; pop in/out is scale + fade. Once the puzzle is solved the panel is DISABLED — it can't be re-opened and vial input stops.
- Polish: vials bob gently, vial prompts use readable outlines and stay hidden until nearby, the clue board switches to a green completion message, and the feedback line has stronger contrast.
- Panel redesign: titled header with accent bar + close (X) button, subtitle, inset clue board, Nunito Black title/feedback, styled vial chips (rounded, stateful border, shadow, safe-order number + check when done), footer key hints, darker backdrop, and a solved/disabled state.
- `scripts/puzzles/floor2_objectives.gd` and `scenes/maps/levels/Floor 2/rooms/room_e.tscn` updated to match.

## Audio
- `scripts/autoload/audio_manager.gd` (autoload): crossfading music, SFX pool, Music/SFX buses, saved volumes.
- 10 original music loops in `assets/music/`, 15 UI/puzzle SFX in `assets/sfx_ui/` (generated by `tools/gen_audio.py`;
  replace any file with your own using the same name).
- Auto hover/click sounds on every button. Puzzle right/wrong, level-up, heal, dialogue, doors, pause all have sounds.

## UI
- Global theme `resources/ui/game_theme.tres` (set in Project Settings > GUI > Theme).
- New Settings dialog (master/music/SFX volume, fullscreen) in the main menu (new Settings button) and the pause menu.
- Location banner on entering new maps; readable HUD health bar; pause menu restyled.
- Login/register: wide rounded card with a transparent textured background, Nunito Black title, Nunito inputs, and pill-shaped buttons.
- Leaderboards: score bar chart sits above the rank table, with rounded cards, rank medals, grouped scores, and a responsive three-column table.
- Typography: consistent Nunito across login, leaderboards, and analytics (Nunito Black headings, Nunito Bold values, Nunito body) instead of Cinzel body text.
- Analytics: responsive stat rows (no fixed-width spacing) so the panel fits inside the game viewport and scrolls vertically.

## Polish
- Screen shake when hit, smooth HP bar + low-health tint, pulsing door pads, music per scene/battle/boss.
- Priestess companion renders in the correct draw order: behind the player when she is above him and in front when she is below (the scene's fixed `z_index = 100` was removed).
- Objective panel restyled (dark rounded card with gold border, shadow, gold title, cream objective text, gold progress, blue-grey tip) and its **Dungeon Level footer moved inside the panel**, so the current level always shows at the bottom of the objective list on both floors. Floor 2 objectives now use fixed scene labels instead of ones created at runtime.

## Notes
- After the Minotaur is beaten, the original code stops spawning dungeon enemies; that still applies to the new maps.
- Pre-existing: `willosuna_parallax` demo scene has broken paths; `*.tmp` files are editor leftovers (safe to delete).
