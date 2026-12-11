import { serializeCookie } from '../../utils/cookies.js';
import { ADMIN_CSRF_COOKIE, ADMIN_SESSION_COOKIE, cookieOptions, csrfCookieOptions, revokeAdminSession } from '../../services/adminSession.service.js';
import * as adminAuthService from '../../services/adminAuth.service.js';
import { recordLoginFailure, resetLoginFailures } from '../../middlewares/loginRateLimit.js';
import { CODE, success } from '../../utils/response.js';
import { parseCookies } from '../../utils/cookies.js';
import { resolveAdminSession } from '../../services/adminSession.service.js';

const publicAdmin = (admin) => ({
  id: admin.id,
  studentNo: admin.studentNo,
  name: admin.name,
  role: admin.role,
  status: admin.status,
  lastLoginAt: admin.lastLoginAt,
});

export async function login(req, res) {
  res.setHeader('Cache-Control', 'no-store');
  res.setHeader('Pragma', 'no-cache');
  try {
    const data = await adminAuthService.loginAdmin({
      ...req.body,
      context: { ip: req.ip, userAgent: req.get('user-agent') },
    });
    resetLoginFailures(req.ip);
    res.setHeader('Set-Cookie', [
      serializeCookie(ADMIN_SESSION_COOKIE, data.rawSession, cookieOptions(data.maxAge)),
      serializeCookie(ADMIN_CSRF_COOKIE, data.rawCsrf, csrfCookieOptions(data.maxAge)),
    ]);
    return success(res, { admin: publicAdmin(data.admin), expiresAt: data.expiresAt }, '登录成功');
  } catch (error) {
    if (error.code === CODE.UNAUTHORIZED) recordLoginFailure(req.ip);
    throw error;
  }
}

export async function me(req, res) {
  const cookies = parseCookies(req.headers.cookie);
  const session = req.adminSession || await resolveAdminSession(cookies[ADMIN_SESSION_COOKIE]);
  return success(res, { admin: publicAdmin(session.admin), expiresAt: session.expiresAt });
}

export async function updateAccount(req, res) {
  const data = await adminAuthService.updateAdminAccount({
    adminId: req.user.id,
    currentPassword: req.body.currentPassword,
    studentNo: req.body.studentNo,
    newPassword: req.body.newPassword,
  });
  return success(res, data, '管理员账号和密码已更新，请重新登录');
}

export async function listAdmins(_req, res) {
  return success(res, await adminAuthService.listAdminAccounts());
}

export async function createAdmin(req, res) {
  const admin = await adminAuthService.createAdminAccount({
    actorId: req.user.id,
    studentNo: req.body.studentNo,
    name: req.body.name,
    password: req.body.password,
  });
  return success(res, admin, '管理员账号已创建', 201);
}

export async function logout(req, res) {
  const cookies = parseCookies(req.headers.cookie);
  await revokeAdminSession(cookies[ADMIN_SESSION_COOKIE], req.user?.id ?? null);
  const expired = new Date(0);
  res.setHeader('Set-Cookie', [
    serializeCookie(ADMIN_SESSION_COOKIE, '', { ...cookieOptions(0), expires: expired }),
    serializeCookie(ADMIN_CSRF_COOKIE, '', { ...csrfCookieOptions(0), expires: expired }),
  ]);
  return success(res, null, '已退出登录');
}
