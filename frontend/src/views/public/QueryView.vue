<script setup>
import { onMounted, reactive, ref } from 'vue';
import { Search } from '@element-plus/icons-vue';
import { queryPublicSubmission } from '../../api/public.js';
import { formatDateTime } from '../../utils/format.js';

const form = reactive({ queryCode: '', queryNo: '', queryCredential: '' });
const loading = ref(false);
const errorMessage = ref('');
const result = ref(null);
const legacyMode = ref(false);
const statusLabels = { pending_review: '等待处理', approved: '已受理', processing: '处理中', processed: '已处理', rejected: '未通过', archived: '已归档', deleted: '已删除' };
const statusClasses = { pending_review: 'tag-pending', approved: 'tag-open', processing: 'tag-open', processed: 'tag-resolved', rejected: 'tag-rejected', archived: 'tag-offline', deleted: 'tag-offline' };
onMounted(() => {
  const injectedCode = window.history.state?.queryCode;
  if (typeof injectedCode === 'string' && injectedCode) form.queryCode = injectedCode;
});
function statusText(value) { return statusLabels[value] || value || '未知状态'; }
function normalizeCode(value) {
  return value.trim().toUpperCase().replace(/\s+/g, '');
}
function toggleLegacyMode() {
  legacyMode.value = !legacyMode.value;
  errorMessage.value = '';
  result.value = null;
}
async function submit() {
  const queryCode = normalizeCode(form.queryCode);
  const queryNo = normalizeCode(form.queryNo);
  const queryCredential = form.queryCredential.trim();
  if (!legacyMode.value && !queryCode) {
    errorMessage.value = '请输入查询码';
    return;
  }
  if (legacyMode.value && (!queryNo || !queryCredential)) {
    errorMessage.value = '请输入旧版查询编号和查询凭证';
    return;
  }
  loading.value = true;
  errorMessage.value = '';
  result.value = null;
  try {
    result.value = await queryPublicSubmission(
      legacyMode.value ? { queryNo, queryCredential } : { queryCode },
    );
  } catch (error) {
    errorMessage.value = error.message || '查询失败，请检查查询码是否正确';
  } finally {
    loading.value = false;
  }
}
</script>

<template>
  <div class="page query-page">
    <header class="page-heading">
      <h1>查询处理进度</h1>
      <p>输入提交成功后获得的查询码，即可查看信件或反馈的处理状态和回复。</p>
    </header>

    <section class="query-panel">
      <el-form :model="form" label-position="top" @submit.prevent="submit">
        <el-form-item v-if="!legacyMode" label="查询码" required>
          <el-input v-model="form.queryCode" size="large" autocomplete="off" maxlength="20" placeholder="例如 7K3M9Q" @blur="form.queryCode = normalizeCode(form.queryCode)" />
          <p class="field-tip">新版查询码为 6 位字母数字，不区分大小写；旧版 JP 查询码仍可输入。</p>
        </el-form-item>
        <template v-else>
          <el-form-item label="旧版查询编号" required>
            <el-input v-model="form.queryNo" size="large" autocomplete="off" placeholder="请输入旧版查询编号" />
          </el-form-item>
          <el-form-item label="旧版查询凭证" required>
            <el-input v-model="form.queryCredential" size="large" type="password" show-password autocomplete="off" placeholder="请输入旧版查询凭证" />
          </el-form-item>
        </template>
        <button class="legacy-link" type="button" @click="toggleLegacyMode">
          {{ legacyMode ? '返回使用新版查询码' : '使用旧版查询编号和凭证' }}
        </button>
        <el-alert v-if="errorMessage" type="error" :closable="false" :title="errorMessage" />
        <el-button class="submit-button" type="primary" size="large" :loading="loading" :icon="Search" @click="submit">查询进度</el-button>
      </el-form>
    </section>

    <section v-if="result" class="result-panel" aria-live="polite">
      <div class="result-top">
        <span class="result-label">当前状态</span>
        <span class="tag" :class="statusClasses[result.status] || 'tag-offline'">{{ statusText(result.statusText || result.status) }}</span>
      </div>
      <h2 v-if="result.subject">{{ result.subject }}</h2>
      <dl>
        <div><dt>查询码</dt><dd>{{ result.queryCode || result.queryNo || form.queryCode || form.queryNo }}</dd></div>
        <div v-if="result.submittedAt"><dt>提交时间</dt><dd>{{ formatDateTime(result.submittedAt) }}</dd></div>
        <div v-if="result.updatedAt"><dt>最近更新</dt><dd>{{ formatDateTime(result.updatedAt) }}</dd></div>
        <div v-if="result.processedAt"><dt>处理时间</dt><dd>{{ formatDateTime(result.processedAt) }}</dd></div>
      </dl>
      <div v-if="result.reply || result.publicReply" class="reply">
        <strong>处理回复</strong>
        <p>{{ result.reply || result.publicReply }}</p>
      </div>
      <div v-if="result.publicContent" class="reply public-content">
        <strong>公开内容</strong>
        <p>{{ result.publicContent }}</p>
      </div>
    </section>
  </div>
</template>

<style scoped>
.query-page { max-width: 620px; }

.page-heading { padding: 38px 0 40px; }
.page-heading h1 { font-size: clamp(40px, 5.2vw, 60px); font-weight: 600; letter-spacing: -0.045em; line-height: 1.02; }
.page-heading p { margin: 16px 0 0; color: var(--text-2); font-size: 17px; line-height: 1.55; }

.query-panel,
.result-panel { margin-top: 8px; padding: 34px; border: 1px solid rgba(0, 0, 0, 0.06); border-radius: 28px; background: #f5f5f7; }
.query-panel :deep(.el-alert) { margin-bottom: 16px; }
.field-tip { margin: 6px 0 0; color: var(--text-3); font-size: 12px; }
.legacy-link { padding: 0; border: 0; background: transparent; color: var(--text-3); font: inherit; font-size: 13px; text-decoration: underline; text-underline-offset: 3px; cursor: pointer; }
.submit-button { width: 100%; margin-top: 8px; }

.result-panel { margin-top: 20px; }
.result-top { display: flex; align-items: center; justify-content: space-between; gap: 12px; padding-bottom: 20px; border-bottom: 1px solid rgba(0, 0, 0, 0.06); }
.result-panel h2 { margin: 22px 0 0; font-size: 22px; line-height: 1.35; }
.result-label { color: var(--text-2); font-size: 14px; }
.result-panel dl { display: grid; gap: 12px; margin: 20px 0 0; }
.result-panel dl div { display: grid; grid-template-columns: 90px minmax(0, 1fr); gap: 8px; font-size: 15px; }
.result-panel dt { color: var(--text-3); }
.result-panel dd { margin: 0; word-break: break-word; }
.reply { margin-top: 24px; padding: 20px; border-radius: 16px; background: #fff; }
.public-content { background: #eef5ff; }
.reply strong { font-size: 15px; }
.reply p { margin: 8px 0 0; white-space: pre-wrap; color: var(--text-2); font-size: 15px; line-height: 1.6; }

@media (max-width: 560px) {
  .page-heading { padding-top: 30px; }
  .page-heading h1 { font-size: 40px; }
  .query-panel,
  .result-panel { padding: 24px; }
}
</style>
