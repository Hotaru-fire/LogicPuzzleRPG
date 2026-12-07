# Changes Summary - December 6, 2026

## Task 1: PoisonVialPuzzle labels moved to objective list

**File modified:** `scripts/puzzles/floor2_objectives.gd` (line 115)

Added vial order information to Room E objectives:
- `"Pull the vials in safe order: Green → Blue → Purple → Yellow → Red"`

This replaces the previous `"Pull the vials in the safe order"` text and displays the safe vial order in the player's objective panel instead of the individual "Press F: [vial]" labels on the vials themselves.

**Note:** The PoisonVialPuzzle scene labels were already set to `visible = false` by default and remain hidden. The vial order information is now available via the objective list.

---

## Task 2: Fixed "press f to enter" entrance door labels

Made the labels smaller by adding `theme_override_font_sizes/font_size = 12` (reduced from default 16), making them more readable.

**Floor 1 (`dungeon_1_floor.tscn`):**
- RoomAEntrance "Press F to enter." (line 1375)
- RoomBEntrance "Press F to enter." (line 1395)
- RoomCEntrance "Press F to enter." (line 1417)

**Floor 2 rooms:**
- `room_e.tscn`: "Press F: Ember Forge" (line 1342)
- `room_f.tscn`: "Press F: Gilded Vault" (line 1342)
- `room_d.tscn`: "Press F: Venom Cellar" (line 1543)
- `dungeon_2_floor.tscn`: "Press F: Frost Crypt" (line 2118)

---

All changes use the existing Godot theme override system and are consistent with the project's UI styling.