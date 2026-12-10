import { createHash } from 'node:crypto';
import { afterAll, beforeEach, describe, expect, it } from 'vitest';

import { api } from './helpers/request.js';
import { prisma, resetDatabase } from './helpers/db.js';
import { createUser } from './helpers/fixtures.js';
import { bearer, loginAs } from './helpers/session.js';

let adminToken;

beforeEach(async () => {
  await resetDatabase();
  await createUser({ studentNo: '20240801', name: '审核管理员', role: 'admin' });
  adminToken = await loginAs('20240801');
});

afterAll(async () => {
  await prisma.$disconnect();
});

async function createMailbox(overrides = {}) {
  const queryNo = overrides.queryNo || 'JP-AAAA-BBBB-CCCC';
  return prisma.mailboxMessage.create({
    data: {
      submitMode: 'anonymous',
      subject: '晚自习安排建议',
      content: '希望图书馆晚间开放时间可以适当延长。',
      status: 'pending_review',
      publicAllowed: false,
      queryNo,
      queryCredentialHash: createHash('sha256').update(queryNo).digest('hex'),
      queryExpiresAt: new Date(Date.now() + 24 * 3600 * 1000),
      ...overrides,
    },
  });
}

describe('管理员审核游客投稿', () => {
  it('通过时可以回复学生，并按学生意愿发布整理后的公开内容', async () => {
    const row = await createMailbox({ publicAllowed: true });

    const response = await api()
      .post(`/api/admin/submissions/mailbox/${row.id}/approve`)
      .set(bearer(adminToken))
      .send({
        reply: '已转交图书馆，本周会公布调整后的开放时间。',
        publicAllowed: true,
        publicContent: '图书馆晚间开放时间将根据学生建议进行调整。',
      });

    expect(response.status).toBe(200);
    expect(response.body.data).toEqual(expect.objectContaining({
      status: 'approved',
      adminReply: '已转交图书馆，本周会公布调整后的开放时间。',
      publicAllowed: true,
      publicContent: '图书馆晚间开放时间将根据学生建议进行调整。',
    }));

    const status = await api()
      .post('/api/public/query/status')
      .send({ queryCode: row.queryNo });
    expect(status.body.data.reply).toBe('已转交图书馆，本周会公布调整后的开放时间。');
    expect(status.body.data.publicContent).toBe('图书馆晚间开放时间将根据学生建议进行调整。');
  });

  it('学生未同意公开时，管理员不能代替学生公开', async () => {
    const row = await createMailbox({ publicAllowed: false });

    const response = await api()
      .post(`/api/admin/submissions/mailbox/${row.id}/approve`)
      .set(bearer(adminToken))
      .send({ publicAllowed: true, publicContent: '不应被公开的内容' });

    expect(response.status).toBe(200);
    expect(response.body.data.publicAllowed).toBe(false);
    expect(response.body.data.publicContent).toBeNull();
  });

  it('驳回原因会作为给学生看的回复返回', async () => {
    const row = await createMailbox();

    const response = await api()
      .post(`/api/admin/submissions/mailbox/${row.id}/reject`)
      .set(bearer(adminToken))
      .send({ reason: '请补充具体楼层和希望调整的时间段' });

    expect(response.status).toBe(200);
    expect(response.body.data.status).toBe('rejected');

    const status = await api()
      .post('/api/public/query/status')
      .send({ queryCode: row.queryNo });
    expect(status.body.data).toEqual(expect.objectContaining({
      status: 'rejected',
      reply: '请补充具体楼层和希望调整的时间段',
    }));
  });

  it('标记已处理时记录回复和处理时间', async () => {
    const row = await createMailbox({ status: 'approved' });

    const response = await api()
      .post(`/api/admin/submissions/mailbox/${row.id}/process`)
      .set(bearer(adminToken))
      .send({ reply: '已与相关部门沟通，开放时间下周调整。' });

    expect(response.status).toBe(200);
    expect(response.body.data.status).toBe('processed');
    expect(response.body.data.adminReply).toBe('已与相关部门沟通，开放时间下周调整。');
    expect(response.body.data.processedAt).toBeTruthy();
  });

  it('不允许跳过当前状态直接处理', async () => {
    const row = await createMailbox({ status: 'pending_review' });

    const response = await api()
      .post(`/api/admin/submissions/mailbox/${row.id}/process`)
      .set(bearer(adminToken))
      .send({ reply: '越级处理' });

    expect(response.status).toBe(409);
  });
});
