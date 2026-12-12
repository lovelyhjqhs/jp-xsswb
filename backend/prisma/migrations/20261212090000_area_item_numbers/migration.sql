-- Backfill area-scoped public item numbers in upload order.
WITH numbered AS (
  SELECT
    id,
    CONCAT(
      COALESCE(area, 'X'),
      '-',
      LPAD(ROW_NUMBER() OVER (PARTITION BY COALESCE(area, 'X') ORDER BY created_at, id), 3, '0')
    ) AS generated_item_no
  FROM items
  WHERE item_no IS NULL
)
UPDATE items AS target
JOIN numbered AS candidate ON candidate.id = target.id
LEFT JOIN items AS occupied ON occupied.item_no = candidate.generated_item_no
SET target.item_no = candidate.generated_item_no
WHERE occupied.id IS NULL;
