<template>
  <div class="article-header">
    <h1 class="header-title">{{ article.title }}</h1>

    <div class="header-meta">
      <div class="meta-left">
        <span class="meta-avatar" aria-hidden="true">
          {{ article.authorName?.charAt(0)?.toUpperCase() || '·' }}
        </span>
        <span class="meta-name">{{ article.authorName || '佚名' }}</span>
        <span class="meta-sep" aria-hidden="true">·</span>
        <span class="meta-date">{{ formatDate(article.createTime) }}</span>
      </div>
      <div class="meta-right">
        <span class="meta-stat">
          <Clock :size="18" />
          {{ estimateReadTime(article.content) }} 分钟
        </span>
        <span class="meta-stat">
          <Eye :size="18" />
          {{ article.views || 0 }}
        </span>
      </div>
    </div>
  </div>
</template>

<script setup>
import { Clock, Eye } from 'lucide-vue-next'
import { formatDate } from '@/utils/format'

defineProps({
  article: {
    type: Object,
    required: true
  }
})

function estimateReadTime(html) {
  if (!html) return 1
  const text = String(html).replace(/<[^>]*>/g, '')
  return Math.max(1, Math.ceil(text.length / 400))
}
</script>

<style lang="scss" scoped>
.article-header {
  display: flex;
  flex-direction: column;
  align-items: center;
  text-align: center;
  width: 100%;
}

.header-title {
  font-family: var(--font-display);
  font-size: clamp(var(--fs-display-sm), 4vw, var(--fs-display));
  font-weight: 500;
  line-height: 1.22;
  color: var(--text-primary);
  letter-spacing: -0.02em;
  margin: 0 0 24px;
  max-width: 800px;
}

.header-meta {
  display: flex;
  align-items: center;
  justify-content: center;
  flex-wrap: wrap;
  gap: 8px 16px;
  width: 100%;
  max-width: 680px;
}

.meta-left {
  display: flex;
  align-items: center;
  gap: 8px;
  text-align: left;
}

.meta-avatar {
  width: 28px;
  height: 28px;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  font-family: var(--font-display);
  font-size: 12px;
  font-weight: 600;
  color: var(--accent-strong);
  background: var(--accent-soft);
  border-radius: 50%;
  flex-shrink: 0;
}

.meta-name {
  font-family: var(--font-ui);
  font-size: 14px;
  font-weight: 600;
  color: var(--text-primary);
}

.meta-sep {
  color: var(--text-muted);
}

.meta-date {
  font-family: var(--font-mono);
  font-size: 12px;
  color: var(--text-muted);
}

.meta-right {
  display: flex;
  gap: 16px;
}

.meta-stat {
  display: inline-flex;
  align-items: center;
  gap: 4px;
  font-family: var(--font-mono);
  font-size: 12px;
  color: var(--text-muted);
}

@media (max-width: 640px) {
  .header-title {
    font-size: var(--fs-display-sm);
    margin-bottom: 16px;
  }

  .header-meta {
    gap: 8px 16px;
  }
}
</style>
