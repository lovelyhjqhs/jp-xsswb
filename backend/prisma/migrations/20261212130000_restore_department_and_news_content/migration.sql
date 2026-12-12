-- Restore the published department profile and special-education news.
-- All statements are idempotent and preserve later administrator edits.

INSERT INTO `site_categories`
  (`kind`, `name`, `slug`, `sort_order`, `enabled`, `created_at`, `updated_at`)
VALUES
  ('news', '特教共建', 'special-education', 1, 1, NOW(3), NOW(3))
ON DUPLICATE KEY UPDATE
  `name` = VALUES(`name`),
  `enabled` = 1,
  `updated_at` = NOW(3);

SET @news_category_id = (
  SELECT `id`
  FROM `site_categories`
  WHERE `kind` = 'news' AND `slug` = 'special-education'
  LIMIT 1
);

INSERT INTO `site_media`
  (`url`, `alt_text`, `mime_type`, `kind`, `visibility`, `byte_size`, `width`, `height`, `sha256`, `created_at`)
SELECT
  '/images/department-logo.webp',
  '上海市建平中学学生事务部部门标识',
  'image/webp',
  'image',
  'public',
  54038,
  1212,
  800,
  '5FFF1B54378735D7EC621946C6191DBAFFD7DECA51499CD8DAD45003B4AABE54',
  NOW(3)
WHERE NOT EXISTS (
  SELECT 1 FROM `site_media` WHERE `url` = '/images/department-logo.webp'
);

INSERT INTO `site_media`
  (`url`, `alt_text`, `mime_type`, `kind`, `visibility`, `byte_size`, `width`, `height`, `sha256`, `created_at`)
SELECT
  '/images/special-education-visit.webp',
  '学生事务部学生在浦东特教校区入口前合影',
  'image/webp',
  'image',
  'public',
  150594,
  1280,
  853,
  '58125E7C3F3590C7444B33B01BF35047081E0BE4746A20190F73F020FE6FAFE8',
  NOW(3)
WHERE NOT EXISTS (
  SELECT 1 FROM `site_media` WHERE `url` = '/images/special-education-visit.webp'
);

INSERT INTO `site_media`
  (`url`, `alt_text`, `mime_type`, `kind`, `visibility`, `byte_size`, `width`, `height`, `sha256`, `created_at`)
SELECT
  '/images/special-education-volunteer.webp',
  '三名佩戴服务标识的学生在特教共建活动现场合影',
  'image/webp',
  'image',
  'public',
  179456,
  1280,
  960,
  '405099A8964316360DAB2D8C6689F03ABB949F0D21B669A8AA38342FE34FDE94',
  NOW(3)
WHERE NOT EXISTS (
  SELECT 1 FROM `site_media` WHERE `url` = '/images/special-education-volunteer.webp'
);

SET @logo_media_id = (
  SELECT `id` FROM `site_media`
  WHERE `url` = '/images/department-logo.webp'
  ORDER BY `id` LIMIT 1
);
SET @visit_media_id = (
  SELECT `id` FROM `site_media`
  WHERE `url` = '/images/special-education-visit.webp'
  ORDER BY `id` LIMIT 1
);
SET @volunteer_media_id = (
  SELECT `id` FROM `site_media`
  WHERE `url` = '/images/special-education-volunteer.webp'
  ORDER BY `id` LIMIT 1
);

INSERT INTO `department_profiles`
  (`profile_key`, `history`, `organization`, `spirit`, `logo_media_id`, `status`, `published_at`, `created_at`, `updated_at`)
SELECT
  'main',
  '学生事务部以“务实、理行、爱心”为部门宗旨。这一宗旨在总结过往工作经验的基础上凝练而成，浓缩了我们的服务理念，彰显求真务实的工作作风、知行合一的工作方式与以生为本的服务情怀，清晰回应了为谁服务、如何服务的核心问题，是我们开展各项工作的指引。我们将这一宗旨贯穿工作策划、落地推进、成效复盘的全过程，融入日常管理、服务保障与队伍建设之中，推动学生事务工作走向规范、高效，更有温度。',
  '学生事务部是上海市建平中学学生会下设部门。部门以服务全体建平学子为核心，主要承担学生意见收集、诉求反馈、特教跟进、食堂面对面、失物招领处管理等工作，同时配合其他部门，在930国庆通宵活动、运动会、趣味运动会等校园活动中负责巡游、保障现场秩序与安全。我们搭建起学生与学校之间的沟通桥梁，倾听同学心声、传递大家的想法，助力校园自主管理，默默守护每一场校园活动，以细致周到的服务打造温暖友好的校园环境。',
  '“务实”，代表实事求是、务实高效，体察真实情况、落实可行举措、追求实际成效，拒绝形式主义，把工作落到服务同学的实处；“理行”，代表知行合一、以理导行，将制度规范与服务理念转化为有序协同的实际行动，做到言行一致；“爱心”，代表饱含温情、用心服务，将关怀融入管理服务的每一处，尊重、理解并善待每一位同学，让服务更有温度。三者相辅相成、融为一体，指引我们立足务实导向优化作风，依托知行合一提升执行力，坚守服务本心传递人文关怀，把宗旨落到每一项日常工作里。',
  @logo_media_id,
  'published',
  NOW(3),
  NOW(3),
  NOW(3)
WHERE NOT EXISTS (
  SELECT 1 FROM `department_profiles` WHERE `profile_key` = 'main'
);

INSERT INTO `news`
  (`slug`, `title`, `category_id`, `summary`, `body`, `cover_media_id`, `status`, `published_at`, `created_at`, `updated_at`)
SELECT
  'special-education-visit',
  '走进浦东特教，开展共建交流',
  @news_category_id,
  '学生事务部学生走进浦东特教开展参访交流，在实地了解中增进对特殊教育的认识。',
  '学生事务部学生来到浦东特教开展参访交流。同学们在校区入口前合影，实地了解特殊教育学校的校园环境与育人氛围。\n\n此次参访为同学们提供了走近特教、理解差异的实践机会。学生事务部将继续以尊重、理解和陪伴为出发点，推动共建交流走深走实。',
  @visit_media_id,
  'published',
  NOW(3),
  NOW(3),
  NOW(3)
WHERE NOT EXISTS (
  SELECT 1 FROM `news` WHERE `slug` = 'special-education-visit'
);

INSERT INTO `news`
  (`slug`, `title`, `category_id`, `summary`, `body`, `cover_media_id`, `status`, `published_at`, `created_at`, `updated_at`)
SELECT
  'special-education-volunteer-service',
  '特教共建活动中的学生志愿者',
  @news_category_id,
  '在特教共建活动中，学生志愿者佩戴服务标识，以饱满状态参与现场活动。',
  '在特教共建活动的现场，学生事务部学生志愿者佩戴服务标识，参与活动保障与交流互动。镜头记录下同学们投入志愿服务的瞬间。\n\n学生事务部将持续重视每一次服务实践，在交流与陪伴中传递校园温度。',
  @volunteer_media_id,
  'published',
  NOW(3),
  NOW(3),
  NOW(3)
WHERE NOT EXISTS (
  SELECT 1 FROM `news` WHERE `slug` = 'special-education-volunteer-service'
);
