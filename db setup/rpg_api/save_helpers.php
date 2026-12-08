<?php
// Shared helpers: translate between the normalized tables and the flat
// JSON shape the Godot client already expects.

function get_class_id(PDO $pdo, string $class_name): ?int {
    $stmt = $pdo->prepare(
        "SELECT class_id FROM character_classes WHERE class_name = ?"
    );
    $stmt->execute([$class_name]);
    $id = $stmt->fetchColumn();
    return $id === false ? null : (int)$id;
}

function get_save_id(PDO $pdo, int $user_id): ?int {
    $stmt = $pdo->prepare(
        "SELECT save_id FROM player_saves WHERE user_id = ? LIMIT 1"
    );
    $stmt->execute([$user_id]);
    $id = $stmt->fetchColumn();
    return $id === false ? null : (int)$id;
}

// Make sure every one-to-one child row exists (all defaults).
function ensure_child_rows(PDO $pdo, int $save_id): void {
    foreach ([
        "player_stats",
        "player_location",
        "player_progress",
        "player_puzzle_stats"
    ] as $table) {
        $pdo->prepare("INSERT IGNORE INTO $table (save_id) VALUES (?)")
            ->execute([$save_id]);
    }
}

function entry_item_id($entry): ?string {
    if (is_string($entry) || is_int($entry)) {
        return substr((string)$entry, 0, 100);
    }
    if (is_array($entry)) {
        foreach (["item_id", "id", "name"] as $key) {
            if (isset($entry[$key]) && is_scalar($entry[$key])) {
                return substr((string)$entry[$key], 0, 100);
            }
        }
    }
    return null;
}

function entry_quantity($entry): int {
    if (is_array($entry)) {
        foreach (["quantity", "amount", "qty", "count"] as $key) {
            if (isset($entry[$key]) && is_numeric($entry[$key])) {
                return max(0, min(4294967295, (int)$entry[$key]));
            }
        }
    }
    return 1;
}

function replace_cleared_spawns(PDO $pdo, int $save_id, array $spawns): void {
    $pdo->prepare("DELETE FROM player_cleared_spawns WHERE save_id = ?")
        ->execute([$save_id]);

    $insert = $pdo->prepare(
        "INSERT IGNORE INTO player_cleared_spawns (save_id, spawn_id)
         VALUES (?, ?)"
    );
    foreach ($spawns as $spawn_id) {
        $insert->execute([$save_id, $spawn_id]);
    }
}

// $json: JSON array string, e.g. '[{"id":"potion","quantity":2}]'
function replace_inventory(PDO $pdo, int $save_id, string $json): void {
    $items = json_decode($json, true);
    if (!is_array($items)) {
        $items = [];
    }

    $pdo->prepare("DELETE FROM player_inventory WHERE save_id = ?")
        ->execute([$save_id]);

    $insert = $pdo->prepare(
        "INSERT INTO player_inventory
            (save_id, slot_index, item_id, quantity, item_data)
         VALUES (?, ?, ?, ?, ?)"
    );
    $slot = 0;
    foreach ($items as $entry) {
        $insert->execute([
            $save_id,
            $slot++,
            entry_item_id($entry),
            entry_quantity($entry),
            json_encode($entry, JSON_THROW_ON_ERROR | JSON_UNESCAPED_SLASHES)
        ]);
    }
}

// $json: JSON object string, e.g. '{"weapon":"iron_sword","armor":"leather"}'
function replace_equipment(PDO $pdo, int $save_id, string $json): void {
    $slots = json_decode($json, true);
    if (!is_array($slots)) {
        $slots = [];
    }

    $pdo->prepare("DELETE FROM player_equipment WHERE save_id = ?")
        ->execute([$save_id]);

    $insert = $pdo->prepare(
        "INSERT INTO player_equipment (save_id, slot_name, item_id, item_data)
         VALUES (?, ?, ?, ?)"
    );
    foreach ($slots as $slot_name => $entry) {
        $insert->execute([
            $save_id,
            (string)$slot_name,
            entry_item_id($entry),
            json_encode($entry, JSON_THROW_ON_ERROR | JSON_UNESCAPED_SLASHES)
        ]);
    }
}

// Rebuild the legacy flat save (inventory/equipment as JSON strings,
// cleared_spawns as an array). Returns null if the user has no save.
function fetch_save(PDO $pdo, int $user_id): ?array {
    $stmt = $pdo->prepare(
        "SELECT
            s.save_id,
            c.class_name AS character_class,
            s.level, s.exp, s.gold, s.score,
            st.hp, st.max_hp, st.attack, st.defense,
            loc.current_scene,
            loc.position_x AS player_position_x,
            loc.position_y AS player_position_y,
            pr.dungeon_level, pr.boss_completed, pr.tutorial_done,
            pr.mobs_defeated, pr.dungeon_enemies_defeated, pr.bosses_killed,
            pr.total_deaths, pr.playtime_seconds,
            pz.puzzle_clear_time, pz.puzzle_time_improvement,
            pz.best_puzzle_clear_time, pz.puzzles_cleared,
            pz.first_puzzle_clear_time
         FROM player_saves s
         JOIN character_classes c      ON c.class_id = s.class_id
         LEFT JOIN player_stats st     ON st.save_id = s.save_id
         LEFT JOIN player_location loc ON loc.save_id = s.save_id
         LEFT JOIN player_progress pr  ON pr.save_id = s.save_id
         LEFT JOIN player_puzzle_stats pz ON pz.save_id = s.save_id
         WHERE s.user_id = ?
         LIMIT 1"
    );
    $stmt->execute([$user_id]);
    $save = $stmt->fetch();
    if ($save === false) {
        return null;
    }
    $save_id = (int)$save["save_id"];

    $spawns = $pdo->prepare(
        "SELECT spawn_id FROM player_cleared_spawns
         WHERE save_id = ? ORDER BY spawn_id"
    );
    $spawns->execute([$save_id]);
    $save["cleared_spawns"] = $spawns->fetchAll(PDO::FETCH_COLUMN);

    $inv = $pdo->prepare(
        "SELECT item_data FROM player_inventory
         WHERE save_id = ? ORDER BY slot_index"
    );
    $inv->execute([$save_id]);
    $items = [];
    foreach ($inv->fetchAll(PDO::FETCH_COLUMN) as $item_json) {
        $items[] = json_decode($item_json);
    }
    $save["inventory"] = json_encode($items, JSON_UNESCAPED_SLASHES);

    $eq = $pdo->prepare(
        "SELECT slot_name, item_data FROM player_equipment WHERE save_id = ?"
    );
    $eq->execute([$save_id]);
    $slots = new stdClass();
    foreach ($eq->fetchAll() as $row) {
        $slots->{$row["slot_name"]} = json_decode($row["item_data"]);
    }
    $save["equipment"] = json_encode($slots, JSON_UNESCAPED_SLASHES);

    return $save;
}
