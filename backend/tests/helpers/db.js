// 测试数据库清理工具。
import { prisma } from '../../src/db/prisma.js';

/** 清空业务表。顺序按外键依赖从叶子到根，避免约束报错。 */
export async function resetDatabase() {
  await prisma.lostFoundInquiry.deleteMany();
  await prisma.canteenFeedback.deleteMany();
  await prisma.mailboxMessage.deleteMany();
  await prisma.canteenReportMedia.deleteMany();
  await prisma.canteenMonthlyReport.deleteMany();
  await prisma.news.deleteMany();
  await prisma.departmentProfile.deleteMany();
  await prisma.siteMedia.deleteMany();
  await prisma.siteCategory.deleteMany();
  await prisma.itemImage.deleteMany();
  await prisma.report.deleteMany();
  await prisma.auditLog.deleteMany();
  await prisma.adminSession.deleteMany();
  await prisma.item.deleteMany();
  await prisma.studentWhitelist.deleteMany();
  await prisma.user.deleteMany();
}

export { prisma };
