-- ============================================================
-- Database: db_qcumber
-- Aplikasi Sosial Media Qcumber (A Fresh Slice of Life)
-- Anggota 2 (Maulida): Database MySQL & REST API (mysqli)
-- ============================================================

CREATE DATABASE IF NOT EXISTS `db_qcumber`
  DEFAULT CHARACTER SET utf8mb4
  COLLATE utf8mb4_unicode_ci;

USE `db_qcumber`;

-- ------------------------------------------------------------
-- 1. Tabel users (sinkron dengan Firebase Auth UID)
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS `users` (
  `uid` VARCHAR(128) NOT NULL,
  `name` VARCHAR(100) NOT NULL,
  `username` VARCHAR(50) NOT NULL,
  `email` VARCHAR(120) NOT NULL,
  `photo_url` TEXT DEFAULT NULL,
  `bio` TEXT DEFAULT NULL,
  `fcm_token` TEXT DEFAULT NULL,
  `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`uid`),
  UNIQUE KEY `unique_email` (`email`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ------------------------------------------------------------
-- 2. Tabel posts (mendukung lokasi Google Maps)
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS `posts` (
  `id` INT NOT NULL AUTO_INCREMENT,
  `user_uid` VARCHAR(128) NOT NULL,
  `caption` TEXT DEFAULT NULL,
  `image_url` TEXT DEFAULT NULL,
  `location_name` VARCHAR(150) DEFAULT NULL,
  `latitude` DOUBLE DEFAULT NULL,
  `longitude` DOUBLE DEFAULT NULL,
  `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `idx_posts_user_uid` (`user_uid`),
  KEY `idx_posts_created_at` (`created_at`),
  CONSTRAINT `fk_posts_user`
    FOREIGN KEY (`user_uid`) REFERENCES `users` (`uid`)
    ON DELETE CASCADE
    ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ------------------------------------------------------------
-- 3. Tabel comments
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS `comments` (
  `id` INT NOT NULL AUTO_INCREMENT,
  `post_id` INT NOT NULL,
  `user_uid` VARCHAR(128) NOT NULL,
  `comment_text` TEXT NOT NULL,
  `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `idx_comments_post_id` (`post_id`),
  KEY `idx_comments_user_uid` (`user_uid`),
  CONSTRAINT `fk_comments_post`
    FOREIGN KEY (`post_id`) REFERENCES `posts` (`id`)
    ON DELETE CASCADE
    ON UPDATE CASCADE,
  CONSTRAINT `fk_comments_user`
    FOREIGN KEY (`user_uid`) REFERENCES `users` (`uid`)
    ON DELETE CASCADE
    ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ------------------------------------------------------------
-- 4. Tabel likes (1 user hanya bisa like 1x per postingan)
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS `likes` (
  `id` INT NOT NULL AUTO_INCREMENT,
  `post_id` INT NOT NULL,
  `user_uid` VARCHAR(128) NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `unique_like` (`post_id`, `user_uid`),
  KEY `idx_likes_user_uid` (`user_uid`),
  CONSTRAINT `fk_likes_post`
    FOREIGN KEY (`post_id`) REFERENCES `posts` (`id`)
    ON DELETE CASCADE
    ON UPDATE CASCADE,
  CONSTRAINT `fk_likes_user`
    FOREIGN KEY (`user_uid`) REFERENCES `users` (`uid`)
    ON DELETE CASCADE
    ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ------------------------------------------------------------
-- 5. Tabel reports (laporan masalah untuk Web Admin)
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS `reports` (
  `id` INT NOT NULL AUTO_INCREMENT,
  `user_uid` VARCHAR(128) DEFAULT NULL,
  `category` VARCHAR(100) DEFAULT NULL,
  `description` TEXT NOT NULL,
  `status` ENUM('Pending', 'Diproses', 'Selesai') NOT NULL DEFAULT 'Pending',
  `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `idx_reports_user_uid` (`user_uid`),
  KEY `idx_reports_status` (`status`),
  CONSTRAINT `fk_reports_user`
    FOREIGN KEY (`user_uid`) REFERENCES `users` (`uid`)
    ON DELETE SET NULL
    ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ------------------------------------------------------------
-- 6. Tabel stories ("Slice" 24 jam sesuai desain Figma Qcumber)
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS `stories` (
  `id` INT NOT NULL AUTO_INCREMENT,
  `user_uid` VARCHAR(128) NOT NULL,
  `image_url` TEXT NOT NULL,
  `caption` VARCHAR(255) DEFAULT NULL,
  `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `expires_at` TIMESTAMP NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `idx_stories_user_uid` (`user_uid`),
  CONSTRAINT `fk_stories_user`
    FOREIGN KEY (`user_uid`) REFERENCES `users` (`uid`)
    ON DELETE CASCADE
    ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ============================================================
-- DATA AWAL (SEED) SESUAI KARAKTER APLIKASI QCUMBER
-- Menggunakan INSERT IGNORE agar aman dijalankan berulang kali
-- ============================================================

INSERT IGNORE INTO `users` (`uid`, `name`, `username`, `email`, `photo_url`, `bio`, `fcm_token`) VALUES
  ('uid_thv', 'Kim Taehyung', 'thv', 'thv@qcumber.app', 'assets/feed/avatar_thv.png', 'Seoul photography & rainy evenings.', NULL),
  ('uid_shawn', 'Shawn Mendes', 'Shawn', 'shawn@qcumber.app', 'assets/feed/avatar_shawn.png', 'Reading, coffee, and acoustic vibes.', NULL),
  ('uid_your_idol', 'Your Idol', 'Your.Idol', 'your.idol@qcumber.app', 'assets/feed/avatar_your_idol.png', 'Chasing sunsets across islands.', NULL),
  ('uid_peter', 'Peter Parker', 'Peter', 'peter@qcumber.app', 'assets/feed/avatar_peter.png', 'Freelance photographer based in Pinewood.', NULL),
  ('uid_mrshadow', 'Mr Shadow', 'Mr.Shadow', 'mrshadow@qcumber.app', 'assets/feed/avatar_mrshadow.png', 'Night streets and minimal frames.', NULL),
  ('uid_alexumber', 'Alexumber', 'Alexumber', 'alexumber@qcumber.app', 'assets/feed/alexumber_avatar.jpg', 'A fresh slice of life on Qcumber.', NULL);

INSERT IGNORE INTO `posts` (`id`, `user_uid`, `caption`, `image_url`, `location_name`, `latitude`, `longitude`) VALUES
  (1, 'uid_thv', 'Menikmati suasana hujan sore di pusat kota Seoul.', 'assets/feed/post_thv.png', 'Seoul, South Korea', 37.5665, 126.9780),
  (2, 'uid_shawn', 'Weekend reading session with a great book.', 'assets/feed/post_shawn.png', 'New York, Amerika Serikat', 40.7128, -74.0060),
  (3, 'uid_your_idol', 'Fresh morning slice in Bali!', 'assets/feed/post_bali.png', 'Bali, Indonesia', -8.3405, 115.0920),
  (4, 'uid_peter', 'Behind the scenes shoot near Pinewood.', 'assets/feed/post_peter.png', 'Pinewood, Inggris', 51.5476, -0.5335),
  (5, 'uid_mrshadow', 'Calm canal reflections in Amsterdam.', 'assets/feed/post_amsterdam.png', 'Amsterdam, Belanda', 52.3676, 4.9041);

INSERT IGNORE INTO `comments` (`id`, `post_id`, `user_uid`, `comment_text`) VALUES
  (1, 1, 'uid_shawn', 'Vibes nya keren banget!'),
  (2, 1, 'uid_alexumber', 'Suka banget tone warnanya.'),
  (3, 2, 'uid_thv', 'Rekomendasi buku yang bagus juga tuh.'),
  (4, 3, 'uid_peter', 'Bali selalu cantik buat foto!'),
  (5, 5, 'uid_your_idol', 'Amsterdam sore hari memang juara.');

INSERT IGNORE INTO `likes` (`id`, `post_id`, `user_uid`) VALUES
  (1, 1, 'uid_shawn'),
  (2, 1, 'uid_your_idol'),
  (3, 1, 'uid_alexumber'),
  (4, 2, 'uid_thv'),
  (5, 3, 'uid_peter'),
  (6, 3, 'uid_alexumber'),
  (7, 4, 'uid_mrshadow'),
  (8, 5, 'uid_shawn');

INSERT IGNORE INTO `stories` (`id`, `user_uid`, `image_url`, `caption`, `expires_at`) VALUES
  (1, 'uid_your_idol', 'assets/feed/story_snow_bg.png', 'Snowy slice of life', DATE_ADD(NOW(), INTERVAL 24 HOUR)),
  (2, 'uid_your_idol', 'assets/feed/story_stars_bg.png', 'Starry night view', DATE_ADD(NOW(), INTERVAL 24 HOUR)),
  (3, 'uid_mrshadow', 'assets/feed/post_amsterdam.png', 'Night walk Amsterdam', DATE_ADD(NOW(), INTERVAL 24 HOUR)),
  (4, 'uid_thv', 'assets/feed/post_thv.png', 'Rainy Seoul', DATE_ADD(NOW(), INTERVAL 24 HOUR)),
  (5, 'uid_shawn', 'assets/feed/post_shawn.png', 'Reading time', DATE_ADD(NOW(), INTERVAL 24 HOUR));

INSERT IGNORE INTO `reports` (`id`, `user_uid`, `category`, `description`, `status`) VALUES
  (1, 'uid_alexumber', 'Gagal Upload', 'Foto berukuran besar kadang gagal diunggah saat sinyal lemah.', 'Pending'),
  (2, 'uid_shawn', 'Chat & Notif', 'Notifikasi pesan masuk sedikit terlambat muncul di emulator.', 'Diproses');
