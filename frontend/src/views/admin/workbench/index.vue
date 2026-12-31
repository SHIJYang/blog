<template>
  <div class="workbench-admin">
    <!-- 统计 -->
    <section class="stat-row" aria-label="工作台统计">
      <article class="stat-item">
        <span>项目总数</span>
        <strong>{{ stats.total }}</strong>
      </article>
      <article class="stat-item">
        <span>已启用</span>
        <strong>{{ stats.enabled }}</strong>
      </article>
      <article class="stat-item">
        <span>推荐项目</span>
        <strong>{{ stats.featured }}</strong>
      </article>
      <article class="stat-item">
        <span>累计下载</span>
        <strong>{{ stats.downloads }}</strong>
      </article>
    </section>

    <section class="wb-panel">
      <div class="wb-toolbar">
        <div class="wb-toolbar__left">
          <UiInput
            v-model="query.keyword"
            class="wb-search-input"
            placeholder="搜索项目名称、仓库或分类"
            clearable
            :prefix-icon="Search"
            @clear="handleSearch"
            @keyup.enter="handleSearch"
          />
          <UiSelect
            v-model="query.status"
            placeholder="全部状态"
            clearable
            style="width: 130px"
            @change="handleSearch"
          >
            <UiOption label="已启用" value="1" />
            <UiOption label="已停用" value="0" />
          </UiSelect>
          <UiButton :icon="RefreshCw" :loading="loading" @click="load">刷新</UiButton>
        </div>

        <div class="wb-toolbar__right">
          <UiButton :icon="Settings" @click="openSettings">GitHub 设置</UiButton>
          <UiverseCtaButton @click="openCreate">
            <Plus :size="18" />
            新增项目
          </UiverseCtaButton>
        </div>
      </div>

      <UiTable :data="tableData" v-loading="loading" class="wb-table" row-key="id">
        <UiTableColumn label="项目" min-width="240">
          <template #default="{ row }">
            <div class="project-cell">
              <span class="project-avatar" aria-hidden="true">
                <img v-if="row.repoMeta?.avatarUrl" :src="row.repoMeta.avatarUrl" alt="" loading="lazy" />
                <Package v-else :size="18" />
              </span>
              <div class="project-cell__body">
                <strong class="project-name">{{ row.name }}</strong>
                <code class="project-repo">{{ row.repo }}</code>
              </div>
            </div>
          </template>
        </UiTableColumn>

        <UiTableColumn label="分类 / 标签" min-width="150">
          <template #default="{ row }">
            <div class="tag-cell">
              <span v-if="row.category" class="category-text">{{ row.category }}</span>
              <div v-if="row.tags?.length" class="tag-list">
                <UiTag v-for="t in row.tags.slice(0, 2)" :key="t" size="small" effect="plain">
                  {{ t }}
                </UiTag>
                <span v-if="row.tags.length > 2" class="more-tag">+{{ row.tags.length - 2 }}</span>
              </div>
              <span v-if="!row.category && !row.tags?.length" class="text-secondary">—</span>
            </div>
          </template>
        </UiTableColumn>

        <UiTableColumn label="最新版本" min-width="170">
          <template #default="{ row }">
            <div class="version-cell">
              <template v-if="row.releaseTag">
                <strong class="version-tag">{{ row.releaseTag }}</strong>
                <span class="version-date">{{ formatDate(row.releasePublishedAt) || '—' }}</span>
              </template>
              <span v-else class="text-secondary">暂无 Release</span>
              <UiTooltip v-if="row.syncError" :content="row.syncError" placement="top">
                <UiTag size="small" type="warning" effect="plain">同步提示</UiTag>
              </UiTooltip>
            </div>
          </template>
        </UiTableColumn>

        <UiTableColumn label="下载项" width="110" align="center">
          <template #default="{ row }">
            <div class="download-count-cell">
              <span>{{ row.assets?.length || 0 }} 个资产</span>
              <span v-if="row.includeSource === 1" class="text-muted-small">含源码</span>
            </div>
          </template>
        </UiTableColumn>

        <UiTableColumn label="排序" width="80" align="right">
          <template #default="{ row }">
            <span class="num-cell">{{ row.sort }}</span>
          </template>
        </UiTableColumn>

        <UiTableColumn label="状态" width="90" align="center">
          <template #default="{ row }">
            <UiTag :type="row.status === 1 ? 'success' : 'info'" size="small">
              {{ row.status === 1 ? '已启用' : '已停用' }}
            </UiTag>
          </template>
        </UiTableColumn>

        <UiTableColumn label="推荐" width="80" align="center">
          <template #default="{ row }">
            <UiTag v-if="row.featured === 1" type="primary" size="small" effect="plain">推荐</UiTag>
            <span v-else class="text-secondary">—</span>
          </template>
        </UiTableColumn>

        <UiTableColumn label="累计下载" width="100" align="right">
          <template #default="{ row }">
            <span class="num-cell">{{ row.downloadCount }}</span>
          </template>
        </UiTableColumn>

        <UiTableColumn label="操作" width="220" align="right" fixed="right">
          <template #default="{ row }">
            <div class="row-actions">
              <UiButton size="small" link type="primary" :icon="Edit" @click="openEdit(row)">编辑</UiButton>
              <UiButton
                size="small"
                link
                :icon="RefreshCw"
                :loading="syncingId === row.id"
                @click="handleSync(row)"
              >
                同步
              </UiButton>
              <UiButton size="small" link type="danger" :icon="Delete" @click="handleDelete(row)">删除</UiButton>
            </div>
          </template>
        </UiTableColumn>

        <template #empty>
          <div class="wb-empty">
            <UiEmpty description="还没有工作台项目" :image-size="64" />
            <p>点击右上角「新增项目」，填入 GitHub 仓库并拉取信息，勾选要提供的下载包后保存即可。</p>
          </div>
        </template>
      </UiTable>

      <div v-if="total > query.size" class="pagination-row">
        <UiPagination
          v-model:current-page="query.current"
          v-model:page-size="query.size"
          :page-sizes="[10, 20, 50]"
          layout="total, sizes, prev, pager, next"
          :total="total"
          @size-change="handleSizeChange"
          @current-change="handleCurrentChange"
        />
      </div>
    </section>

    <!-- 新增 / 编辑项目 -->
    <UiDialog
      v-model="dialogVisible"
      :title="editingId ? '编辑工作台项目' : '新增工作台项目'"
      width="680px"
      destroy-on-close
    >
      <UiForm label-position="top" class="wb-form" @submit.prevent="handleSave">
        <UiFormItem label="GitHub 仓库">
          <div class="repo-row">
            <UiInput
              v-model="form.repo"
              placeholder="owner/repo 或 https://github.com/owner/repo"
              clearable
              @keyup.enter="handlePreview"
            />
            <UiButton :loading="previewing" :icon="Download" @click="handlePreview">拉取信息</UiButton>
          </div>
          <p v-if="previewInfo" class="form-hint">
            已获取：{{ previewInfo.fullName }}
            <template v-if="previewInfo.meta?.stars !== undefined"> · ★ {{ previewInfo.meta.stars }}</template>
            <template v-if="previewInfo.meta?.license"> · {{ previewInfo.meta.license }}</template>
            <template v-if="previewInfo.meta?.defaultBranch"> · 默认分支 {{ previewInfo.meta.defaultBranch }}</template>
          </p>
          <p v-else class="form-hint">
            填写 GitHub 仓库后点击「拉取信息」，自动带出名称、简介、最新 Release 与下载资产。
          </p>
        </UiFormItem>

        <div class="form-grid">
          <UiFormItem label="展示名称">
            <UiInput v-model="form.name" placeholder="前台显示的项目名称" maxlength="100" />
          </UiFormItem>
          <UiFormItem label="分类">
            <UiInput v-model="form.category" placeholder="如：AI / 开发工具 / 前端" maxlength="50" clearable />
          </UiFormItem>
        </div>

        <UiFormItem label="标签">
          <UiInput v-model="form.tagsText" placeholder="多个标签用逗号分隔，如：开源, 效率工具" />
        </UiFormItem>

        <UiFormItem label="简介">
          <UiInput
            v-model="form.description"
            type="textarea"
            :rows="3"
            placeholder="一句话介绍这个项目"
            maxlength="2000"
            show-word-limit
            resize="vertical"
          />
        </UiFormItem>

        <div class="form-grid">
          <UiFormItem label="源码分支">
            <UiInput v-model="form.branch" placeholder="main" maxlength="100" clearable />
            <p class="form-hint">提供源码包时使用；留空使用仓库默认分支。</p>
          </UiFormItem>
          <UiFormItem label="排序">
            <UiInputNumber v-model="form.sort" :min="-999999" :max="999999" placeholder="0" class="sort-input" />
            <p class="form-hint">数字越小越靠前；推荐项目优先展示。</p>
          </UiFormItem>
        </div>

        <div class="form-switches">
          <div class="switch-line">
            <UiSwitch v-model="form.includeSource" :active-value="1" :inactive-value="0" aria-label="提供源码包" />
            <span>提供源码包（zip / tar.gz）</span>
          </div>
          <div class="switch-line">
            <UiSwitch v-model="form.featured" :active-value="1" :inactive-value="0" aria-label="推荐项目" />
            <span>推荐项目</span>
          </div>
          <div class="switch-line">
            <UiSwitch v-model="form.status" :active-value="1" :inactive-value="0" aria-label="启用项目" />
            <span>启用（前台展示）</span>
          </div>
        </div>

        <UiFormItem label="Release 下载资产">
          <div v-if="releaseInfo" class="release-box">
            <div class="release-head">
              <div class="release-head__main">
                <strong>{{ releaseInfo.tag || '未命名版本' }}</strong>
                <span v-if="releaseInfo.publishedAt" class="release-date">
                  {{ formatDate(releaseInfo.publishedAt) }}
                </span>
              </div>
              <UiButton v-if="form.assets.length" size="small" text @click="toggleAllAssets">
                {{ allAssetsChecked ? '取消全选' : '全选' }}
              </UiButton>
            </div>
            <UiCheckboxGroup v-if="form.assets.length" v-model="checkedAssetIds" class="asset-list">
              <div v-for="asset in form.assets" :key="asset.id" class="asset-row">
                <UiCheckbox :value="asset.id" class="asset-check">
                  <span class="asset-name">{{ asset.name }}</span>
                </UiCheckbox>
                <span class="asset-size">{{ formatBytes(asset.size) }}</span>
              </div>
            </UiCheckboxGroup>
            <p v-else class="form-hint">该 Release 没有可下载资产，可仅提供源码包或留空。</p>
            <p v-if="editingId && !previewedOnce && initialAssetMode === 'selected'" class="form-hint">
              当前仅列出已选资产，点击上方「拉取信息」可刷新完整资产列表。
            </p>
          </div>
          <p v-else-if="!form.repo" class="form-hint">
            先填写仓库并拉取信息，这里会列出最新 Release 的下载资产。
          </p>
          <p v-else class="form-hint">
            尚未拉取 Release 信息（该仓库可能没有发布 Release）。仍可保存，后续会自动同步；也可先点击「拉取信息」。
          </p>
        </UiFormItem>
      </UiForm>
      <template #footer>
        <UiButton @click="dialogVisible = false">取消</UiButton>
        <UiverseCtaButton :loading="saving" @click="handleSave">保存</UiverseCtaButton>
      </template>
    </UiDialog>

    <!-- GitHub 设置 -->
    <UiDialog v-model="settingsVisible" title="GitHub 设置" width="520px">
      <UiForm label-position="top" class="wb-form">
        <UiFormItem label="GitHub Token">
          <UiInput
            v-model="settingsForm.githubToken"
            type="password"
            show-password
            placeholder="留空保持当前配置"
            maxlength="500"
            autocomplete="new-password"
          />
          <p v-if="settings.hasToken" class="form-hint">
            当前已配置（来源：{{ settings.tokenSource === 'env' ? '环境变量 GITHUB_TOKEN' : '后台配置' }}）{{ settings.tokenMask ? ` · ${settings.tokenMask}` : '' }}
          </p>
          <p v-else class="form-hint">
            未配置。匿名调用 GitHub API 限制 60 次/小时，建议填写 Token（公开仓库只读即可）。
          </p>
          <UiButton
            v-if="settings.tokenSource === 'config'"
            size="small"
            text
            type="danger"
            class="clear-token-btn"
            @click="handleClearToken"
          >
            清除后台保存的 Token
          </UiButton>
        </UiFormItem>

        <UiFormItem label="下载方式">
          <UiRadioGroup v-model="settingsForm.downloadMode">
            <UiRadio value="redirect">浏览器直连（推荐，下载更快）</UiRadio>
            <UiRadio value="proxy">服务端代理（兼容性更好，经服务器中转）</UiRadio>
          </UiRadioGroup>
          <p class="form-hint">
            直连模式会跳转到 GitHub 或下方加速前缀，由浏览器直接下载，速度更快；若服务器或访客网络无法直连 GitHub，可切换为服务端代理。
          </p>
        </UiFormItem>

        <UiFormItem label="下载加速前缀（可选）">
          <UiInput
            v-model="settingsForm.downloadPrefix"
            placeholder="如 https://ghproxy.net/ 或 https://mirror/{url}"
            maxlength="500"
          />
          <p class="form-hint">
            服务端下载时把 GitHub 原始链接拼在该前缀后；支持 {url} 占位符。留空则直连 GitHub。
          </p>
        </UiFormItem>
      </UiForm>
      <template #footer>
        <UiButton @click="settingsVisible = false">取消</UiButton>
        <UiverseCtaButton :loading="settingsSaving" @click="handleSaveSettings">保存</UiverseCtaButton>
      </template>
    </UiDialog>
  </div>
</template>

<script setup>
import { computed, onMounted, reactive, ref } from 'vue'
import { UiMessage, UiMessageBox } from '@/components/ui/feedback'
import { Delete, Edit, Search } from '@/components/ui/icons'
import { Download, Package, Plus, RefreshCw, Settings } from 'lucide-vue-next'
import UiverseCtaButton from '@/components/uiverse/UiverseCtaButton.vue'
import { formatDate } from '@/utils/format'
import {
  createWorkbenchProject,
  deleteWorkbenchProject,
  getWorkbenchPage,
  getWorkbenchSettings,
  previewGithubRepo,
  syncWorkbenchProject,
  updateWorkbenchProject,
  updateWorkbenchSettings
} from '@/api/workbench'

const loading = ref(false)
const tableData = ref([])
const total = ref(0)
const stats = reactive({ total: 0, enabled: 0, featured: 0, downloads: 0 })
const query = reactive({ current: 1, size: 10, keyword: '', status: '' })
const syncingId = ref(null)

const dialogVisible = ref(false)
const saving = ref(false)
const previewing = ref(false)
const editingId = ref(null)
const initialAssetMode = ref('all')
const initialRepo = ref('')
const previewedOnce = ref(false)
const previewInfo = ref(null)
const releaseInfo = ref(null)
const checkedAssetIds = ref([])
const form = reactive({
  repo: '',
  name: '',
  category: '',
  tagsText: '',
  description: '',
  branch: 'main',
  sort: 0,
  includeSource: 1,
  featured: 0,
  status: 1,
  assets: []
})

const settingsVisible = ref(false)
const settingsSaving = ref(false)
const settings = reactive({ hasToken: false, tokenSource: 'none', tokenMask: '', downloadPrefix: '', downloadMode: 'redirect' })
const settingsForm = reactive({ githubToken: '', downloadPrefix: '', downloadMode: 'redirect' })

const allAssetsChecked = computed(
  () => form.assets.length > 0 && checkedAssetIds.value.length === form.assets.length
)

function formatBytes(value) {
  const n = Number(value) || 0
  if (n <= 0) return ''
  const units = ['B', 'KB', 'MB', 'GB']
  let size = n
  let idx = 0
  while (size >= 1024 && idx < units.length - 1) {
    size /= 1024
    idx += 1
  }
  return `${idx === 0 ? Math.round(size) : size.toFixed(size >= 10 ? 0 : 1)} ${units[idx]}`
}

function normalizeRepo(input) {
  let s = String(input || '').trim()
  s = s
    .replace(/^https?:\/\/(www\.)?github\.com\//i, '')
    .replace(/^(www\.)?github\.com\//i, '')
  s = s.split(/[?#]/)[0]
  s = s.replace(/\/+$/, '').replace(/\.git$/i, '')
  return s.toLowerCase()
}

function parseTags(text) {
  return Array.from(
    new Set(
      String(text || '')
        .split(/[,，]/)
        .map((item) => item.trim())
        .filter(Boolean)
    )
  ).slice(0, 10)
}

async function load() {
  loading.value = true
  try {
    const status = query.status === '' || query.status === null || query.status === undefined ? undefined : String(query.status)
    const data = await getWorkbenchPage({
      current: query.current,
      size: query.size,
      keyword: query.keyword.trim() || undefined,
      status
    })
    tableData.value = Array.isArray(data?.records) ? data.records : []
    total.value = Number(data?.total) || 0
    const s = data?.stats || {}
    stats.total = Number(s.total) || 0
    stats.enabled = Number(s.enabled) || 0
    stats.featured = Number(s.featured) || 0
    stats.downloads = Number(s.downloads) || 0
  } catch {
    // 请求拦截器已提示
  } finally {
    loading.value = false
  }
}

function handleSearch() {
  query.current = 1
  load()
}

function handleSizeChange(size) {
  query.size = Number(size) || 10
  query.current = 1
  load()
}

function handleCurrentChange(page) {
  query.current = Number(page) || 1
  load()
}

function resetForm() {
  editingId.value = null
  initialAssetMode.value = 'all'
  initialRepo.value = ''
  previewedOnce.value = false
  previewInfo.value = null
  releaseInfo.value = null
  checkedAssetIds.value = []
  Object.assign(form, {
    repo: '',
    name: '',
    category: '',
    tagsText: '',
    description: '',
    branch: 'main',
    sort: 0,
    includeSource: 1,
    featured: 0,
    status: 1,
    assets: []
  })
}

function openCreate() {
  resetForm()
  dialogVisible.value = true
}

function openEdit(row) {
  resetForm()
  editingId.value = row.id
  initialAssetMode.value = row.assetMode === 'selected' ? 'selected' : 'all'
  initialRepo.value = normalizeRepo(row.repo)
  Object.assign(form, {
    repo: row.repo || '',
    name: row.name || '',
    category: row.category || '',
    tagsText: Array.isArray(row.tags) ? row.tags.join('，') : '',
    description: row.description || '',
    branch: row.branch || 'main',
    sort: Number(row.sort) || 0,
    includeSource: row.includeSource === 0 ? 0 : 1,
    featured: row.featured === 1 ? 1 : 0,
    status: row.status === 0 ? 0 : 1,
    assets: Array.isArray(row.assets) ? row.assets.map((asset) => ({ ...asset })) : []
  })
  checkedAssetIds.value = form.assets.map((asset) => asset.id)
  releaseInfo.value = row.releaseTag
    ? {
        tag: row.releaseTag,
        name: row.releaseName || row.releaseTag,
        publishedAt: row.releasePublishedAt,
        url: row.releaseUrl
      }
    : null
  dialogVisible.value = true
}

async function handlePreview() {
  const repo = form.repo.trim()
  if (!repo) {
    UiMessage.warning('请先填写 GitHub 仓库')
    return
  }
  previewing.value = true
  try {
    const preview = await previewGithubRepo(repo)
    previewInfo.value = preview
    previewedOnce.value = true
    if (preview.repo) form.repo = preview.repo
    if (!form.name.trim()) form.name = preview.name || preview.fullName || ''
    if (!form.description.trim() && preview.description) form.description = preview.description
    if (preview.meta?.defaultBranch && (!editingId.value || !form.branch.trim())) {
      form.branch = preview.meta.defaultBranch
    }
    const assets = Array.isArray(preview.release?.assets) ? preview.release.assets : []
    form.assets = assets.map((asset) => ({ ...asset }))
    checkedAssetIds.value = assets.map((asset) => asset.id)
    releaseInfo.value = preview.release
      ? {
          tag: preview.release.tag,
          name: preview.release.name,
          publishedAt: preview.release.publishedAt,
          url: preview.release.url
        }
      : null
    UiMessage.success(
      preview.release ? '已获取仓库与最新 Release 信息' : '已获取仓库信息，该仓库暂无 Release'
    )
  } catch {
    // 请求拦截器已提示
  } finally {
    previewing.value = false
  }
}

function toggleAllAssets() {
  checkedAssetIds.value = allAssetsChecked.value ? [] : form.assets.map((asset) => asset.id)
}

async function handleSave() {
  const repoInput = form.repo.trim()
  if (!repoInput) {
    UiMessage.warning('请填写 GitHub 仓库')
    return
  }
  if (!form.name.trim()) {
    UiMessage.warning('请填写展示名称')
    return
  }
  if (editingId.value && normalizeRepo(repoInput) !== initialRepo.value && !previewedOnce.value) {
    UiMessage.warning('仓库地址已修改，请先点击「拉取 GitHub 信息」')
    return
  }
  if (
    previewedOnce.value &&
    previewInfo.value &&
    normalizeRepo(repoInput) !== normalizeRepo(previewInfo.value.repo || previewInfo.value.fullName || '')
  ) {
    UiMessage.warning('仓库地址已修改，请重新点击「拉取 GitHub 信息」')
    return
  }

  const selectedAssets = form.assets
    .filter((asset) => checkedAssetIds.value.includes(asset.id))
    .map((asset) => ({
      id: asset.id,
      name: asset.name,
      size: Number(asset.size) || 0,
      contentType: asset.contentType || 'application/octet-stream',
      downloadUrl: asset.downloadUrl
    }))

  let assetMode = initialAssetMode.value
  if (previewedOnce.value) {
    if (form.assets.length === 0) assetMode = 'all'
    else assetMode = selectedAssets.length === form.assets.length ? 'all' : 'selected'
  } else if (selectedAssets.length !== form.assets.length) {
    assetMode = 'selected'
  } else if (initialAssetMode.value === 'all') {
    assetMode = 'all'
  } else {
    assetMode = 'selected'
  }

  if (form.includeSource !== 1 && selectedAssets.length === 0) {
    UiMessage.warning('请至少提供源码包，或勾选一个 Release 资产')
    return
  }

  const payload = {
    repo: repoInput,
    name: form.name.trim(),
    description: form.description.trim() || null,
    category: form.category.trim() || null,
    tags: parseTags(form.tagsText),
    branch: form.branch.trim() || 'main',
    includeSource: form.includeSource,
    assetMode,
    assets: selectedAssets,
    featured: form.featured,
    sort: Number(form.sort) || 0,
    status: form.status
  }

  if (!editingId.value) {
    payload.releaseTag = releaseInfo.value?.tag ?? null
    payload.releaseName = releaseInfo.value?.name ?? null
    payload.releasePublishedAt = releaseInfo.value?.publishedAt ?? null
    payload.releaseUrl = releaseInfo.value?.url ?? null
    payload.repoMeta = previewInfo.value?.meta || {}
  } else {
    payload.id = editingId.value
    if (previewedOnce.value) {
      payload.releaseTag = releaseInfo.value?.tag ?? null
      payload.releaseName = releaseInfo.value?.name ?? null
      payload.releasePublishedAt = releaseInfo.value?.publishedAt ?? null
      payload.releaseUrl = releaseInfo.value?.url ?? null
      payload.repoMeta = previewInfo.value?.meta || {}
    }
  }

  saving.value = true
  try {
    if (editingId.value) await updateWorkbenchProject(payload)
    else await createWorkbenchProject(payload)
    UiMessage.success(editingId.value ? '工作台项目已更新' : '工作台项目已创建')
    dialogVisible.value = false
    await load()
  } catch {
    // 请求拦截器已提示
  } finally {
    saving.value = false
  }
}

async function handleSync(row) {
  if (syncingId.value) return
  syncingId.value = row.id
  try {
    await syncWorkbenchProject(row.id)
    UiMessage.success('已同步最新 Release')
    await load()
  } catch {
    // 请求拦截器已提示
  } finally {
    syncingId.value = null
  }
}

function handleDelete(row) {
  UiMessageBox.confirm(`确定删除「${row.name}」吗？前台会立即下线该项目。`, '删除工作台项目', {
    confirmButtonText: '删除',
    cancelButtonText: '取消',
    type: 'warning'
  })
    .then(async () => {
      try {
        await deleteWorkbenchProject(row.id)
        UiMessage.success('工作台项目已删除')
        if (tableData.value.length === 1 && query.current > 1) query.current -= 1
        await load()
      } catch {
        // 请求拦截器已提示
      }
    })
    .catch(() => {})
}

function applySettings(data) {
  settings.hasToken = Boolean(data?.hasToken)
  settings.tokenSource = data?.tokenSource || 'none'
  settings.tokenMask = data?.tokenMask || ''
  settings.downloadPrefix = data?.downloadPrefix || ''
  settings.downloadMode = data?.downloadMode === 'proxy' ? 'proxy' : 'redirect'
}

async function openSettings() {
  settingsForm.githubToken = ''
  settingsForm.downloadPrefix = settings.downloadPrefix || ''
  settingsForm.downloadMode = settings.downloadMode || 'redirect'
  settingsVisible.value = true
  try {
    const data = await getWorkbenchSettings()
    applySettings(data)
    settingsForm.downloadPrefix = settings.downloadPrefix || ''
    settingsForm.downloadMode = settings.downloadMode || 'redirect'
  } catch {
    // 请求拦截器已提示
  }
}

async function handleSaveSettings() {
  const payload = {
    downloadPrefix: settingsForm.downloadPrefix.trim(),
    downloadMode: settingsForm.downloadMode === 'proxy' ? 'proxy' : 'redirect'
  }
  if (settingsForm.githubToken.trim()) payload.githubToken = settingsForm.githubToken.trim()
  settingsSaving.value = true
  try {
    const data = await updateWorkbenchSettings(payload)
    applySettings(data)
    settingsForm.githubToken = ''
    settingsVisible.value = false
    UiMessage.success('设置已保存')
  } catch {
    // 请求拦截器已提示
  } finally {
    settingsSaving.value = false
  }
}

function handleClearToken() {
  UiMessageBox.confirm('确定清除后台保存的 GitHub Token 吗？', '清除 Token', {
    confirmButtonText: '清除',
    cancelButtonText: '取消',
    type: 'warning'
  })
    .then(async () => {
      try {
        const data = await updateWorkbenchSettings({ githubToken: null })
        applySettings(data)
        settingsForm.githubToken = ''
        UiMessage.success('已清除后台保存的 Token')
      } catch {
        // 请求拦截器已提示
      }
    })
    .catch(() => {})
}

onMounted(load)
</script>

<style scoped lang="scss">
.stat-row {
  display: grid;
  grid-template-columns: repeat(4, minmax(0, 1fr));
  gap: 12px;
  margin-bottom: 16px;
}

.stat-item {
  display: flex;
  flex-direction: column;
  gap: 4px;
  padding: 12px 16px;
  background: var(--bg-elevated);
  border: 1px solid var(--border);
  border-radius: 12px;

  span {
    color: var(--text-muted);
    font-size: 12px;
  }

  strong {
    color: var(--text-primary);
    font-family: var(--font-display);
    font-size: 28px;
    font-weight: 600;
    line-height: 1.2;
    font-variant-numeric: tabular-nums;
  }
}

.wb-panel {
  background: var(--bg-elevated);
  border: 1px solid var(--border);
  border-radius: 12px;
  padding: 16px;
}

.wb-toolbar {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 12px;
  flex-wrap: wrap;
  margin-bottom: 16px;
}

.wb-toolbar__left,
.wb-toolbar__right {
  display: flex;
  align-items: center;
  gap: 8px;
  flex-wrap: wrap;
}

.wb-search-input {
  width: 280px;
}

.wb-table {
  width: 100%;
}

.project-cell {
  display: flex;
  align-items: center;
  gap: 12px;
  min-width: 0;
  text-align: left;
}

.project-avatar {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  width: 36px;
  height: 36px;
  flex: none;
  overflow: hidden;
  border: 1px solid var(--border-subtle);
  border-radius: 10px;
  background: var(--surface);
  color: var(--text-secondary);

  img {
    display: block;
    width: 100%;
    height: 100%;
    object-fit: cover;
  }
}

.project-cell__body {
  display: flex;
  flex-direction: column;
  gap: 4px;
  min-width: 0;
}

.project-name {
  overflow: hidden;
  color: var(--text-primary);
  font-size: 14px;
  font-weight: 600;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.project-repo {
  overflow: hidden;
  color: var(--text-muted);
  font-family: var(--font-mono);
  font-size: 12px;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.tag-cell {
  display: flex;
  flex-direction: column;
  gap: 4px;
  align-items: flex-start;
}

.category-text {
  color: var(--text-secondary);
  font-size: 14px;
}

.tag-list {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 4px;
}

.more-tag {
  color: var(--text-muted);
  font-size: 12px;
}

.version-cell {
  display: flex;
  flex-direction: column;
  gap: 4px;
  align-items: flex-start;
}

.version-tag {
  color: var(--text-primary);
  font-family: var(--font-mono);
  font-size: 14px;
  font-weight: 600;
}

.version-date {
  color: var(--text-muted);
  font-size: 12px;
}

.download-count-cell {
  display: flex;
  flex-direction: column;
  gap: 4px;
  color: var(--text-secondary);
  font-size: 14px;
}

.text-muted-small {
  color: var(--text-muted);
  font-size: 12px;
}

.text-secondary {
  color: var(--text-muted);
  font-size: 14px;
}

.num-cell {
  font-family: var(--font-mono);
  font-size: 14px;
  font-variant-numeric: tabular-nums;
  color: var(--text-secondary);
}

.row-actions {
  display: flex;
  align-items: center;
  justify-content: flex-end;
  gap: 4px;
}

.wb-empty {
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 8px;
  padding: 16px 0;

  p {
    margin: 0;
    max-width: 420px;
    color: var(--text-muted);
    font-size: 12px;
    line-height: 1.6;
    text-align: center;
  }
}

.pagination-row {
  display: flex;
  justify-content: flex-end;
  margin-top: 16px;
}

/* ---- 弹窗表单 ---- */
.repo-row {
  display: flex;
  align-items: flex-start;
  gap: 8px;

  .ui-input {
    flex: 1;
    min-width: 0;
  }
}

.form-grid {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: 0 16px;
}

.form-hint {
  margin: 8px 0 0;
  color: var(--text-muted);
  font-size: 12px;
  line-height: 1.6;
}

.form-switches {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 12px 24px;
  margin-bottom: 16px;
}

.switch-line {
  display: inline-flex;
  align-items: center;
  gap: 8px;
  color: var(--text-primary);
  font-size: 14px;
}

.sort-input {
  width: 160px;
}

.release-box {
  border: 1px solid var(--border);
  border-radius: 10px;
  padding: 12px;
  background: var(--bg);
}

.release-head {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 8px;
  margin-bottom: 8px;
}

.release-head__main {
  display: flex;
  align-items: baseline;
  flex-wrap: wrap;
  gap: 8px;

  strong {
    color: var(--text-primary);
    font-family: var(--font-mono);
    font-size: 14px;
  }
}

.release-date {
  color: var(--text-muted);
  font-size: 12px;
}

.asset-list {
  display: flex;
  flex-direction: column;
  gap: 8px;
  max-height: 220px;
  overflow-y: auto;
}

.asset-row {
  display: flex;
  align-items: center;
  gap: 12px;
  min-width: 0;
}

.asset-check {
  flex: 1;
  min-width: 0;
  margin-right: 0;
  height: auto;
}

.asset-name {
  font-family: var(--font-mono);
  font-size: 12px;
  color: var(--text-primary);
  overflow-wrap: anywhere;
}

.asset-size {
  flex: none;
  font-family: var(--font-mono);
  font-size: 12px;
  color: var(--text-muted);
  white-space: nowrap;
}

.clear-token-btn {
  margin-top: 4px;
  padding-left: 0;
}

@media (max-width: 900px) {
  .stat-row {
    grid-template-columns: repeat(2, minmax(0, 1fr));
  }
}

@media (max-width: 640px) {
  .wb-toolbar {
    align-items: stretch;
    flex-direction: column;
  }

  .wb-toolbar__left,
  .wb-toolbar__right {
    width: 100%;
  }

  .wb-search-input {
    width: 100%;
  }

  .form-grid {
    grid-template-columns: 1fr;
  }

  .repo-row {
    flex-direction: column;
    align-items: stretch;
  }

  .wb-panel {
    padding: 12px;
  }
}
</style>
