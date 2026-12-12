// 恢复仓库内置的部门概况和工作动态；只创建缺失记录，不覆盖后台后续编辑。
import { createHash } from 'node:crypto';
import { readFile, stat } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

import { PrismaClient } from '@prisma/client';

const prisma = new PrismaClient();
const scriptDir = path.dirname(fileURLToPath(import.meta.url));
const projectRoot = path.resolve(scriptDir, '..');
const contentPath = path.join(projectRoot, 'backend', 'prisma', 'content', 'department-content.json');
const content = JSON.parse(await readFile(contentPath, 'utf8'));

async function ensureMedia(item) {
  const filePath = path.join(projectRoot, 'frontend', 'public', item.url.replace(/^\//, ''));
  let existing = await prisma.siteMedia.findFirst({
    where: { url: item.url, deletedAt: null },
    orderBy: { id: 'asc' },
  });
  if (!existing) {
    const [bytes, fileInfo] = await Promise.all([readFile(filePath), stat(filePath)]);
    existing = await prisma.siteMedia.create({
      data: {
        url: item.url,
        altText: item.altText,
        mimeType: item.mimeType,
        kind: 'image',
        visibility: 'public',
        byteSize: fileInfo.size,
        width: item.width,
        height: item.height,
        sha256: createHash('sha256').update(bytes).digest('hex'),
      },
    });
  }
  return existing;
}

async function main() {
  const mediaByKey = new Map();
  for (const item of content.media) {
    mediaByKey.set(item.key, await ensureMedia(item));
  }

  const categoryByKey = new Map();
  for (const item of content.categories) {
    const category = await prisma.siteCategory.upsert({
      where: { kind_slug: { kind: item.kind, slug: item.slug } },
      update: { name: item.name, sortOrder: item.sortOrder, enabled: true },
      create: {
        kind: item.kind,
        name: item.name,
        slug: item.slug,
        sortOrder: item.sortOrder,
        enabled: true,
      },
    });
    categoryByKey.set(item.key, category);
  }

  const existingProfile = await prisma.departmentProfile.findUnique({
    where: { profileKey: 'main' },
  });
  if (!existingProfile) {
    await prisma.departmentProfile.create({
      data: {
        profileKey: 'main',
        history: content.profile.history,
        organization: content.profile.organization,
        spirit: content.profile.spirit,
        logoMediaId: mediaByKey.get(content.profile.logoKey)?.id ?? null,
        status: 'published',
        publishedAt: new Date(),
      },
    });
  } else if (!existingProfile.logoMediaId) {
    await prisma.departmentProfile.update({
      where: { id: existingProfile.id },
      data: { logoMediaId: mediaByKey.get(content.profile.logoKey)?.id ?? null },
    });
  }

  for (const item of content.news) {
    const existing = await prisma.news.findUnique({ where: { slug: item.slug } });
    if (existing) continue;
    await prisma.news.create({
      data: {
        slug: item.slug,
        title: item.title,
        categoryId: categoryByKey.get(item.categoryKey)?.id ?? null,
        summary: item.summary,
        body: item.body,
        coverMediaId: mediaByKey.get(item.mediaKey)?.id ?? null,
        status: 'published',
        publishedAt: new Date(item.publishedAt),
      },
    });
  }

  console.log(`[content] 部门概况与 ${content.news.length} 条工作动态已恢复`);
}

main()
  .catch((error) => {
    console.error(`[content] 恢复失败：${error.message}`);
    process.exitCode = 1;
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
