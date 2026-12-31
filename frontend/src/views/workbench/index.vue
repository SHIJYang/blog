<template>
  <div class="workbench-page container">
    <header class="page-head wb-head">
      <h1 class="page-head__title">工作台</h1>
      <p class="wb-head__sub">精选 GitHub 开源项目，直接下载发布包与源码。</p>
    </header>

    <div class="wb-toolbar">
      <div class="wb-search">
        <UiInput
          v-model="keyword"
          type="search"
          placeholder="搜索项目、仓库或标签"
          clearable
          :prefix-icon="Search"
          aria-label="搜索工作台项目"
        />
      </div>

      <div class="wb-cats" role="group" aria-label="按分类筛选">
        <UiButton
          size="small"
          :type="!category ? 'primary' : ''"
          :aria-pressed="!category"
          @click="category = ''"
        >
          全部
        </UiButton>
        <UiButton
          v-for="cat in allCategories"
          :key="cat"
          size="small"
          :type="category === cat ? 'primary' : ''"
          :aria-pressed="category === cat"
          @click="category = cat"
        >
          {{ cat }}
        </UiButton>
      </div>
    </div>

    <!-- 加载骨架 -->
    <div v-if="loading" class="wb-skeleton" aria-busy="true" aria-label="正在加载工作台项目">
      <article v-for="n in 3" :key="n" class="wb-skeleton__card">
        <div class="wb-skeleton__top">
          <div class="skeleton wb-skeleton__avatar"></div>
          <div class="wb-skeleton__lines">
            <div class="skeleton" style="width: 36%; height: 20px"></div>
            <div class="skeleton" style="width: 24%; height: 14px"></div>
          </div>
        </div>
        <div class="skeleton" style="width: 88%; height: 16px"></div>
        <div class="skeleton" style="width: 56%; height: 16px"></div>
        <div class="wb-skeleton__actions">
          <div class="skeleton" style="width: 128px; height: 48px; border-radius: 10px"></div>
          <div class="skeleton" style="width: 112px; height: 44px; border-radius: 10px"></div>
        </div>
      </article>
    </div>

    <!-- 加载失败 -->
    <div v-else-if="error" class="wb-state" role="alert">
      <Inbox :size="28" :stroke-width="1.5" aria-hidden="true" />
      <p class="wb-state__title">工作台加载失败</p>
      <p class="wb-state__sub">{{ error }}</p>
      <UiButton :icon="RefreshCw" @click="load">重新加载</UiButton>
    </div>

    <!-- 无匹配结果 -->
    <div v-else-if="!filteredProjects.length" class="wb-state">
      <Inbox :size="28" :stroke-width="1.5" aria-hidden="true" />
      <template v-if="keyword.trim() || category">
        <p class="wb-state__title">没有找到匹配的项目</p>
        <p class="wb-state__sub">可以换个关键词，或清除分类筛选后再看看。</p>
        <UiButton @click="resetFilters">清空筛选</UiButton>
      </template>
      <template v-else>
        <p class="wb-state__title">还没有上架项目</p>
        <p class="wb-state__sub">
          管理员可在后台「工作台管理」中添加 GitHub 仓库：填好 owner/repo 拉取信息，勾选要提供的下载包并启用即可。
        </p>
      </template>
    </div>

    <template v-else>
      <p class="wb-count">共 {{ filteredProjects.length }} 个项目</p>

      <section v-if="featuredProjects.length" class="wb-section" aria-label="推荐项目">
        <h2 class="wb-section__title">推荐</h2>
        <div class="wb-featured-grid">
          <WorkbenchCard
            v-for="project in featuredProjects"
            :key="`featured-${project.id}`"
            :project="project"
          />
        </div>
      </section>

      <section v-if="regularProjects.length" class="wb-section" aria-label="全部项目">
        <h2 v-if="featuredProjects.length" class="wb-section__title">全部项目</h2>
        <div class="wb-list">
          <WorkbenchCard
            v-for="project in regularProjects"
            :key="project.internal ? 'internal-shiguang' : project.id"
            :project="project"
          />
        </div>
      </section>
    </template>
  </div>
</template>

<script setup>
import { computed, onMounted, ref } from 'vue'
import { Inbox, RefreshCw, Search } from 'lucide-vue-next'
import WorkbenchCard from '@/components/workbench/WorkbenchCard.vue'
import { getPublicWorkbench } from '@/api/workbench'

const loading = ref(true)
const error = ref('')
const projects = ref([])
const categories = ref([])
const keyword = ref('')
const category = ref('')

/** 站内项目固定卡片：拾光碎念（旧页面与后台记忆管理保留） */
const INTERNAL_PROJECT = {
  internal: true,
  id: 'internal-shiguang',
  name: '拾光碎念',
  description: '用照片和对话记录日常，小念陪你整理情绪、沉淀成念，也可以发布为博客文章。',
  category: '站内项目',
  tags: [],
  href: '/life',
  featured: false,
  meta: {},
  release: null,
  assets: [],
  source: null
}

const allProjects = computed(() => [INTERNAL_PROJECT, ...projects.value])

const allCategories = computed(() => {
  const list = [...categories.value]
  if (!list.includes('站内项目')) list.push('站内项目')
  return list
})

const filteredProjects = computed(() => {
  const kw = keyword.value.trim().toLowerCase()
  return allProjects.value.filter((project) => {
    if (category.value && project.category !== category.value) return false
    if (!kw) return true
    const haystack = [
      project.name,
      project.repo,
      project.description,
      project.category,
      ...(Array.isArray(project.tags) ? project.tags : [])
    ]
      .filter(Boolean)
      .join(' ')
      .toLowerCase()
    return haystack.includes(kw)
  })
})

const featuredProjects = computed(() =>
  filteredProjects.value.filter((project) => project.featured && !project.internal)
)

const regularProjects = computed(() =>
  filteredProjects.value.filter((project) => project.internal || !project.featured)
)

function resetFilters() {
  keyword.value = ''
  category.value = ''
}

async function load() {
  loading.value = true
  error.value = ''
  try {
    const data = await getPublicWorkbench()
    projects.value = Array.isArray(data?.projects) ? data.projects : []
    categories.value = Array.isArray(data?.categories) ? data.categories : []
  } catch (e) {
    error.value = e?.message || '请检查网络后重试'
    projects.value = []
    categories.value = []
  } finally {
    loading.value = false
  }
}

onMounted(load)
</script>

<style scoped lang="scss">
.workbench-page {
  padding-bottom: 48px;
}

.wb-head {
  display: flex;
  flex-direction: column;
  gap: 8px;
}

.wb-head__sub {
  margin: 0;
  font-family: var(--font-body);
  font-size: 15px;
  line-height: 1.6;
  color: var(--text-secondary);
}

.wb-toolbar {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 16px;
  flex-wrap: wrap;
  padding-bottom: 16px;
  border-bottom: 1px solid var(--border);
}

.wb-search {
  width: 280px;
  max-width: 100%;
}

.wb-cats {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 8px;
}

.wb-count {
  margin: 16px 0 0;
  font-family: var(--font-mono);
  font-size: 12px;
  color: var(--text-muted);
}

.wb-section {
  margin-top: 24px;
}

.wb-section__title {
  margin: 0 0 16px;
  font-family: var(--font-display);
  font-size: 19px;
  font-weight: 500;
  line-height: 1.4;
  color: var(--text-primary);
}

.wb-featured-grid {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: 16px;
}

.wb-list {
  display: flex;
  flex-direction: column;
  gap: 16px;
}

.wb-state {
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: 8px;
  padding: 48px 24px;
  margin-top: 24px;
  text-align: center;
  border: 1px dashed var(--border);
  border-radius: 12px;
  color: var(--text-muted);
}

.wb-state__title {
  margin: 0;
  font-family: var(--font-display);
  font-size: 19px;
  font-weight: 500;
  color: var(--text-primary);
}

.wb-state__sub {
  margin: 0 0 8px;
  max-width: 420px;
  font-size: 14px;
  line-height: 1.6;
  color: var(--text-secondary);
}

.wb-skeleton {
  display: flex;
  flex-direction: column;
  gap: 16px;
  margin-top: 24px;
}

.wb-skeleton__card {
  display: flex;
  flex-direction: column;
  gap: 12px;
  padding: 24px;
  border: 1px solid var(--border-subtle);
  border-radius: 12px;
  background: var(--bg-elevated);
}

.wb-skeleton__top {
  display: flex;
  align-items: center;
  gap: 16px;
}

.wb-skeleton__avatar {
  width: 48px;
  height: 48px;
  flex: none;
  border-radius: 10px;
}

.wb-skeleton__lines {
  display: flex;
  flex-direction: column;
  gap: 8px;
  flex: 1;
}

.wb-skeleton__actions {
  display: flex;
  gap: 8px;
  margin-top: 8px;
}

@media (max-width: 900px) {
  .wb-featured-grid {
    grid-template-columns: 1fr;
  }
}

@media (max-width: 640px) {
  .wb-toolbar {
    align-items: flex-start;
    flex-direction: column;
    gap: 12px;
  }

  .wb-search {
    width: 100%;
  }

  .wb-skeleton__card {
    padding: 16px;
  }
}
</style>
