import { prisma } from '../db/prisma.js';
import { DUMMY_HASH, hashPassword, verifyPassword } from '../utils/password.js';
import { ApiError, CODE } from '../utils/response.js';
import { createAdminSession, revokeAllAdminSessions } from './adminSession.service.js';
import { logAudit } from './audit.service.js';

export async function loginAdmin({ studentNo, password, context = {} }) {
  const adminCount = await prisma.user.count({ where: { role: 'admin' } });
  if (adminCount < 1) {
    await logAudit({ adminId: null, action: 'admin.login_blocked_configuration', targetType: 'admin_auth', detail: null });
    throw new ApiError(CODE.UNAUTHORIZED, '账号或密码错误', 401);
  }
  const admin = await prisma.user.findUnique({ where: { studentNo } });
  const passwordOk = await verifyPassword(password, admin?.passwordHash ?? DUMMY_HASH);

  if (!admin || admin.role !== 'admin' || !passwordOk) {
    await logAudit({ adminId: null, action: 'admin.login_failed', targetType: 'admin_auth', detail: null });
    throw new ApiError(CODE.UNAUTHORIZED, '账号或密码错误', 401);
  }
  if (admin.status !== 'active') {
    await logAudit({ adminId: admin.id, action: 'admin.login_blocked', targetType: 'admin_auth', targetId: admin.id });
    throw new ApiError(CODE.UNAUTHORIZED, '账号或密码错误', 401);
  }

  const updated = await prisma.user.update({
    where: { id: admin.id },
    data: { lastLoginAt: new Date() },
    select: { id: true, studentNo: true, name: true, role: true, status: true, lastLoginAt: true },
  });
  const session = await createAdminSession(updated, context);
  await logAudit({ adminId: admin.id, action: 'admin.login', targetType: 'admin_auth', targetId: admin.id });

  return { admin: updated, ...session };
}

export async function updateAdminAccount({ adminId, currentPassword, studentNo, newPassword }) {
  const admin = await prisma.user.findUnique({
    where: { id: adminId },
    select: { id: true, studentNo: true, name: true, role: true, status: true, passwordHash: true },
  });
  if (!admin || admin.role !== 'admin' || admin.status !== 'active') {
    throw ApiError.unauthorized('管理员账号无效，请重新登录');
  }
  if (!await verifyPassword(currentPassword, admin.passwordHash)) {
    throw ApiError.unauthorized('当前密码不正确');
  }

  const occupied = await prisma.user.findUnique({ where: { studentNo }, select: { id: true } });
  if (occupied && occupied.id !== adminId) {
    throw ApiError.conflict('该管理员账号已被占用');
  }

  let updated;
  try {
    updated = await prisma.user.update({
      where: { id: adminId },
      data: {
        studentNo,
        passwordHash: await hashPassword(newPassword),
      },
      select: { id: true, studentNo: true, name: true, role: true, status: true },
    });
  } catch (error) {
    if (error.code === 'P2002') throw ApiError.conflict('该管理员账号已被占用');
    throw error;
  }

  await revokeAllAdminSessions(adminId);
  await logAudit({
    adminId,
    action: 'admin.account.update',
    targetType: 'admin_auth',
    targetId: adminId,
    detail: { fromStudentNo: admin.studentNo, toStudentNo: studentNo },
  });
  return { admin: updated, reLoginRequired: true };
}

export async function listAdminAccounts() {
  return prisma.user.findMany({
    where: { role: 'admin' },
    select: {
      id: true,
      studentNo: true,
      name: true,
      status: true,
      lastLoginAt: true,
      createdAt: true,
    },
    orderBy: [{ createdAt: 'asc' }, { id: 'asc' }],
  });
}

export async function createAdminAccount({ actorId, studentNo, name, password }) {
  const occupied = await prisma.user.findUnique({ where: { studentNo }, select: { id: true } });
  if (occupied) throw ApiError.conflict('该账号已被使用');

  let admin;
  try {
    admin = await prisma.user.create({
      data: {
        studentNo,
        name,
        passwordHash: await hashPassword(password),
        role: 'admin',
        status: 'active',
      },
      select: { id: true, studentNo: true, name: true, role: true, status: true, createdAt: true },
    });
  } catch (error) {
    if (error.code === 'P2002') throw ApiError.conflict('该账号已被使用');
    throw error;
  }

  await logAudit({
    adminId: actorId,
    action: 'admin.account.create',
    targetType: 'admin_auth',
    targetId: admin.id,
    detail: { studentNo: admin.studentNo, name: admin.name },
  });
  return admin;
}
