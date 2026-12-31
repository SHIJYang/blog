<template>
  <article class="wb-card" :class="{ 'is-featured': project.featured && !project.internal }">
    <div class="wb-card__top">
      <span class="wb-card__avatar" aria-hidden="true">
        <img v-if="avatarUrl" :src="avatarUrl" alt="" loading="lazy" />
        <NotebookPen v-else-if="project.internal" :size="22" />
        <Package v-else :size="22" />
      </span>
      <div class="wb-card__heading">
        <div class="wb-card__title-row">
          <router-link v-if="project.internal" :to="project.href" class="wb-card__title">
            {{ project.name }}
          </router-link>
          <a
            v-else
            :href="repoUrl"
            class="wb-card__title"
            target="_blank"
            rel="noopener noreferrer"
          >
            {{ project.name }}
          </a>
          <UiTag v-if="project.featured && !project.internal" size="small" type="primary" effect="plain">
            推荐
          </UiTag>
          <UiTag v-if="project.internal" size="small" effect="plain">站内项目</UiTag>
        </div>
        <p class="wb-card__sub">
          <template v-if="project.internal">本站功能</template>
          <template v-else>{{ project.repo }}</template>
          <span aria-hidden="true">·</span>
          <span>{{ project.category || '未分类' }}</span>
        </p>
      </div>
    </div>

    <p class="wb-card__desc">{{ project.description || '暂无简介' }}</p>

    <div v-if="displayTags.length" class="wb-card__tags">
      <UiTag v-for="tag in displayTags" :key="tag" size="small" effect="plain">
        {{ tag }}
      </UiTag>
    </div>

    <div v-if="!project.internal" class="wb-card__meta">
      <span v-if="project.meta?.language">
        <Code2 :size="16" aria-hidden="true" />{{ project.meta.language }}
      </span>
      <span v-if="project.meta?.license">
        <Scale :size="16" aria-hidden="true" />{{ project.meta.license }}
      </span>
      <span>
        <Star :size="16" aria-hidden="true" />{{ formatCount(project.meta?.stars) }}
      </span>
      <span v-if="project.release">
        <Tag :size="16" aria-hidden="true" />{{ project.release.tag }}
        <template v-if="releaseDate">· {{ releaseDate }}</template>
      </span>
    </div>

    <div class="wb-card__actions">
      <template v-if="project.internal">
        <router-link :to="project.href" class="ui-btn ui-btn--large">
          进入拾光碎念
          <ArrowRight :size="18" />
        </router-link>
      </template>

      <template v-else>
        <a
          v-if="defaultTarget"
          class="ui-btn ui-btn--primary ui-btn--large"
          :href="downloadUrl(defaultTarget.key)"
          :title="`下载 ${defaultTarget.name}`"
        >
          <Download :size="18" />
          {{ primaryLabel }}
        </a>
        <a
          v-else-if="project.release?.url"
          class="ui-btn ui-btn--large"
          :href="project.release.url"
          target="_blank"
          rel="noopener noreferrer"
        >
          <ExternalLink :size="18" />
          查看 Release
        </a>
        <span v-else class="wb-card__none">暂无可下载文件</span>

        <UiButton
          v-if="downloadTargets.length > 1"
          size="large"
          :aria-expanded="expanded"
          @click="expanded = !expanded"
        >
          {{ expanded ? '收起下载项' : `全部下载（${downloadTargets.length}）` }}
          <ChevronDown :size="18" class="wb-card__chev" :class="{ 'is-open': expanded }" />
        </UiButton>

        <a
          :href="repoUrl"
          class="ui-btn is-text"
          target="_blank"
          rel="noopener noreferrer"
        >
          <ExternalLink :size="18" />
          GitHub 仓库
        </a>
      </template>
    </div>

    <div v-if="!project.internal && expanded && downloadTargets.length" class="wb-card__downloads">
      <p class="wb-card__downloads-title">下载项（{{ downloadTargets.length }}）</p>
      <ul class="wb-download-list">
        <li v-for="item in downloadTargets" :key="item.key" class="wb-download-row">
          <span class="wb-download-row__name">
            <span class="wb-download-row__filename">{{ item.name }}</span>
            <UiTag
              v-if="recommendedKey && item.key === recommendedKey"
              size="small"
              type="primary"
              effect="plain"
              class="wb-download-row__badge"
            >
              本机
            </UiTag>
          </span>
          <span v-if="item.size" class="wb-download-row__size">{{ formatBytes(item.size) }}</span>
          <a class="ui-btn ui-btn--small" :href="downloadUrl(item.key)" :aria-label="`下载 ${item.name}`">
            <Download :size="18" />
            下载
          </a>
        </li>
      </ul>
    </div>
  </article>
</template>

<script setup>
import { computed, onMounted, ref } from 'vue'
import {
  ArrowRight,
  ChevronDown,
  Code2,
  Download,
  ExternalLink,
  NotebookPen,
  Package,
  Scale,
  Star,
  Tag
} from 'lucide-vue-next'
import { formatDate } from '@/utils/format'
import { workbenchDownloadUrl } from '@/api/workbench'
import {
  detectPlatform,
  detectPlatformDetailed,
  isJunkAsset,
  osLabelFor,
  pickAssetForPlatform
} from '@/utils/platform'

const props = defineProps({
  project: { type: Object, required: true }
})

const expanded = ref(false)
const platform = ref(detectPlatform())

onMounted(async () => {
  const detailed = await detectPlatformDetailed()
  if (detailed.os !== platform.value.os || detailed.arch !== platform.value.arch) {
    platform.value = detailed
  }
})

/** 适合当前操作系统与架构的 Release 资产（无匹配时为 null） */
const matchedAsset = computed(() => {
  if (props.project.internal) return null
  return pickAssetForPlatform(props.project.assets, platform.value)
})

const recommendedKey = computed(() => (matchedAsset.value ? String(matchedAsset.value.id) : ''))

const avatarUrl = computed(() => props.project.meta?.avatarUrl || '')

const repoUrl = computed(() => {
  if (props.project.internal) return props.project.href || '/life'
  return props.project.meta?.htmlUrl || `https://github.com/${props.project.repo}`
})

const displayTags = computed(() => {
  const tags = Array.isArray(props.project.tags) ? props.project.tags : []
  return tags.slice(0, 2)
})

const releaseDate = computed(() => formatDate(props.project.release?.publishedAt))

const downloadTargets = computed(() => {
  if (props.project.internal) return []
  const list = []
  const assets = Array.isArray(props.project.assets) ? props.project.assets : []
  for (const asset of assets) {
    list.push({
      key: String(asset.id),
      name: asset.name,
      size: Number(asset.size) || 0
    })
  }
  const source = props.project.source
  if (source?.branch) {
    list.push({ key: 'source-zip', name: `源码 zip（${source.branch} 分支）`, size: 0 })
    list.push({ key: 'source-tar', name: `源码 tar.gz（${source.branch} 分支）`, size: 0 })
  }
  return list
})

const defaultTarget = computed(() => {
  const targets = downloadTargets.value
  if (!targets.length) return null
  if (recommendedKey.value) {
    const matched = targets.find((t) => t.key === recommendedKey.value)
    if (matched) return matched
  }
  const assets = Array.isArray(props.project.assets) ? props.project.assets : []
  const firstAsset = assets.find((a) => !isJunkAsset(a.name)) || assets[0]
  if (firstAsset) {
    return targets.find((t) => t.key === String(firstAsset.id)) || targets[0]
  }
  return targets[0]
})

const primaryLabel = computed(() => {
  if (recommendedKey.value) {
    const label = osLabelFor(platform.value.os)
    if (label) return `下载 ${label} 版`
    return '下载本机版'
  }
  return '下载最新版'
})

function downloadUrl(key) {
  return workbenchDownloadUrl(props.project.id, key)
}

function formatCount(value) {
  const n = Number(value) || 0
  if (n >= 1000) return `${(n / 1000).toFixed(1)}k`
  return String(n)
}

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
  const fixed = idx === 0 ? String(Math.round(size)) : size.toFixed(size >= 10 ? 0 : 1)
  return `${fixed} ${units[idx]}`
}
</script>

<style scoped lang="scss">
.wb-card {
  display: flex;
  flex-direction: column;
  gap: 16px;
  padding: 24px;
  background: var(--bg-elevated);
  border: 1px solid var(--border);
  border-radius: 12px;
  transition: border-color 0.18s;
}

.wb-card:hover {
  border-color: var(--accent-medium);
}

.wb-card.is-featured {
  border-color: var(--accent-medium);
}

.wb-card__top {
  display: flex;
  align-items: flex-start;
  gap: 16px;
  min-width: 0;
}

.wb-card__avatar {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  width: 48px;
  height: 48px;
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

.wb-card__heading {
  min-width: 0;
  flex: 1;
  display: flex;
  flex-direction: column;
  gap: 4px;
}

.wb-card__title-row {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 8px;
}

.wb-card__title {
  font-family: var(--font-display);
  font-size: 19px;
  font-weight: 500;
  line-height: 1.4;
  letter-spacing: -0.01em;
  color: var(--text-primary);
  overflow-wrap: anywhere;
  transition: color 0.18s;
}

.wb-card__title:hover {
  color: var(--accent-strong);
}

.wb-card__sub {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 8px;
  margin: 0;
  font-family: var(--font-mono);
  font-size: 12px;
  color: var(--text-muted);
  overflow-wrap: anywhere;
}

.wb-card__desc {
  margin: 0;
  font-family: var(--font-body);
  font-size: 15px;
  line-height: 1.6;
  color: var(--text-secondary);
  overflow-wrap: anywhere;
}

.wb-card__tags {
  display: flex;
  flex-wrap: wrap;
  gap: 8px;
}

.wb-card__meta {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 8px 16px;
  font-family: var(--font-mono);
  font-size: 12px;
  color: var(--text-muted);

  span {
    display: inline-flex;
    align-items: center;
    gap: 4px;
    white-space: nowrap;
  }
}

.wb-card__actions {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 8px;
  margin-top: 8px;
}

.wb-card__actions .ui-btn {
  flex: none;
}

.wb-card__none {
  font-size: 14px;
  color: var(--text-muted);
}

.wb-card__chev {
  transition: transform 0.18s;
}

.wb-card__chev.is-open {
  transform: rotate(180deg);
}

.wb-card__downloads {
  padding-top: 16px;
  border-top: 1px solid var(--border-subtle);
}

.wb-card__downloads-title {
  margin: 0 0 8px;
  font-family: var(--font-ui);
  font-size: 12px;
  color: var(--text-muted);
}

.wb-download-list {
  list-style: none;
  margin: 0;
  padding: 0;
  display: flex;
  flex-direction: column;
  gap: 8px;
}

.wb-download-row {
  display: flex;
  align-items: center;
  gap: 12px;
  min-width: 0;
}

.wb-download-row__name {
  flex: 1;
  min-width: 0;
  display: inline-flex;
  align-items: center;
  gap: 8px;
  font-family: var(--font-mono);
  font-size: 14px;
  line-height: 1.5;
  color: var(--text-primary);
}

.wb-download-row__filename {
  min-width: 0;
  overflow-wrap: anywhere;
}

.wb-download-row__badge {
  flex: none;
}

.wb-download-row__size {
  flex: none;
  font-family: var(--font-mono);
  font-size: 12px;
  color: var(--text-muted);
  white-space: nowrap;
}

.wb-download-row .ui-btn {
  flex: none;
}

@media (max-width: 640px) {
  .wb-card {
    padding: 16px;
  }

  .wb-download-row {
    flex-wrap: wrap;
  }

  .wb-download-row__name {
    flex-basis: 100%;
  }
}
</style>
