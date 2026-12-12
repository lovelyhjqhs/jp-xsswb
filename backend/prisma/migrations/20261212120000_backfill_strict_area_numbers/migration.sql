-- Continue area numbering after the highest existing valid number.
WITH valid_max AS (
  SELECT
    area,
    MAX(CAST(SUBSTRING(item_no, 3) AS UNSIGNED)) AS max_no
  FROM items
  WHERE area IN ('A', 'B', 'D')
    AND item_no REGEXP '^[ABD]-[0-9]{3,}$'
  GROUP BY area
),
sequence_source AS (
  SELECT
    id,
    area,
    ROW_NUMBER() OVER (PARTITION BY area ORDER BY created_at, id) AS row_num
  FROM items
  WHERE item_no IS NULL
    AND area IN ('A', 'B', 'D')
),
numbered AS (
  SELECT
    source.id,
    CONCAT(source.area, '-', LPAD(COALESCE(maxima.max_no, 0) + source.row_num, 3, '0')) AS item_no
  FROM sequence_source AS source
  LEFT JOIN valid_max AS maxima ON maxima.area = source.area
)
UPDATE items AS target
JOIN numbered AS candidate ON candidate.id = target.id
SET target.item_no = candidate.item_no;
