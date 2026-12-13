-- A leading manual number in the item title is the source of truth, for example:
-- "D-020《给青年的十二封信》..." -> item_no = "D-020".
-- Skip duplicate target numbers so the unique item_no constraint is never violated.
-- CAST must accept the numeric prefix before trailing title text on MySQL 5.7 and 8.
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

DELETE candidate
FROM `tmp_title_item_numbers` AS candidate
JOIN `items` AS occupied ON occupied.`item_no` = candidate.`title_item_no`
LEFT JOIN `tmp_title_item_number_ids` AS replacing ON replacing.`id` = occupied.`id`
WHERE replacing.`id` IS NULL;

DROP TEMPORARY TABLE `tmp_title_item_number_ids`;

UPDATE `items` AS target
JOIN `tmp_title_item_numbers` AS candidate ON candidate.`id` = target.`id`
SET target.`item_no` = NULL;

UPDATE `items` AS target
JOIN `tmp_title_item_numbers` AS candidate ON candidate.`id` = target.`id`
SET target.`item_no` = candidate.`title_item_no`,
    target.`area` = LEFT(candidate.`title_item_no`, 1);

DROP TEMPORARY TABLE `tmp_title_item_numbers`;

SET SESSION sql_mode = @jp_old_sql_mode;
