-- Resolve number ownership again after the first title-number migration.
-- Manual title numbers win; any non-manual record occupying one is moved to
-- the next free number in its area. CAST compatibility covers MySQL 5.7 and 8.
SET @jp_old_sql_mode = @@SESSION.sql_mode;
SET SESSION sql_mode = '';

DROP TEMPORARY TABLE IF EXISTS `tmp_title_item_numbers`;

CREATE TEMPORARY TABLE `tmp_title_item_numbers` (
  `id` INT NOT NULL PRIMARY KEY,
  `title_item_no` VARCHAR(40) NOT NULL,
  KEY `tmp_title_item_no_idx` (`title_item_no`)
);

INSERT INTO `tmp_title_item_numbers` (`id`, `title_item_no`)
SELECT
  `id`,
  CONCAT(
    LEFT(UPPER(`title`), 1),
    '-',
    LPAD(
      CAST(
        CASE
          WHEN SUBSTRING(`title`, 2, 1) IN ('-', '－', '—') THEN SUBSTRING(`title`, 3)
          ELSE SUBSTRING(`title`, 2)
        END
        AS UNSIGNED
      ),
      3,
      '0'
    )
  )
FROM `items`
WHERE `title` REGEXP '^[ABD][-－—]?[0-9]+'
  AND CAST(
    CASE
      WHEN SUBSTRING(`title`, 2, 1) IN ('-', '－', '—') THEN SUBSTRING(`title`, 3)
      ELSE SUBSTRING(`title`, 2)
    END
    AS UNSIGNED
  ) > 0;

CREATE TEMPORARY TABLE `tmp_title_item_number_duplicates` AS
  SELECT `title_item_no`
  FROM `tmp_title_item_numbers`
  GROUP BY `title_item_no`
  HAVING COUNT(*) > 1;

DELETE candidate
FROM `tmp_title_item_numbers` AS candidate
JOIN `tmp_title_item_number_duplicates` AS duplicate
  ON duplicate.`title_item_no` = candidate.`title_item_no`;

DROP TEMPORARY TABLE `tmp_title_item_number_duplicates`;

CREATE TEMPORARY TABLE `tmp_title_item_number_ids` AS
SELECT `id`, `title_item_no`
FROM `tmp_title_item_numbers`;

-- Manual numbers take priority. Move any non-manual record that currently owns
-- one of those numbers to the next free sequence in the same area.
CREATE TEMPORARY TABLE `tmp_title_item_displaced` AS
SELECT
  occupied.`id`,
  LEFT(occupied.`item_no`, 1) AS `area`
FROM `items` AS occupied
JOIN `tmp_title_item_numbers` AS candidate
  ON candidate.`title_item_no` = occupied.`item_no`
LEFT JOIN `tmp_title_item_number_ids` AS replacing
  ON replacing.`id` = occupied.`id`
WHERE replacing.`id` IS NULL;

CREATE TEMPORARY TABLE `tmp_title_item_displaced_ids` AS
SELECT `id`, `area`
FROM `tmp_title_item_displaced`;

CREATE TEMPORARY TABLE `tmp_title_item_area_base` AS
SELECT `area`, MAX(`sequence_no`) AS `base_sequence`
FROM (
  SELECT
    `area`,
    CAST(SUBSTRING(`item_no`, 3) AS UNSIGNED) AS `sequence_no`
  FROM `items`
  WHERE `item_no` REGEXP '^[ABD]-[0-9]{3,}$'
  UNION ALL
  SELECT
    LEFT(`title_item_no`, 1) AS `area`,
    CAST(SUBSTRING(`title_item_no`, 3) AS UNSIGNED) AS `sequence_no`
  FROM `tmp_title_item_numbers`
) AS numbered
GROUP BY `area`;

CREATE TEMPORARY TABLE `tmp_title_item_displaced_numbers` AS
SELECT
  displaced.`id`,
  displaced.`area`,
  CONCAT(
    displaced.`area`,
    '-',
    LPAD(
      COALESCE(base.`base_sequence`, 0) + (
        SELECT COUNT(*)
        FROM `tmp_title_item_displaced_ids` AS prior
        WHERE prior.`area` = displaced.`area`
          AND prior.`id` <= displaced.`id`
      ),
      3,
      '0'
    )
  ) AS `item_no`
FROM `tmp_title_item_displaced` AS displaced
LEFT JOIN `tmp_title_item_area_base` AS base ON base.`area` = displaced.`area`;

UPDATE `items` AS target
JOIN `tmp_title_item_number_ids` AS candidate ON candidate.`id` = target.`id`
SET target.`item_no` = NULL;

UPDATE `items` AS target
JOIN `tmp_title_item_displaced_numbers` AS displaced ON displaced.`id` = target.`id`
SET target.`item_no` = NULL;

UPDATE `items` AS target
JOIN `tmp_title_item_numbers` AS candidate ON candidate.`id` = target.`id`
SET target.`item_no` = candidate.`title_item_no`,
    target.`area` = LEFT(candidate.`title_item_no`, 1);

UPDATE `items` AS target
JOIN `tmp_title_item_displaced_numbers` AS displaced ON displaced.`id` = target.`id`
SET target.`item_no` = displaced.`item_no`,
    target.`area` = displaced.`area`;

DROP TEMPORARY TABLE `tmp_title_item_displaced_numbers`;
DROP TEMPORARY TABLE `tmp_title_item_area_base`;
DROP TEMPORARY TABLE `tmp_title_item_displaced_ids`;
DROP TEMPORARY TABLE `tmp_title_item_displaced`;
DROP TEMPORARY TABLE `tmp_title_item_number_ids`;
DROP TEMPORARY TABLE `tmp_title_item_numbers`;

SET SESSION sql_mode = @jp_old_sql_mode;
