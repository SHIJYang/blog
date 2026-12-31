<template>
  <div class="home">
    <!-- 开篇：站名 + 最新一篇 -->
    <section class="opening container">
      <div class="opening__intro">
        <h1 class="opening__name">{{ siteName }}</h1>
        <div class="opening__actions">
          <router-link v-if="latest" :to="articleLink(latest)" class="ui-btn ui-btn--primary ui-btn--large">
            读最新一篇
            <ArrowRight :size="18" />
          </router-link>
          <router-link to="/blog" class="ui-btn ui-btn--large">全部文章</router-link>
        </div>
      </div>

      <article v-if="loading" class="lead lead--loading" aria-hidden="true">
        <div class="skeleton lead__skeleton-media"></div>
        <div class="skeleton lead__skeleton-line" style="width: 32%"></div>
        <div class="skeleton lead__skeleton-line" style="width: 86%; height: 26px"></div>
        <div class="skeleton lead__skeleton-line" style="width: 64%"></div>
      </article>

      <article v-else-if="latest" class="lead">
        <router-link :to="articleLink(latest)" class="lead__media" :aria-label="latest.title">
          <span class="lead__fallback" aria-hidden="true">{{ latest.title?.slice(0, 1) || '文' }}</span>
          <img
            v-if="leadCover && !leadImgError"
            :src="leadCover"
            :alt="latest.title"
            :class="{ loaded: leadImgLoaded }"
            decoding="async"
            fetchpriority="high"
            @load="leadImgLoaded = true"
            @error="leadImgError = true"
          />
        </router-link>

        <div class="lead__body">
          <p class="lead__meta">
            <time>{{ formatDate(latest.createTime) }}</time>
            <span v-if="categoryOf(latest)" class="lead__cat">{{ categoryOf(latest) }}</span>
          </p>
          <h2 class="lead__title">
            <router-link :to="articleLink(latest)">{{ latest.title }}</router-link>
          </h2>
          <p v-if="leadSummary" class="lead__summary">{{ leadSummary }}</p>
          <router-link :to="articleLink(latest)" class="text-link">
            阅读文章
            <ArrowRight :size="18" />
          </router-link>
        </div>
      </article>

      <div v-else class="lead lead--empty">
        <p class="lead__empty-title">还没有发布文章。</p>
        <router-link v-if="authStore.canUseAdmin" to="/admin/write" class="text-link">
          去写第一篇
          <ArrowRight :size="18" />
        </router-link>
      </div>
    </section>

    <!-- 最近文章 -->
    <section v-if="recent.length" class="recent container" aria-labelledby="recent-title">
      <header class="section-head">
        <h2 id="recent-title" class="section-head__title">最近文章</h2>
        <router-link to="/blog" class="text-link">
          全部 {{ total }} 篇
          <ArrowRight :size="18" />
        </router-link>
      </header>

      <ol class="essay-list">
        <li v-for="item in recent" :key="item.id" class="essay-row">
          <router-link :to="articleLink(item)" class="essay-row__link">
            <time class="essay-row__date">{{ formatDate(item.createTime) }}</time>
            <div class="essay-row__main">
              <h3 class="essay-row__title">{{ item.title }}</h3>
              <p v-if="summaryOf(item)" class="essay-row__summary">{{ summaryOf(item) }}</p>
            </div>
            <span v-if="categoryOf(item)" class="essay-row__cat">{{ categoryOf(item) }}</span>
          </router-link>
        </li>
      </ol>
    </section>

    <!-- 其他栏目 -->
    <section class="index-band" aria-labelledby="index-title">
      <div class="container index-band__inner">
        <div class="index-band__head">
          <h2 id="index-title" class="index-band__title">更多</h2>
        </div>
        <div class="index-list">
          <router-link to="/workbench" class="index-row">
            <span class="index-row__name">工作台</span>
            <ArrowUpRight :size="18" class="index-row__icon" />
          </router-link>
          <router-link to="/resume" class="index-row">
            <span class="index-row__name">简历</span>
            <ArrowUpRight :size="18" class="index-row__icon" />
          </router-link>
          <router-link to="/blog" class="index-row">
            <span class="index-row__name">文章归档</span>
            <ArrowUpRight :size="18" class="index-row__icon" />
          </router-link>
        </div>
      </div>
    </section>
  </div>
</template>

<script setup>
import { computed, onMounted, ref, watch } from 'vue'
import { ArrowRight, ArrowUpRight } from 'lucide-vue-next'
import { useConfigStore } from '@/stores/config'
import { useAuthStore } from '@/stores/auth'
import { useArticleStore } from '@/stores/article'
import { cleanSummary, formatDate } from '@/utils/format'

const configStore = useConfigStore()
const authStore = useAuthStore()
const articleStore = useArticleStore()

const loading = ref(true)
const recentAll = ref([])
const total = ref(0)
const leadImgError = ref(false)
const leadImgLoaded = ref(false)

const siteName = computed(() => configStore.configData?.blogname || '蒜泡水')

const latest = computed(() => recentAll.value[0] || null)
// 最新一篇没有封面时，退回站点配置里的背景图（bgurl）
const leadCover = computed(() => {
  if (latest.value?.coverImage) return latest.value.coverImage
  const v = configStore.configData?.bgurl
  return v && v !== 'null' && v !== 'undefined' ? v : ''
})

watch(latest, () => {
  leadImgError.value = false
  leadImgLoaded.value = false
})
const recent = computed(() => recentAll.value.slice(1, 6))
const leadSummary = computed(() => (latest.value ? cleanSummary(latest.value.summary, latest.value.title, 92) : ''))

const articleLink = (item) => ({ name: 'ArticleBrowse', params: { id: item.id } })
const categoryOf = (item) => item.categories?.[0]?.name || ''
const summaryOf = (item) => cleanSummary(item.summary, item.title, 72)

onMounted(async () => {
  try {
    const res = await articleStore.fetchPublicArticles({ current: 1, size: 6, status: 1 })
    recentAll.value = res?.records || []
    total.value = res?.total || 0
  } catch {
    recentAll.value = []
    total.value = 0
  } finally {
    loading.value = false
  }
})
</script>

<style scoped lang="scss">
.opening {
  display: grid;
  grid-template-columns: minmax(0, 1.05fr) minmax(0, 0.95fr);
  gap: 48px;
  align-items: start;
  padding-top: 48px;
  padding-bottom: 48px;
}

.opening__intro {
  padding-top: 8px;
}

.opening__name {
  margin: 0;
  font-family: var(--font-display);
  font-size: var(--fs-display);
  font-weight: 500;
  letter-spacing: -0.02em;
  line-height: 1.15;
  color: var(--text-primary);
  animation: rise-in 0.6s var(--ease-out) both;
}

.opening__actions {
  display: flex;
  flex-wrap: wrap;
  gap: 12px;
  margin-top: 24px;
  animation: rise-in 0.6s 0.1s var(--ease-out) both;
}

/* ---- 最新一篇 ---- */
.lead {
  display: flex;
  flex-direction: column;
  gap: 16px;
  animation: rise-in 0.6s 0.1s var(--ease-out) both;
}

.lead__media {
  position: relative;
  display: block;
  aspect-ratio: 16 / 10;
  overflow: hidden;
  border-radius: 12px;
  border: 1px solid var(--border);
  background: var(--surface);
}

.lead__media img {
  position: relative;
  z-index: 1;
  width: 100%;
  height: 100%;
  object-fit: cover;
  display: block;
  opacity: 0;
  transition: transform 0.8s var(--ease-out), opacity 0.5s ease;
}

.lead__media img.loaded {
  opacity: 1;
}

.lead:hover .lead__media img {
  transform: scale(1.035);
}

.lead__fallback {
  position: absolute;
  inset: 0;
  display: flex;
  align-items: center;
  justify-content: center;
  font-family: var(--font-display);
  font-size: var(--fs-display);
  color: var(--accent-strong);
  background: var(--accent-soft);
}

.lead__body {
  display: flex;
  flex-direction: column;
  gap: 8px;
}

.lead__meta {
  display: flex;
  align-items: center;
  gap: 8px;
  margin: 0;
  font-family: var(--font-mono);
  font-size: 12px;
  color: var(--text-muted);
}

.lead__cat {
  font-family: var(--font-ui);
  font-size: 12px;
  color: var(--accent-strong);
  padding-left: 8px;
  border-left: 1px solid var(--border);
}

.lead__title {
  margin: 0;
  font-family: var(--font-display);
  font-size: clamp(var(--fs-title-sm), 2.5vw, var(--fs-display-sm));
  font-weight: 500;
  line-height: 1.3;
  letter-spacing: -0.02em;
}

.lead__title a {
  transition: color 0.2s;
}

.lead__title a:hover {
  color: var(--accent-strong);
}

.lead__summary {
  margin: 0;
  font-family: var(--font-body);
  font-size: 15px;
  line-height: 1.6;
  color: var(--text-secondary);
}

.lead__body .text-link {
  align-self: flex-start;
  margin-top: 4px;
}

.lead--empty {
  justify-content: center;
  min-height: 260px;
  padding: 32px;
  border: 1px dashed var(--border);
  border-radius: 12px;
  align-items: flex-start;
}

.lead__empty-title {
  margin: 0;
  font-family: var(--font-display);
  font-size: var(--fs-title);
  color: var(--text-secondary);
}

/* 加载骨架 */
.lead--loading {
  gap: 16px;
}

.lead__skeleton-media {
  aspect-ratio: 16 / 10;
  width: 100%;
  border-radius: 12px;
}

.lead__skeleton-line {
  height: 16px;
}

/* ---- 最近文章 ---- */
.recent {
  padding-bottom: 8px;
}

.section-head {
  display: flex;
  align-items: baseline;
  justify-content: space-between;
  gap: 16px;
  margin-bottom: 8px;
}

.section-head__title {
  margin: 0;
  font-family: var(--font-display);
  font-size: var(--fs-title);
  font-weight: 500;
  letter-spacing: -0.02em;
}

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
  grid-template-columns: 128px minmax(0, 1fr) auto;
  gap: 24px;
  align-items: baseline;
  padding: 24px 12px;
  margin: 0 -12px;
  border-radius: 6px;
  transition: background 0.2s;
}

.essay-row__link:hover {
  background: rgba(255, 253, 248, 0.75);
}

.essay-row__date {
  font-family: var(--font-mono);
  font-size: 12px;
  letter-spacing: 0.02em;
  color: var(--text-muted);
}

.essay-row__title {
  margin: 0 0 4px;
  font-family: var(--font-display);
  font-size: var(--fs-title-sm);
  font-weight: 500;
  line-height: 1.4;
  letter-spacing: -0.01em;
  color: var(--text-primary);
  transition: color 0.2s;
}

.essay-row__link:hover .essay-row__title {
  color: var(--accent-strong);
}

.essay-row__summary {
  margin: 0;
  font-family: var(--font-body);
  font-size: 14px;
  line-height: 1.6;
  color: var(--text-secondary);
  display: -webkit-box;
  -webkit-line-clamp: 1;
  -webkit-box-orient: vertical;
  overflow: hidden;
}

.essay-row__cat {
  font-family: var(--font-ui);
  font-size: 12px;
  color: var(--accent-strong);
  white-space: nowrap;
}

/* ---- 栏目索引 ---- */
.index-band {
  margin-top: 48px;
  background: var(--surface);
  border-top: 1px solid var(--border);
  border-bottom: 1px solid var(--border);
}

.index-band__inner {
  display: grid;
  grid-template-columns: minmax(0, 0.8fr) minmax(0, 1.2fr);
  gap: 48px;
  padding-top: 48px;
  padding-bottom: 48px;
}

.index-band__title {
  margin: 0 0 8px;
  font-family: var(--font-display);
  font-size: var(--fs-title);
  font-weight: 500;
  letter-spacing: -0.02em;
}

.index-list {
  display: flex;
  flex-direction: column;
}

.index-row {
  display: grid;
  grid-template-columns: minmax(0, 1fr) auto;
  gap: 12px;
  align-items: center;
  padding: 16px 4px;
  border-top: 1px solid var(--border);
  transition: padding 0.2s var(--ease-out);
}

.index-row:last-child {
  border-bottom: 1px solid var(--border);
}

.index-row:hover {
  padding-left: 12px;
}

.index-row__name {
  font-family: var(--font-display);
  font-size: var(--fs-title-sm);
  font-weight: 500;
  color: var(--text-primary);
  transition: color 0.2s;
}

.index-row:hover .index-row__name {
  color: var(--accent-strong);
}

.index-row__icon {
  color: var(--text-muted);
  transition: color 0.2s, transform 0.25s var(--ease-out);
}

.index-row:hover .index-row__icon {
  color: var(--accent-strong);
  transform: translate(2px, -2px);
}

@media (max-width: 960px) {
  .opening {
    grid-template-columns: 1fr;
    gap: 32px;
    padding-top: 24px;
    padding-bottom: 32px;
  }

  .lead {
    max-width: 560px;
  }

  .index-band__inner {
    grid-template-columns: 1fr;
    gap: 24px;
    padding-top: 32px;
    padding-bottom: 32px;
  }
}

@media (max-width: 640px) {
  .opening__actions {
    margin-top: 24px;
  }

  .opening__actions .ui-btn {
    flex: 1 1 auto;
  }

  .essay-row__link {
    grid-template-columns: 1fr;
    gap: 8px;
    padding: 16px 8px;
    margin: 0 -8px;
  }

  .essay-row__date {
    order: -1;
  }

  .essay-row__cat {
    display: none;
  }

  .essay-row__summary {
    -webkit-line-clamp: 2;
  }

  .index-row {
    grid-template-columns: 1fr auto;
    gap: 12px;
  }

  .index-row__icon {
    grid-column: 2 / 3;
  }
}
</style>
