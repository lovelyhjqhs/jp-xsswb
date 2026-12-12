-- Backfill area-scoped public item numbers in upload order.
-- MySQL 5.7 compatible: no CTE or window functions.
DROP TEMPORARY TABLE IF EXISTS `tmp_area_item_numbers`;

CREATE TEMPORARY TABLE `tmp_area_item_numbers` (
  `id` INT NOT NULL PRIMARY KEY,
  `generated_item_no` VARCHAR(40) NOT NULL
);

INSERT INTO `tmp_area_item_numbers` (`id`, `generated_item_no`)
SELECT
  source.`id`,
  CONCAT(
    COALESCE(source.`area`, 'X'),
    '-',
    LPAD((
      SELECT COUNT(*)
      FROM `items` AS prior
      WHERE prior.`item_no` IS NULL
        AND COALESCE(prior.`area`, 'X') = COALESCE(source.`area`, 'X')
        AND (
          prior.`created_at` < source.`created_at`
          OR (prior.`created_at` = source.`created_at` AND prior.`id` <= source.`id`)
        )
    ), 3, '0')
  )
FROM `items` AS source
WHERE source.`item_no` IS NULL;

UPDATE `items` AS target
JOIN `tmp_area_item_numbers` AS candidate ON candidate.`id` = target.`id`
LEFT JOIN `items` AS occupied ON occupied.`item_no` = candidate.`generated_item_no`
SET target.`item_no` = candidate.`generated_item_no`
WHERE occupied.`id` IS NULL;

DROP TEMPORARY TABLE `tmp_area_item_numbers`;
