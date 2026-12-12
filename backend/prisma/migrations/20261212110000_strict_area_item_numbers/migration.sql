-- Only A-/B-/D- numbers are public. Clear legacy LF/custom/X formats.
UPDATE `items`
SET `item_no` = NULL
WHERE `item_no` IS NOT NULL
  AND `item_no` NOT REGEXP '^[ABD]-[0-9]{3,}$';

ALTER TABLE `items`
  ADD CONSTRAINT `items_item_no_format_chk`
  CHECK (`item_no` IS NULL OR `item_no` REGEXP '^[ABD]-[0-9]{3,}$');
