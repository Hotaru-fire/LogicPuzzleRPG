-- phpMyAdmin SQL Dump
-- version 5.2.1
-- https://www.phpmyadmin.net/
--
-- Host: 127.0.0.1
-- Generation Time: Dec 07, 2026 at 02:29 PM
-- Server version: 10.4.32-MariaDB
-- PHP Version: 8.2.12

SET SQL_MODE = "NO_AUTO_VALUE_ON_ZERO";
START TRANSACTION;
SET time_zone = "+00:00";


/*!40101 SET @OLD_CHARACTER_SET_CLIENT=@@CHARACTER_SET_CLIENT */;
/*!40101 SET @OLD_CHARACTER_SET_RESULTS=@@CHARACTER_SET_RESULTS */;
/*!40101 SET @OLD_COLLATION_CONNECTION=@@COLLATION_CONNECTION */;
/*!40101 SET NAMES utf8mb4 */;

--
-- Database: `rpg_database`
--

-- --------------------------------------------------------

--
-- Table structure for table `character_classes`
--

CREATE TABLE `character_classes` (
  `class_id` tinyint(3) UNSIGNED NOT NULL,
  `class_name` varchar(30) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Dumping data for table `character_classes`
--

INSERT INTO `character_classes` (`class_id`, `class_name`) VALUES
(4, 'Archer'),
(1, 'Knight'),
(2, 'Mage'),
(3, 'Thief');

-- --------------------------------------------------------

--
-- Table structure for table `player_checkpoints`
--

CREATE TABLE `player_checkpoints` (
  `user_id` int(10) UNSIGNED NOT NULL,
  `checkpoint_data` longtext CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (json_valid(`checkpoint_data`)),
  `updated_at` timestamp NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Dumping data for table `player_checkpoints`
--

INSERT INTO `player_checkpoints` (`user_id`, `checkpoint_data`, `updated_at`) VALUES
(1, '{\"attack\":30,\"best_puzzle_clear_time\":0.655,\"boss_completed\":false,\"bosses_killed\":0,\"character_class\":\"Mage\",\"cleared_spawns\":[\"floor1_trial_room_a\",\"floor1_trial_room_b\",\"floor1_trial_room_c\",\"room_cleared:res://scenes/maps/levels/Floor 1/rooms/room_a.tscn\",\"room_cleared:res://scenes/maps/levels/Floor 1/rooms/room_b.tscn\",\"room_cleared:res://scenes/maps/levels/Floor 1/rooms/room_c.tscn\",\"tutorial_orc\"],\"current_scene\":\"res://scenes/maps/levels/Floor 1/current_level.tscn\",\"defense\":10,\"dungeon_enemies_defeated\":18,\"dungeon_level\":5,\"equipment\":\"{}\",\"exp\":245,\"first_puzzle_clear_time\":1.268,\"gold\":268,\"hp\":215,\"inventory\":\"[]\",\"level\":2,\"max_hp\":220,\"mobs_defeated\":1,\"player_position_x\":267,\"player_position_y\":144,\"playtime_seconds\":588,\"puzzle_clear_time\":0.655,\"puzzle_time_improvement\":0.32,\"puzzles_cleared\":11,\"score\":1228,\"total_deaths\":0,\"tutorial_done\":true}', '2026-12-07 11:57:32'),
(2, '{\"attack\":30,\"best_puzzle_clear_time\":3.775,\"boss_completed\":false,\"bosses_killed\":0,\"character_class\":\"Archer\",\"cleared_spawns\":[\"tutorial_orc\"],\"current_scene\":\"res://scenes/maps/dungeon_1.tscn\",\"defense\":10,\"dungeon_enemies_defeated\":1,\"equipment\":\"{}\",\"exp\":50,\"first_puzzle_clear_time\":3.775,\"gold\":16,\"hp\":200,\"inventory\":\"[]\",\"level\":1,\"max_hp\":200,\"mobs_defeated\":1,\"player_position_x\":186.262313842773,\"player_position_y\":93.9289093017578,\"playtime_seconds\":64,\"puzzle_clear_time\":3.775,\"puzzle_time_improvement\":0,\"puzzles_cleared\":1,\"score\":101,\"total_deaths\":0,\"tutorial_done\":true}', '2026-11-06 04:57:45'),
(3, '{\"attack\":35,\"best_puzzle_clear_time\":0,\"boss_completed\":true,\"bosses_killed\":1,\"character_class\":\"Knight\",\"cleared_spawns\":[\"floor1_trial_room_a\",\"floor1_trial_room_b\",\"floor1_trial_room_c\",\"tutorial_orc\"],\"current_scene\":\"res://scenes/maps/levels/Floor 2/rooms/room_d.tscn\",\"defense\":12,\"dungeon_enemies_defeated\":15,\"dungeon_level\":4,\"equipment\":\"{}\",\"exp\":200,\"first_puzzle_clear_time\":0,\"gold\":378,\"hp\":260,\"inventory\":\"[]\",\"level\":4,\"max_hp\":260,\"mobs_defeated\":1,\"player_position_x\":678.994995117188,\"player_position_y\":346.880004882813,\"playtime_seconds\":581,\"puzzle_clear_time\":0,\"puzzle_time_improvement\":0,\"puzzles_cleared\":0,\"score\":260,\"total_deaths\":0,\"tutorial_done\":true}', '2026-12-06 08:18:34');

-- --------------------------------------------------------

--
-- Table structure for table `player_cleared_spawns`
--

CREATE TABLE `player_cleared_spawns` (
  `save_id` int(10) UNSIGNED NOT NULL,
  `spawn_id` varchar(255) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Dumping data for table `player_cleared_spawns`
--

INSERT INTO `player_cleared_spawns` (`save_id`, `spawn_id`) VALUES
(180, 'tutorial_orc'),
(627, 'floor1_trial_room_a'),
(627, 'floor1_trial_room_b'),
(627, 'floor1_trial_room_c'),
(627, 'tutorial_orc'),
(817, 'f2_antichristos_defeated'),
(817, 'f2_room_d_puzzle'),
(817, 'f2_room_e_puzzle'),
(817, 'f2_room_f_puzzle'),
(817, 'floor1_trial_room_a'),
(817, 'floor1_trial_room_b'),
(817, 'floor1_trial_room_c'),
(817, 'puzzle_state:f2_room_d_puzzle:{\"crates\":{\"Crate1\":[607,310],\"Crate2\":[468,344],\"Crate3\":[321,321]}}'),
(817, 'room_cleared:res://scenes/maps/levels/Floor 1/rooms/room_a.tscn'),
(817, 'room_cleared:res://scenes/maps/levels/Floor 1/rooms/room_b.tscn'),
(817, 'room_cleared:res://scenes/maps/levels/Floor 1/rooms/room_c.tscn'),
(817, 'room_cleared:res://scenes/maps/levels/Floor 2/rooms/room_d.tscn'),
(817, 'room_cleared:res://scenes/maps/levels/Floor 2/rooms/room_e.tscn'),
(817, 'room_cleared:res://scenes/maps/levels/Floor 2/rooms/room_f.tscn'),
(817, 'room_cleared:res://scenes/maps/levels/Floor 2/rooms/room_g.tscn'),
(817, 'tutorial_orc');

-- --------------------------------------------------------

--
-- Table structure for table `player_equipment`
--

CREATE TABLE `player_equipment` (
  `save_id` int(10) UNSIGNED NOT NULL,
  `slot_name` varchar(50) NOT NULL,
  `item_id` varchar(100) DEFAULT NULL,
  `item_data` longtext CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (json_valid(`item_data`))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `player_inventory`
--

CREATE TABLE `player_inventory` (
  `inventory_id` int(10) UNSIGNED NOT NULL,
  `save_id` int(10) UNSIGNED NOT NULL,
  `slot_index` int(10) UNSIGNED NOT NULL,
  `item_id` varchar(100) DEFAULT NULL,
  `quantity` int(10) UNSIGNED NOT NULL DEFAULT 1,
  `item_data` longtext CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (json_valid(`item_data`))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `player_location`
--

CREATE TABLE `player_location` (
  `save_id` int(10) UNSIGNED NOT NULL,
  `current_scene` varchar(255) NOT NULL DEFAULT 'res://scenes/world.tscn',
  `position_x` float NOT NULL DEFAULT 0,
  `position_y` float NOT NULL DEFAULT 0
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Dumping data for table `player_location`
--

INSERT INTO `player_location` (`save_id`, `current_scene`, `position_x`, `position_y`) VALUES
(180, 'res://scenes/maps/dungeon_1.tscn', 186.262, 93.9289),
(627, 'res://scenes/maps/levels/Floor 2/rooms/room_d.tscn', 678.995, 346.88),
(817, 'res://scenes/maps/levels/Floor 2/rooms/room_h.tscn', 821.227, 193.678);

-- --------------------------------------------------------

--
-- Table structure for table `player_progress`
--

CREATE TABLE `player_progress` (
  `save_id` int(10) UNSIGNED NOT NULL,
  `dungeon_level` tinyint(3) UNSIGNED NOT NULL DEFAULT 1,
  `tutorial_done` tinyint(1) NOT NULL DEFAULT 0,
  `boss_completed` tinyint(1) NOT NULL DEFAULT 0,
  `mobs_defeated` int(10) UNSIGNED NOT NULL DEFAULT 0,
  `dungeon_enemies_defeated` int(10) UNSIGNED NOT NULL DEFAULT 0,
  `bosses_killed` int(10) UNSIGNED NOT NULL DEFAULT 0,
  `total_deaths` int(10) UNSIGNED NOT NULL DEFAULT 0,
  `playtime_seconds` bigint(20) UNSIGNED NOT NULL DEFAULT 0
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Dumping data for table `player_progress`
--

INSERT INTO `player_progress` (`save_id`, `dungeon_level`, `tutorial_done`, `boss_completed`, `mobs_defeated`, `dungeon_enemies_defeated`, `bosses_killed`, `total_deaths`, `playtime_seconds`) VALUES
(180, 1, 1, 0, 1, 1, 0, 0, 68),
(627, 4, 1, 1, 1, 15, 1, 0, 581),
(817, 10, 1, 1, 1, 21, 2, 0, 1863);

-- --------------------------------------------------------

--
-- Table structure for table `player_puzzle_stats`
--

CREATE TABLE `player_puzzle_stats` (
  `save_id` int(10) UNSIGNED NOT NULL,
  `puzzles_cleared` int(10) UNSIGNED NOT NULL DEFAULT 0,
  `first_puzzle_clear_time` float NOT NULL DEFAULT 0,
  `best_puzzle_clear_time` float NOT NULL DEFAULT 0,
  `puzzle_clear_time` float NOT NULL DEFAULT 0,
  `puzzle_time_improvement` float NOT NULL DEFAULT 0
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Dumping data for table `player_puzzle_stats`
--

INSERT INTO `player_puzzle_stats` (`save_id`, `puzzles_cleared`, `first_puzzle_clear_time`, `best_puzzle_clear_time`, `puzzle_clear_time`, `puzzle_time_improvement`) VALUES
(180, 1, 3.775, 3.775, 3.775, 0),
(627, 0, 0, 0, 0, 0),
(817, 26, 1.268, 0.655, 1.815, 0);

-- --------------------------------------------------------

--
-- Table structure for table `player_saves`
--

CREATE TABLE `player_saves` (
  `save_id` int(10) UNSIGNED NOT NULL,
  `user_id` int(10) UNSIGNED NOT NULL,
  `class_id` tinyint(3) UNSIGNED NOT NULL,
  `level` int(10) UNSIGNED NOT NULL DEFAULT 1,
  `exp` bigint(20) UNSIGNED NOT NULL DEFAULT 0,
  `gold` bigint(20) UNSIGNED NOT NULL DEFAULT 0,
  `score` bigint(20) UNSIGNED NOT NULL DEFAULT 0,
  `updated_at` timestamp NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Dumping data for table `player_saves`
--

INSERT INTO `player_saves` (`save_id`, `user_id`, `class_id`, `level`, `exp`, `gold`, `score`, `updated_at`) VALUES
(180, 2, 4, 1, 50, 16, 101, '2026-11-06 04:57:52'),
(627, 3, 1, 4, 200, 378, 260, '2026-12-04 05:25:31'),
(817, 1, 2, 4, 205, 446, 2760, '2026-12-07 12:31:22');

-- --------------------------------------------------------

--
-- Table structure for table `player_stats`
--

CREATE TABLE `player_stats` (
  `save_id` int(10) UNSIGNED NOT NULL,
  `hp` int(10) UNSIGNED NOT NULL DEFAULT 200,
  `max_hp` int(10) UNSIGNED NOT NULL DEFAULT 200,
  `attack` int(10) UNSIGNED NOT NULL DEFAULT 30,
  `defense` int(10) UNSIGNED NOT NULL DEFAULT 10
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Dumping data for table `player_stats`
--

INSERT INTO `player_stats` (`save_id`, `hp`, `max_hp`, `attack`, `defense`) VALUES
(180, 200, 200, 30, 10),
(627, 260, 260, 35, 12),
(817, 260, 260, 30, 10);

-- --------------------------------------------------------

--
-- Table structure for table `score_records`
--

CREATE TABLE `score_records` (
  `score_id` int(10) UNSIGNED NOT NULL,
  `user_id` int(10) UNSIGNED NOT NULL,
  `score` bigint(20) UNSIGNED NOT NULL DEFAULT 0,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `users`
--

CREATE TABLE `users` (
  `user_id` int(10) UNSIGNED NOT NULL,
  `username` varchar(30) NOT NULL,
  `password_hash` varchar(255) NOT NULL,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
  `last_login` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Dumping data for table `users`
--

INSERT INTO `users` (`user_id`, `username`, `password_hash`, `created_at`, `last_login`) VALUES
(1, 'cyemon', '$2y$10$turPCvZ1S6TUJnEgXXyzvOgXxrjDeNeFAWGilzpqXKS92/gH5WIYC', '2026-10-16 09:06:55', '2026-12-07 19:57:23'),
(2, 'nick_biot', '$2y$10$lbYvcfRsClHjSSz8VSdzEu3RUQK/vQGOLUZUWOZQEGYDwuSaPwuKy', '2026-11-06 04:56:04', '2026-11-06 12:56:16'),
(3, 'game_is_gae', '$2y$10$rA9RfYaLgmQV83qQWhd5ReqiUv/pe5t2g4aQdI/T4e4gZF5tVCeUO', '2026-11-29 08:43:46', '2026-12-06 16:18:31');

--
-- Indexes for dumped tables
--

--
-- Indexes for table `character_classes`
--
ALTER TABLE `character_classes`
  ADD PRIMARY KEY (`class_id`),
  ADD UNIQUE KEY `uq_class_name` (`class_name`);

--
-- Indexes for table `player_checkpoints`
--
ALTER TABLE `player_checkpoints`
  ADD PRIMARY KEY (`user_id`);

--
-- Indexes for table `player_cleared_spawns`
--
ALTER TABLE `player_cleared_spawns`
  ADD PRIMARY KEY (`save_id`,`spawn_id`);

--
-- Indexes for table `player_equipment`
--
ALTER TABLE `player_equipment`
  ADD PRIMARY KEY (`save_id`,`slot_name`),
  ADD KEY `idx_equipment_item` (`item_id`);

--
-- Indexes for table `player_inventory`
--
ALTER TABLE `player_inventory`
  ADD PRIMARY KEY (`inventory_id`),
  ADD UNIQUE KEY `uq_inventory_slot` (`save_id`,`slot_index`),
  ADD KEY `idx_inventory_item` (`item_id`);

--
-- Indexes for table `player_location`
--
ALTER TABLE `player_location`
  ADD PRIMARY KEY (`save_id`);

--
-- Indexes for table `player_progress`
--
ALTER TABLE `player_progress`
  ADD PRIMARY KEY (`save_id`);

--
-- Indexes for table `player_puzzle_stats`
--
ALTER TABLE `player_puzzle_stats`
  ADD PRIMARY KEY (`save_id`);

--
-- Indexes for table `player_saves`
--
ALTER TABLE `player_saves`
  ADD PRIMARY KEY (`save_id`),
  ADD UNIQUE KEY `uq_player_saves_user` (`user_id`),
  ADD KEY `idx_player_saves_class` (`class_id`);

--
-- Indexes for table `player_stats`
--
ALTER TABLE `player_stats`
  ADD PRIMARY KEY (`save_id`);

--
-- Indexes for table `score_records`
--
ALTER TABLE `score_records`
  ADD PRIMARY KEY (`score_id`),
  ADD KEY `idx_score_user` (`user_id`);

--
-- Indexes for table `users`
--
ALTER TABLE `users`
  ADD PRIMARY KEY (`user_id`),
  ADD UNIQUE KEY `username` (`username`);

--
-- AUTO_INCREMENT for dumped tables
--

--
-- AUTO_INCREMENT for table `character_classes`
--
ALTER TABLE `character_classes`
  MODIFY `class_id` tinyint(3) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=5;

--
-- AUTO_INCREMENT for table `player_inventory`
--
ALTER TABLE `player_inventory`
  MODIFY `inventory_id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `player_saves`
--
ALTER TABLE `player_saves`
  MODIFY `save_id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=866;

--
-- AUTO_INCREMENT for table `score_records`
--
ALTER TABLE `score_records`
  MODIFY `score_id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `users`
--
ALTER TABLE `users`
  MODIFY `user_id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=4;

--
-- Constraints for dumped tables
--

--
-- Constraints for table `player_checkpoints`
--
ALTER TABLE `player_checkpoints`
  ADD CONSTRAINT `fk_player_checkpoints_user` FOREIGN KEY (`user_id`) REFERENCES `users` (`user_id`) ON DELETE CASCADE;

--
-- Constraints for table `player_cleared_spawns`
--
ALTER TABLE `player_cleared_spawns`
  ADD CONSTRAINT `fk_cleared_spawns_save` FOREIGN KEY (`save_id`) REFERENCES `player_saves` (`save_id`) ON DELETE CASCADE;

--
-- Constraints for table `player_equipment`
--
ALTER TABLE `player_equipment`
  ADD CONSTRAINT `fk_equipment_save` FOREIGN KEY (`save_id`) REFERENCES `player_saves` (`save_id`) ON DELETE CASCADE;

--
-- Constraints for table `player_inventory`
--
ALTER TABLE `player_inventory`
  ADD CONSTRAINT `fk_inventory_save` FOREIGN KEY (`save_id`) REFERENCES `player_saves` (`save_id`) ON DELETE CASCADE;

--
-- Constraints for table `player_location`
--
ALTER TABLE `player_location`
  ADD CONSTRAINT `fk_player_location_save` FOREIGN KEY (`save_id`) REFERENCES `player_saves` (`save_id`) ON DELETE CASCADE;

--
-- Constraints for table `player_progress`
--
ALTER TABLE `player_progress`
  ADD CONSTRAINT `fk_player_progress_save` FOREIGN KEY (`save_id`) REFERENCES `player_saves` (`save_id`) ON DELETE CASCADE;

--
-- Constraints for table `player_puzzle_stats`
--
ALTER TABLE `player_puzzle_stats`
  ADD CONSTRAINT `fk_player_puzzle_save` FOREIGN KEY (`save_id`) REFERENCES `player_saves` (`save_id`) ON DELETE CASCADE;

--
-- Constraints for table `player_saves`
--
ALTER TABLE `player_saves`
  ADD CONSTRAINT `fk_player_saves_class` FOREIGN KEY (`class_id`) REFERENCES `character_classes` (`class_id`),
  ADD CONSTRAINT `fk_player_saves_user` FOREIGN KEY (`user_id`) REFERENCES `users` (`user_id`) ON DELETE CASCADE;

--
-- Constraints for table `player_stats`
--
ALTER TABLE `player_stats`
  ADD CONSTRAINT `fk_player_stats_save` FOREIGN KEY (`save_id`) REFERENCES `player_saves` (`save_id`) ON DELETE CASCADE;

--
-- Constraints for table `score_records`
--
ALTER TABLE `score_records`
  ADD CONSTRAINT `fk_score_records_user` FOREIGN KEY (`user_id`) REFERENCES `users` (`user_id`) ON DELETE CASCADE;
COMMIT;

/*!40101 SET CHARACTER_SET_CLIENT=@OLD_CHARACTER_SET_CLIENT */;
/*!40101 SET CHARACTER_SET_RESULTS=@OLD_CHARACTER_SET_RESULTS */;
/*!40101 SET COLLATION_CONNECTION=@OLD_COLLATION_CONNECTION */;
