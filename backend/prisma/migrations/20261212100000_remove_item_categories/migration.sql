-- Remove the legacy item-category feature. Existing item records are retained.
ALTER TABLE `items` DROP FOREIGN KEY `items_category_id_fkey`;
ALTER TABLE `items` DROP INDEX `items_category_id_idx`;
ALTER TABLE `items` MODIFY `category_id` INTEGER NULL;
DROP TABLE `categories`;
