<template>
  <div class="blog-page">
    <header class="page-head container">
      <h1 class="page-head__title">文章</h1>
      <p class="page-head__desc">按时间排列的技术笔记、故事与随想。</p>
      <p class="page-head__meta">
        <template v-if="state.q">搜索「{{ state.q }}」 · </template>
        共 {{ total }} 篇<span v-if="categoryOptions.length"> · {{ categoryOptions.length }} 个分类</span>
      </p>
    </header>

    <!-- 筛选栏：吸顶 -->
    <div class="filter-bar">
      <div class="container filter-inner">
        <div class="filter-cats" role="group" aria-label="按分类筛选">
          <button
            type="button"
            class="filter-cat"
            :class="{ active: !state.category }"
            :aria-pressed="!state.category"
            @click="setCategory('')"
          >
            全部
          </button>
          <button
            v-for="cat in categoryOptions"
            :key="cat.id"
            type="button"
            class="filter-cat"
            :class="{ active: state.category === String(cat.id) }"
            :aria-pressed="state.category === String(cat.id)"
            @click="setCategory(String(cat.id))"
          >
            {{ cat.name }}
          </button>
        </div>

        <div class="filter-right">
          <form class="filter-search" role="search" @submit.prevent="setKeyword(searchInput)">
            <input
              v-model="searchInput"
              class="filter-search__input"
              type="search"
              placeholder="搜索标题或正文"
              aria-label="搜索文章"
            />
            <button type="submit" class="filter-search__btn">搜索</button>
          </form>

          <label v-if="tagOptions.length" class="filter-tag">
            <span class="filter-tag__label">标签</span>
            <select :value="state.tag" class="filter-select" @change="setTag($event.target.value)">
              <option value="">全部标签</option>
              <option v-for="t in tagOptions" :key="t.id" :value="String(t.id)">{{ t.name }}</option>
            </select>
          </label>
        </div>
      </div>
    </div>

    <div class="container">
      <!-- 加载骨架 -->
      <div v-if="loading" class="essay-skeleton" aria-busy="true" aria-label="正在加载文章">
        <div class="skeleton sk-feature"></div>
        <div v-for="n in 4" :key="n" class="sk-row">
          <div class="skeleton sk-date"></div>
          <div class="sk-main">
            <div class="skeleton sk-title"></div>
            <div class="skeleton sk-summary"></div>
          </div>
        </div>
      </div>

      <!-- 加载失败 -->
      <div v-else-if="error" class="blog-state">
        <p class="blog-state__title">文章列表没有加载出来。</p>
        <p class="blog-state__desc">{{ error }}</p>
        <button type="button" class="btn btn--line btn--sm" @click="load">重新加载</button>
      </div>

      <!-- 空状态 -->
      <div v-else-if="!tableData.length" class="blog-state">
        <p class="blog-state__title">
          {{ state.q ? `没有找到与「${state.q}」相关的文章。` : '没有找到符合条件的文章。' }}
        </p>
        <button v-if="hasFilter" type="button" class="btn btn--line btn--sm" @click="clearFilters">清除筛选</button>
        <p v-else class="blog-state__desc">这里还没有文章。</p>
      </div>

      <template v-else>
        <!-- 首篇：重点推荐 -->
        <article v-if="featured" class="feature">
          <router-link :to="articleLink(featured)" class="feature__media" :aria-label="featured.title">
            <img
              v-if="featured.coverImage && !failedCovers[featured.id]"
              :src="featured.coverImage"
              :alt="featured.title"
              loading="eager"
              decoding="async"
              fetchpriority="high"
              @error="markCoverFailed(featured.id)"
            />
            <span v-else class="feature__fallback">{{ featured.title?.slice(0, 1) || '文' }}</span>
          </router-link>
          <div class="feature__body">
            <p class="feature__meta">
              <time>{{ formatDateCN(featured.createTime) }}</time>
              <span v-if="categoryOf(featured)" class="feature__cat">{{ categoryOf(featured) }}</span>
            </p>
            <h2 class="feature__title">
              <router-link :to="articleLink(featured)">{{ featured.title }}</router-link>
            </h2>
            <p v-if="summaryOf(featured, 120)" class="feature__summary">{{ summaryOf(featured, 120) }}</p>
            <div class="feature__foot">
              <span class="feature__author">{{ featured.authorName || '佚名' }}</span>
              <span class="feature__dot" aria-hidden="true"></span>
              <span>{{ featured.views || 0 }} 次阅读</span>
            </div>
          </div>
        </article>

        <!-- 其余：目录列表 -->
        <ol v-if="rest.length" class="essay-list">
          <li v-for="item in rest" :key="item.id" class="essay-row">
            <router-link :to="articleLink(item)" class="essay-row__link">
              <time class="essay-row__date">{{ formatDateDot(item.createTime) }}</time>
              <div class="essay-row__main">
                <h3 class="essay-row__title">{{ item.title }}</h3>
                <p v-if="summaryOf(item, 84)" class="essay-row__summary">{{ summaryOf(item, 84) }}</p>
                <p class="essay-row__meta">
                  <span>{{ item.authorName || '佚名' }}</span>
                  <span v-if="categoryOf(item)"> · {{ categoryOf(item) }}</span>
                  <span> · {{ item.views || 0 }} 次阅读</span>
                </p>
              </div>
              <div v-if="item.coverImage && !failedCovers[item.id]" class="essay-row__thumb">
                <img :src="item.coverImage" :alt="item.title" loading="lazy" @error="markCoverFailed(item.id)" />
              </div>
            </router-link>
          </li>
        </ol>

        <!-- 分页 -->
        <nav v-if="totalPages > 1" class="pager" aria-label="文章分页">
          <button
            type="button"
            class="pager__btn"
            :disabled="state.page <= 1"
            @click="setPage(state.page - 1)"
          >
            <ArrowLeft :size="15" /> 上一页
          </button>
          <div class="pager__pages">
            <template v-for="(p, i) in pageItems" :key="i">
              <span v-if="p === null" class="pager__gap" aria-hidden="true">…</span>
              <button
                v-else
                type="button"
                class="pager__num"
                :class="{ active: p === state.page }"
                :aria-current="p === state.page ? 'page' : undefined"
                @click="setPage(p)"
              >
                {{ p }}
              </button>
            </template>
          </div>
          <button
            type="button"
            class="pager__btn"
            :disabled="state.page >= totalPages"
            @click="setPage(state.page + 1)"
          >
            下一页 <ArrowRight :size="15" />
          </button>
        </nav>
      </template>
    </div>
  </div>
</template>

<script setup>
import { computed, onMounted, reactive, ref, watch } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { storeToRefs } from 'pinia'
import { ArrowLeft, ArrowRight } from 'lucide-vue-next'
import { useArticleStore } from '@/stores/article'
import { cleanSummary, formatDateCN, formatDateDot } from '@/utils/format'

const PAGE_SIZE = 8

const route = useRoute()
const router = useRouter()
const articleStore = useArticleStore()

const { publicArticles: tableData, publicPagination } = storeToRefs(articleStore)
const categoryOptions = computed(() => articleStore.publicCategories)
const tagOptions = computed(() => articleStore.publicTags)
const total = computed(() => publicPagination.value.total || 0)
const totalPages = computed(() => Math.max(1, publicPagination.value.pages || 1))

const loading = ref(true)
const error = ref('')
const failedCovers = reactive({})

const state = reactive({ page: 1, category: '', tag: '', q: '' })
const searchInput = ref('')

const hasFilter = computed(() => !!(state.category || state.tag || state.q))
const featured = computed(() => tableData.value[0] || null)
const rest = computed(() => tableData.value.slice(1))

const articleLink = (item) => ({ name: 'ArticleBrowse', params: { id: item.id } })
const categoryOf = (item) => item.categories?.[0]?.name || ''
const summaryOf = (item, max) => cleanSummary(item.summary, item.title, max)

function markCoverFailed(id) {
  failedCovers[id] = true
}

const pageItems = computed(() => {
  const pages = totalPages.value
  const cur = state.page
  if (pages <= 7) return Array.from({ length: pages }, (_, i) => i + 1)
  const set = new Set([1, pages, cur - 1, cur, cur + 1].filter((n) => n >= 1 && n <= pages))
  const sorted = [...set].sort((a, b) => a - b)
  const out = []
  sorted.forEach((n, i) => {
    if (i > 0 && n - sorted[i - 1] > 1) out.push(null)
    out.push(n)
  })
  return out
})

function readQuery() {
  const q = route.query
  state.page = Math.max(1, Number.parseInt(q.page, 10) || 1)
  state.category = q.category ? String(q.category) : ''
  state.tag = q.tag ? String(q.tag) : ''
  state.q = q.q ? String(q.q) : ''
  searchInput.value = state.q
}

async function load() {
  loading.value = true
  error.value = ''
  try {
    const res = await articleStore.fetchPublicArticles({
      current: state.page,
      size: PAGE_SIZE,
      status: 1,
      categoryId: state.category || undefined,
      tagId: state.tag || undefined,
      keyword: state.q || undefined
    })
    // URL 里的页码超出范围时回到最后一页
    const pages = res?.pages || 1
    if (res?.total > 0 && state.page > pages) {
      setPage(pages, true)
      return
    }
    if ((res?.total || 0) === 0 && state.page > 1) {
      setPage(1, true)
    }
  } catch (e) {
    error.value = e?.message || '请稍后再试'
    articleStore.publicArticles = []
  } finally {
    loading.value = false
  }
}

function pushQuery(patch) {
  const next = { ...route.query, ...patch }
  Object.keys(next).forEach((k) => {
    if (next[k] === '' || next[k] === null || next[k] === undefined) delete next[k]
  })
  router.replace({ query: next })
}

function setCategory(id) {
  if (state.category === id) return
  pushQuery({ category: id, page: '' })
}

function setTag(id) {
  pushQuery({ tag: id, page: '' })
}

function setKeyword(value) {
  const q = String(value || '').trim()
  if (q === state.q) return
  pushQuery({ q, page: '' })
}

function setPage(page, replace = false) {
  if (page < 1 || page > totalPages.value) return
  const query = { ...route.query, page: page > 1 ? String(page) : '' }
  if (query.page === '') delete query.page
  if (replace) {
    // 修正页码时直接同步 state，避免依赖路由回放
    state.page = page
    router.replace({ query })
  } else {
    router.replace({ query })
  }
}

function clearFilters() {
  searchInput.value = ''
  router.replace({ query: {} })
}

watch(
  () => route.query,
  () => {
    readQuery()
    load()
  },
  { immediate: true }
)

onMounted(() => {
  if (!categoryOptions.value.length || !tagOptions.value.length) {
    articleStore.initPublicMeta().catch(() => {})
  }
})
</script>

<style scoped lang="scss">
.blog-page {
  padding-bottom: 24px;
}

/* ---- 筛选栏 ---- */
.filter-bar {
  position: sticky;
  top: var(--header-height);
  z-index: 30;
  background: rgba(246, 242, 233, 0.92);
  backdrop-filter: blur(12px);
  -webkit-backdrop-filter: blur(12px);
  border-top: 1px solid var(--border-subtle);
  border-bottom: 1px solid var(--border);
}

.filter-inner {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 24px;
  min-height: 56px;
  padding-top: 8px;
  padding-bottom: 8px;
}

.filter-cats {
  display: flex;
  align-items: center;
  gap: 24px;
  flex-wrap: wrap;
}

.filter-cat {
  position: relative;
  padding: 8px 0;
  background: none;
  border: none;
  font-family: var(--font-ui);
  font-size: 14px;
  font-weight: 500;
  color: var(--text-secondary);
  cursor: pointer;
  transition: color 0.2s;
}

.filter-cat:hover {
  color: var(--text-primary);
}

.filter-cat.active {
  color: var(--text-primary);
  font-weight: 600;
}

.filter-cat.active::after {
  content: '';
  position: absolute;
  left: 0;
  right: 0;
  bottom: 2px;
  height: 2px;
  background: var(--accent);
}

.filter-right {
  display: flex;
  align-items: center;
  gap: 18px;
  flex-shrink: 0;
}

.filter-search {
  display: flex;
  align-items: center;
  border: 1px solid var(--border);
  border-radius: 2px;
  background: var(--bg-elevated);
  overflow: hidden;
  transition: border-color 0.2s;
}

.filter-search:focus-within {
  border-color: var(--accent);
}

.filter-search__input {
  width: 168px;
  height: 32px;
  padding: 0 10px;
  font-family: var(--font-ui);
  font-size: 13px;
  color: var(--text-primary);
  background: transparent;
  border: none;
  outline: none;
}

.filter-search__input::placeholder {
  color: var(--text-muted);
}

.filter-search__input::-webkit-search-cancel-button {
  display: none;
}

.filter-search__btn {
  height: 32px;
  padding: 0 12px;
  font-family: var(--font-ui);
  font-size: 12px;
  font-weight: 600;
  color: var(--text-secondary);
  background: var(--surface);
  border: none;
  border-left: 1px solid var(--border);
  cursor: pointer;
  transition: color 0.2s, background 0.2s;
}

.filter-search__btn:hover {
  color: var(--accent-strong);
  background: var(--accent-soft);
}

.filter-tag {
  display: inline-flex;
  align-items: center;
  gap: 8px;
  font-family: var(--font-ui);
  font-size: 13px;
  color: var(--text-muted);
  flex-shrink: 0;
}

.filter-select {
  appearance: none;
  -webkit-appearance: none;
  padding: 6px 28px 6px 12px;
  font-size: 13px;
  color: var(--text-primary);
  background-color: transparent;
  background-image: url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' width='12' height='12' viewBox='0 0 24 24' fill='none' stroke='%235e594f' stroke-width='2' stroke-linecap='round' stroke-linejoin='round'%3E%3Cpath d='m6 9 6 6 6-6'/%3E%3C/svg%3E");
  background-repeat: no-repeat;
  background-position: right 9px center;
  border: 1px solid var(--border);
  border-radius: 2px;
  cursor: pointer;
  transition: border-color 0.2s;
}

.filter-select:hover,
.filter-select:focus {
  border-color: var(--text-secondary);
}

/* ---- 推荐首篇 ---- */
.feature {
  display: grid;
  grid-template-columns: minmax(0, 1.1fr) minmax(0, 0.9fr);
  gap: 44px;
  align-items: center;
  padding: 40px 0 44px;
}

.feature__media {
  position: relative;
  display: block;
  aspect-ratio: 16 / 10;
  overflow: hidden;
  border-radius: 4px;
  border: 1px solid var(--border);
  background: var(--surface);
}

.feature__media img {
  width: 100%;
  height: 100%;
  object-fit: cover;
  display: block;
  transition: transform 0.8s var(--ease-out);
}

.feature:hover .feature__media img {
  transform: scale(1.035);
}

.feature__fallback {
  position: absolute;
  inset: 0;
  display: flex;
  align-items: center;
  justify-content: center;
  font-family: var(--font-display);
  font-size: 4.5rem;
  color: var(--accent-strong);
  background: linear-gradient(140deg, var(--accent-soft), var(--surface));
}

.feature__body {
  display: flex;
  flex-direction: column;
  gap: 14px;
  min-width: 0;
}

.feature__meta {
  display: flex;
  align-items: center;
  gap: 12px;
  margin: 0;
  font-family: var(--font-mono);
  font-size: 12px;
  color: var(--text-muted);
}

.feature__cat {
  font-family: var(--font-ui);
  font-size: 12px;
  color: var(--accent-strong);
  padding-left: 12px;
  border-left: 1px solid var(--border);
}

.feature__title {
  margin: 0;
  font-family: var(--font-display);
  font-size: clamp(1.7rem, 3vw, 2.5rem);
  font-weight: 500;
  line-height: 1.25;
  letter-spacing: -0.025em;
}

.feature__title a {
  transition: color 0.2s;
}

.feature__title a:hover {
  color: var(--accent-strong);
}

.feature__summary {
  margin: 0;
  font-family: var(--font-body);
  font-size: 1rem;
  line-height: 1.85;
  color: var(--text-secondary);
}

.feature__foot {
  display: flex;
  align-items: center;
  gap: 8px;
  margin-top: 4px;
  font-family: var(--font-mono);
  font-size: 12px;
  color: var(--text-muted);
}

.feature__dot {
  width: 3px;
  height: 3px;
  border-radius: 50%;
  background: var(--border);
}

/* ---- 文章目录列表 ---- */
.essay-list {
  list-style: none;
  margin: 0;
  padding: 0;
}

.essay-row {
  border-top: 1px solid var(--border);
}

.essay-row:last-child {
  border-bottom: 1px solid var(--border);
}

.essay-row__link {
  display: grid;
  grid-template-columns: 104px minmax(0, 1fr) auto;
  gap: 24px;
  align-items: center;
  padding: 24px 12px;
  margin: 0 -12px;
  border-radius: 4px;
  transition: background 0.25s;
}

.essay-row__link:hover {
  background: rgba(255, 253, 248, 0.75);
}

.essay-row__date {
  font-family: var(--font-mono);
  font-size: 12px;
  color: var(--text-muted);
  align-self: start;
  padding-top: 6px;
}

.essay-row__title {
  margin: 0 0 6px;
  font-family: var(--font-display);
  font-size: 1.42rem;
  font-weight: 500;
  line-height: 1.35;
  letter-spacing: -0.015em;
  color: var(--text-primary);
  transition: color 0.2s;
}

.essay-row__link:hover .essay-row__title {
  color: var(--accent-strong);
}

.essay-row__summary {
  margin: 0 0 8px;
  font-family: var(--font-body);
  font-size: 0.92rem;
  line-height: 1.7;
  color: var(--text-secondary);
  display: -webkit-box;
  -webkit-line-clamp: 2;
  -webkit-box-orient: vertical;
  overflow: hidden;
}

.essay-row__meta {
  margin: 0;
  font-family: var(--font-mono);
  font-size: 11px;
  color: var(--text-muted);
}

.essay-row__thumb {
  width: 128px;
  aspect-ratio: 3 / 2;
  overflow: hidden;
  border-radius: 3px;
  border: 1px solid var(--border);
  background: var(--surface);
}

.essay-row__thumb img {
  width: 100%;
  height: 100%;
  object-fit: cover;
  display: block;
}

/* ---- 状态 ---- */
.blog-state {
  display: flex;
  flex-direction: column;
  align-items: flex-start;
  gap: 12px;
  padding: 72px 0;
}

.blog-state__title {
  margin: 0;
  font-family: var(--font-display);
  font-size: 1.6rem;
  color: var(--text-primary);
}

.blog-state__desc {
  margin: 0;
  font-family: var(--font-body);
  color: var(--text-secondary);
}

/* ---- 骨架 ---- */
.essay-skeleton {
  padding-top: 40px;
}

.sk-feature {
  aspect-ratio: 16 / 6;
  width: 100%;
  margin-bottom: 32px;
  border-radius: 4px;
}

.sk-row {
  display: grid;
  grid-template-columns: 104px 1fr;
  gap: 24px;
  padding: 24px 0;
  border-top: 1px solid var(--border-subtle);
}

.sk-date {
  height: 12px;
  width: 72px;
}

.sk-title {
  height: 22px;
  width: 52%;
  margin-bottom: 10px;
}

.sk-summary {
  height: 14px;
  width: 82%;
}

/* ---- 分页 ---- */
.pager {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 16px;
  margin-top: 44px;
  padding-top: 24px;
  border-top: 1px solid var(--border);
}

.pager__btn {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  padding: 8px 0;
  background: none;
  border: none;
  font-family: var(--font-ui);
  font-size: 13px;
  font-weight: 500;
  color: var(--text-secondary);
  cursor: pointer;
  transition: color 0.2s;
}

.pager__btn:hover:not(:disabled) {
  color: var(--accent-strong);
}

.pager__btn:disabled {
  opacity: 0.35;
  cursor: not-allowed;
}

.pager__pages {
  display: flex;
  align-items: center;
  gap: 4px;
}

.pager__num {
  min-width: 34px;
  height: 34px;
  padding: 0 6px;
  background: none;
  border: 1px solid transparent;
  border-radius: 2px;
  font-family: var(--font-mono);
  font-size: 13px;
  color: var(--text-secondary);
  cursor: pointer;
  transition: color 0.2s, border-color 0.2s, background 0.2s;
}

.pager__num:hover {
  color: var(--text-primary);
  border-color: var(--border);
}

.pager__num.active {
  color: #fbf8f1;
  background: var(--ink);
  border-color: var(--ink);
}

.pager__gap {
  padding: 0 4px;
  color: var(--text-muted);
}

@media (max-width: 900px) {
  .feature {
    grid-template-columns: 1fr;
    gap: 24px;
    padding: 28px 0 32px;
  }

  .feature__media {
    max-width: 640px;
  }

  .essay-row__link {
    grid-template-columns: 92px minmax(0, 1fr) auto;
    gap: 16px;
  }

  .essay-row__thumb {
    width: 96px;
  }
}

@media (max-width: 640px) {
  .filter-bar {
    top: 60px;
  }

  .filter-inner {
    flex-direction: column;
    align-items: flex-start;
    gap: 4px;
    padding-top: 6px;
    padding-bottom: 10px;
  }

  .filter-cats {
    gap: 18px;
  }

  .filter-right {
    width: 100%;
    flex-wrap: wrap;
    gap: 10px;
  }

  .filter-search {
    flex: 1 1 180px;
  }

  .filter-search__input {
    width: 100%;
  }

  .essay-row__link {
    grid-template-columns: 1fr;
    gap: 6px;
    padding: 18px 8px;
    margin: 0 -8px;
  }

  .essay-row__date {
    padding-top: 0;
  }

  .essay-row__thumb {
    display: none;
  }

  .essay-row__summary {
    -webkit-line-clamp: 2;
  }

  .feature__summary {
    font-size: 0.94rem;
    display: -webkit-box;
    -webkit-line-clamp: 4;
    -webkit-box-orient: vertical;
    overflow: hidden;
  }

  .pager {
    justify-content: center;
  }

  .pager__pages {
    display: none;
  }

  .pager__btn {
    padding: 10px 14px;
    border: 1px solid var(--border);
    border-radius: 2px;
  }
}
</style>
