<template>
  <div class="article-view">
    <!-- 顶部阅读进度条 -->
    <div class="read-progress" aria-hidden="true">
      <div class="read-progress-bar" :style="{ transform: `scaleX(${progress})` }"></div>
    </div>

    <!-- 加载骨架 -->
    <div v-if="loading" class="article-loading container" aria-busy="true" aria-label="正在加载文章">
      <div class="skeleton sk-chip"></div>
      <div class="skeleton sk-title"></div>
      <div class="skeleton sk-title sk-title--short"></div>
      <div class="skeleton sk-meta"></div>
      <div class="skeleton sk-cover"></div>
      <div class="sk-paper">
        <div v-for="n in 6" :key="n" class="skeleton sk-line" :style="{ width: n % 3 === 0 ? '68%' : '100%' }"></div>
      </div>
    </div>

    <template v-else-if="currentArticle">
      <!-- Hero -->
      <header class="article-hero">
        <div class="container">
          <router-link to="/blog" class="back-link">
            <ArrowLeft :size="14" />
            全部文章
          </router-link>

          <div class="hero-inner">
            <div v-if="categoryNames.length || tagNames.length" class="hero-chips">
              <span v-for="c in categoryNames" :key="`c-${c}`" class="category-chip">{{ c }}</span>
              <span v-for="t in tagNames" :key="`t-${t}`" class="tag-chip">#{{ t }}</span>
            </div>

            <ArticleHeader :article="currentArticle" />
          </div>

          <div v-if="currentArticle.coverImage" class="hero-cover">
            <img :src="currentArticle.coverImage" :alt="currentArticle.title" loading="eager" />
          </div>
        </div>
      </header>

      <!-- 正文 -->
      <div class="container">
        <div class="article-body" :class="{ 'no-toc': !hasToc }">
          <main ref="mainRef" class="article-main">
            <!-- 移动端 / 窄屏目录 -->
            <details v-if="tocHeadings.length" class="mobile-toc">
              <summary class="mobile-toc__summary">目录</summary>
              <ol class="mobile-toc__list">
                <li v-for="h in tocHeadings" :key="h.id" :class="`level-${h.level}`">
                  <a :href="`#${h.id}`" @click.prevent="scrollToHeading(h.id, $event)">{{ h.text }}</a>
                </li>
              </ol>
            </details>

            <div class="paper">
              <ArticleContent :content="renderedContent" />

              <div class="article-end">
                <span class="end-line"></span>
                <span class="end-mark">完</span>
                <span class="end-line"></span>
              </div>
            </div>

            <CommentSection v-if="allowComment" :article-id="currentArticle.id" />
          </main>

          <aside v-if="hasToc" class="article-toc">
            <div class="toc-sticky">
              <TableOfContents :content="renderedContent" />
            </div>
          </aside>
        </div>
      </div>
    </template>

    <!-- 空状态 -->
    <div v-else class="article-empty container">
      <FileQuestion :size="40" :stroke-width="1.2" />
      <p class="empty-title">文章不存在</p>
      <p class="empty-sub">它可能已被删除或移动到了别处。</p>
      <div class="empty-actions">
        <button v-if="loadError" type="button" class="btn btn--line btn--sm" @click="loadArticle">重新加载</button>
        <router-link to="/blog" class="btn btn--ink btn--sm">返回文章列表</router-link>
      </div>
    </div>

    <!-- 回到顶部 -->
    <Transition name="pop">
      <button v-show="showTop" type="button" class="to-top" aria-label="回到顶部" @click="scrollToTop">
        <ArrowUp :size="18" />
      </button>
    </Transition>
  </div>
</template>

<script setup>
import { ref, computed, onMounted, onUnmounted, nextTick, watch } from 'vue'
import { useRoute } from 'vue-router'
import { storeToRefs } from 'pinia'
import { ArrowLeft, ArrowUp, FileQuestion } from 'lucide-vue-next'
import { useArticleStore } from '@/stores/article'
import { useConfigStore } from '@/stores/config'
import { renderArticleContent } from '@/utils/markdown'

import ArticleHeader from '@/components/article/ArticleHeader.vue'
import ArticleContent from '@/components/article/ArticleContent.vue'
import TableOfContents from '@/components/article/TableOfContents.vue'
import CommentSection from '@/components/comment/CommentSection.vue'

const route = useRoute()
const articleStore = useArticleStore()
const configStore = useConfigStore()
const { currentArticle } = storeToRefs(articleStore)

const loading = ref(true)
const loadError = ref(false)
const mainRef = ref(null)
const progress = ref(0)
const showTop = ref(false)
let revealObserver = null

const siteName = computed(() => configStore.configData?.blogname || '蒜泡水')

const categoryNames = computed(() =>
  (currentArticle.value?.categories || []).map((c) => c?.name).filter(Boolean)
)
const tagNames = computed(() =>
  (currentArticle.value?.tags || []).map((t) => t?.name).filter(Boolean)
)

const allowComment = computed(() => Number(currentArticle.value?.allowComment ?? 0) === 1)

// 后端返回的可能是压平/转义过的 markdown，统一还原成 HTML；
// 正文开头的一级标题与页面标题重复，直接去掉
const renderedContent = computed(() => {
  const html = renderArticleContent(currentArticle.value?.content || '')
  return html.replace(/^\s*<h1[\s\S]*?<\/h1>\s*/, '')
})

// 目录只解析 h1~h3；没有标题时折叠侧栏，正文单列居中
const hasToc = computed(() => /<h[1-3][\s>]/.test(renderedContent.value))

// 窄屏折叠目录（与正文里的 heading id 一一对应）
const tocHeadings = computed(() => {
  if (!hasToc.value || typeof DOMParser === 'undefined') return []
  const doc = new DOMParser().parseFromString(renderedContent.value, 'text/html')
  const all = [...doc.querySelectorAll('h1,h2,h3')].map((el, i) => ({
    id: el.id || `heading-${i}`,
    text: el.textContent.trim(),
    level: +el.tagName[1]
  }))
  // 标题特别多时（长技术文档）只保留一二级，避免折叠目录变成一面墙
  return all.length > 24 ? all.filter((h) => h.level <= 2) : all
})

function scrollToHeading(id, event) {
  const el = document.getElementById(id)
  if (el) {
    const top = el.getBoundingClientRect().top + window.scrollY - 84
    window.scrollTo({ top, behavior: 'smooth' })
  }
  const details = event?.currentTarget?.closest?.('details')
  if (details) details.open = false
}

const prefersReducedMotion = () =>
  window.matchMedia?.('(prefers-reduced-motion: reduce)').matches ?? false

async function loadArticle() {
  loading.value = true
  loadError.value = false
  try {
    await articleStore.fetchPublicArticleDetail(route.params.id)
  } catch (e) {
    loadError.value = true
    articleStore.clearCurrentArticle()
  } finally {
    loading.value = false
  }
  await nextTick()
  onScroll()
  requestAnimationFrame(() => {
    if (prefersReducedMotion()) return
    setupReveal()
  })
}

onMounted(async () => {
  window.addEventListener('scroll', onScroll, { passive: true })
  await loadArticle()
})

onUnmounted(() => {
  articleStore.clearCurrentArticle()
  window.removeEventListener('scroll', onScroll)
  revealObserver?.disconnect()
})

watch(currentArticle, (a) => {
  if (a?.title) document.title = `${a.title} · ${siteName.value}`
})

function scrollToTop() {
  window.scrollTo({ top: 0, behavior: 'smooth' })
}

function onScroll() {
  const s = window.scrollY
  const max = document.documentElement.scrollHeight - window.innerHeight
  progress.value = max > 0 ? Math.min(1, Math.max(0, s / max)) : 0
  showTop.value = s > 600
}

// 正文滚动显现：逐段淡入上移
function setupReveal() {
  const root = mainRef.value
  if (!root) return

  const prose = root.querySelector('.prose')
  const targets = root.querySelectorAll('.prose > *, .article-end')
  if (!prose || !targets.length || !('IntersectionObserver' in window)) return

  // 先加类再观察，避免 JS 异常时正文被隐藏
  root.classList.add('reveal-on')
  prose.classList.add('reveal-ready')

  revealObserver = new IntersectionObserver(
    (entries) => {
      entries.forEach((e) => {
        if (e.isIntersecting) {
          e.target.classList.add('is-revealed')
          revealObserver.unobserve(e.target)
        }
      })
    },
    { threshold: 0, rootMargin: '0px 0px -6% 0px' }
  )
  targets.forEach((el) => revealObserver.observe(el))
}
</script>

<style lang="scss" scoped>
.article-view {
  min-height: 70vh;
  position: relative;
}

/* ============ 阅读进度条 ============ */
.read-progress {
  position: fixed;
  top: 0;
  left: 0;
  right: 0;
  height: 2px;
  z-index: 90;
  pointer-events: none;
}

.read-progress-bar {
  height: 100%;
  transform-origin: left center;
  background: linear-gradient(90deg, var(--accent-medium), var(--accent));
}

/* ============ 加载骨架 ============ */
.article-loading {
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 16px;
  padding-top: 64px;
  padding-bottom: 80px;
}

.sk-chip {
  width: 72px;
  height: 20px;
}

.sk-title {
  width: min(680px, 86%);
  height: 40px;
}

.sk-title--short {
  width: min(460px, 62%);
}

.sk-meta {
  width: 260px;
  height: 16px;
  margin-top: 6px;
}

.sk-cover {
  width: min(940px, 100%);
  aspect-ratio: 16 / 9;
  margin-top: 24px;
  border-radius: 4px;
}

.sk-paper {
  width: min(720px, 100%);
  display: flex;
  flex-direction: column;
  gap: 16px;
  margin-top: 28px;
  padding: 44px 48px;
  background: var(--bg-elevated);
  border: 1px solid var(--border);
  border-radius: 6px;
}

.sk-line {
  height: 16px;
}

/* ============ Hero ============ */
.article-hero {
  padding: 32px 0 48px;
}

.back-link {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  font-family: var(--font-ui);
  font-size: 13px;
  font-weight: 500;
  letter-spacing: 0.03em;
  color: var(--text-secondary);
  transition: color 0.2s;
}

.back-link:hover {
  color: var(--accent-strong);
}

.hero-inner {
  max-width: 780px;
  margin: 24px auto 0;
  display: flex;
  flex-direction: column;
  align-items: center;
  text-align: center;
  animation: rise-in 0.7s var(--ease-out) both;
}

/* 中文按字断行、英文单词整体不拆；超长单词兜底换行 */
.article-hero :deep(.header-title) {
  word-break: normal;
  overflow-wrap: break-word;
}

.hero-chips {
  display: flex;
  flex-wrap: wrap;
  justify-content: center;
  gap: 8px;
  margin-bottom: 22px;
}

.category-chip {
  font-family: var(--font-ui);
  font-size: 12px;
  font-weight: 600;
  letter-spacing: 0.04em;
  color: var(--accent-strong);
  background: var(--accent-soft);
  border: 1px solid var(--accent-medium);
  padding: 3px 12px;
  border-radius: 2px;
}

.tag-chip {
  font-family: var(--font-ui);
  font-size: 12px;
  letter-spacing: 0.02em;
  color: var(--text-secondary);
  border: 1px solid var(--border);
  padding: 3px 10px;
  border-radius: 2px;
}

.hero-cover {
  max-width: 960px;
  margin: 44px auto 0;
  aspect-ratio: 16 / 9;
  border-radius: 4px;
  overflow: hidden;
  border: 1px solid var(--border);
  background: var(--surface);
  box-shadow: var(--shadow-soft);
}

.hero-cover img {
  width: 100%;
  height: 100%;
  object-fit: cover;
  display: block;
}

/* ============ 正文布局 ============ */
.article-body {
  display: grid;
  grid-template-columns: minmax(0, 720px) 208px;
  gap: 64px;
  justify-content: center;
  align-items: start;
  padding: 8px 0 96px;
}

.article-main {
  min-width: 0;
}

/* 无目录：折叠侧栏，正文列居中 */
.article-body.no-toc {
  grid-template-columns: minmax(0, 720px);
  gap: 0;
}

/* 窄屏折叠目录 */
.mobile-toc {
  display: none;
  margin-bottom: 18px;
  border: 1px solid var(--border);
  border-radius: 6px;
  background: var(--bg-elevated);
}

.mobile-toc__summary {
  padding: 12px 16px;
  font-family: var(--font-ui);
  font-size: 13px;
  font-weight: 600;
  letter-spacing: 0.06em;
  color: var(--text-secondary);
  cursor: pointer;
  list-style: none;
  display: flex;
  align-items: center;
  justify-content: space-between;
}

.mobile-toc__summary::-webkit-details-marker {
  display: none;
}

.mobile-toc__summary::after {
  content: '+';
  font-weight: 400;
  font-size: 16px;
  color: var(--text-muted);
}

.mobile-toc[open] .mobile-toc__summary::after {
  content: '−';
}

.mobile-toc__list {
  list-style: none;
  margin: 0;
  padding: 0 16px 14px;
  border-top: 1px solid var(--border-subtle);
  max-height: 46vh;
  overflow-y: auto;
}

.mobile-toc__list li a {
  display: block;
  padding: 7px 0;
  font-family: var(--font-ui);
  font-size: 13px;
  line-height: 1.5;
  color: var(--text-secondary);
}

.mobile-toc__list li a:hover {
  color: var(--accent-strong);
}

.mobile-toc__list .level-2 a {
  padding-left: 14px;
}

.mobile-toc__list .level-3 a {
  padding-left: 28px;
  font-size: 12px;
}

/* 纸张卡片 */
.paper {
  position: relative;
  background: var(--bg-elevated);
  border: 1px solid var(--border);
  border-radius: 6px;
  padding: 48px 52px 40px;
  overflow: hidden;
  box-shadow: var(--shadow-soft);
}

/* 顶部金色发丝线 */
.paper::before {
  content: '';
  position: absolute;
  top: 0;
  left: 0;
  right: 0;
  height: 2px;
  background: linear-gradient(90deg, transparent, #d9b45e 30%, #d9b45e 70%, transparent);
  opacity: 0.6;
}

/* 文末标记 */
.article-end {
  display: flex;
  align-items: center;
  gap: 16px;
  margin-top: 56px;
}

.end-line {
  flex: 1;
  height: 1px;
  background: linear-gradient(90deg, transparent, var(--border));
}

.end-line:last-child {
  background: linear-gradient(90deg, var(--border), transparent);
}

.end-mark {
  font-family: var(--font-body);
  font-size: 13px;
  letter-spacing: 0.3em;
  text-indent: 0.3em;
  color: var(--text-muted);
  white-space: nowrap;
  user-select: none;
}

/* 目录 */
.article-toc {
  position: relative;
  align-self: stretch;
}

.toc-sticky {
  position: sticky;
  top: calc(var(--header-height) + 28px);
}

.article-toc :deep(.toc-list) {
  list-style: none;
  margin: 0;
  padding: 0;
}

/* ============ 正文滚动显现 ============ */
.article-main.reveal-on {
  :deep(.prose.reveal-ready > *),
  .article-end {
    opacity: 0;
    transform: translateY(18px);
    transition:
      opacity 0.7s var(--ease-out),
      transform 0.7s var(--ease-out);
  }

  :deep(.prose.reveal-ready > .is-revealed),
  .article-end.is-revealed {
    opacity: 1;
    transform: none;
  }
}

/* ============ 回到顶部 ============ */
.to-top {
  position: fixed;
  right: 28px;
  bottom: 32px;
  z-index: 80;
  width: 42px;
  height: 42px;
  border-radius: 50%;
  display: flex;
  align-items: center;
  justify-content: center;
  color: var(--text-secondary);
  background: rgba(255, 253, 248, 0.9);
  backdrop-filter: blur(10px);
  -webkit-backdrop-filter: blur(10px);
  border: 1px solid var(--border);
  box-shadow: 0 4px 16px rgba(60, 45, 15, 0.08);
  cursor: pointer;
  transition: color 0.3s, border-color 0.3s, transform 0.3s;
}

.to-top:hover {
  color: var(--accent-strong);
  border-color: var(--accent-medium);
  transform: translateY(-3px);
}

/* ============ 过渡 ============ */
.pop-enter-active,
.pop-leave-active {
  transition: opacity 0.3s ease, transform 0.3s ease;
}

.pop-enter-from,
.pop-leave-to {
  opacity: 0;
  transform: translateY(10px);
}

/* ============ 空状态 ============ */
.article-empty {
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: 8px;
  min-height: 56vh;
  padding-top: 40px;
  padding-bottom: 60px;
  color: var(--text-muted);
  text-align: center;
}

.article-empty svg {
  opacity: 0.5;
  margin-bottom: 10px;
}

.empty-title {
  margin: 0;
  font-family: var(--font-display);
  font-size: 1.8rem;
  color: var(--text-primary);
}

.empty-sub {
  margin: 0;
  font-family: var(--font-body);
  font-size: 0.95rem;
}

.empty-actions {
  display: flex;
  gap: 10px;
  margin-top: 22px;
}

/* ============ 响应式 ============ */
@media (max-width: 1080px) {
  .article-body {
    grid-template-columns: minmax(0, 1fr);
    max-width: 744px;
    margin: 0 auto;
    gap: 0;
    padding: 4px 0 72px;
  }

  .article-toc {
    display: none;
  }

  .mobile-toc {
    display: block;
  }

  .paper {
    padding: 40px 40px 34px;
  }
}

@media (max-width: 768px) {
  .article-hero {
    padding: 20px 0 30px;
  }

  .hero-inner {
    margin-top: 18px;
  }

  .hero-chips {
    margin-bottom: 16px;
  }

  .hero-cover {
    margin-top: 28px;
  }

  .paper {
    padding: 28px 20px 24px;
  }

  .article-end {
    margin-top: 40px;
  }

  .to-top {
    right: 16px;
    bottom: 20px;
    width: 38px;
    height: 38px;
  }

  .sk-paper {
    padding: 28px 20px;
  }
}

@media (max-width: 420px) {
  .paper {
    padding: 24px 16px 20px;
  }
}
</style>
