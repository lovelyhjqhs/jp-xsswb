-- Continue area numbering after the highest existing valid number.
-- MySQL 5.7 compatible: no CTE or window functions.
DROP TEMPORARY TABLE IF EXISTS `tmp_strict_area_numbers`;

CREATE TEMPORARY TABLE `tmp_strict_area_numbers` (
  `id` INT NOT NULL PRIMARY KEY,
  `generated_item_no` VARCHAR(40) NOT NULL
);

INSERT INTO `tmp_strict_area_numbers` (`id`, `generated_item_no`)
SELECT
  source.`id`,
  CONCAT(
    source.`area`,
    '-',
    LPAD(
      COALESCE((
        SELECT MAX(CAST(SUBSTRING(valid.`item_no`, 3) AS UNSIGNED))
        FROM `items` AS valid
        WHERE valid.`area` = source.`area`
          AND valid.`item_no` REGEXP '^[ABD]-[0-9]{3,}$'
      ), 0)
      + (
        SELECT COUNT(*)
        FROM `items` AS prior
        WHERE prior.`area` = source.`area`
          AND prior.`item_no` IS NULL
          AND (
            prior.`created_at` < source.`created_at`
            OR (prior.`created_at` = source.`created_at` AND prior.`id` <= source.`id`)
          )
      ),
      3,
      '0'
    )
  )
FROM `items` AS source
WHERE source.`item_no` IS NULL
  AND source.`area` IN ('A', 'B', 'D');

UPDATE `items` AS target
JOIN `tmp_strict_area_numbers` AS candidate ON candidate.`id` = target.`id`
LEFT JOIN `items` AS occupied ON occupied.`item_no` = candidate.`generated_item_no`
SET target.`item_no` = candidate.`generated_item_no`
WHERE occupied.`id` IS NULL;

DROP TEMPORARY TABLE `tmp_strict_area_numbers`;
