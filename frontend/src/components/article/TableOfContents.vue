<template>
  <nav v-if="headings.length" class="toc" aria-label="目录">
    <p class="toc-label">目录</p>
    <ul class="toc-list">
      <li
        v-for="(h, i) in headings"
        :key="i"
        class="toc-item"
        :class="[`level-${h.level}`, { active: activeId === h.id }]"
      >
        <a :href="`#${h.id}`" :title="h.text" @click.prevent="scrollTo(h.id)">{{ h.text }}</a>
      </li>
    </ul>
  </nav>
</template>

<script setup>
import { ref, onMounted, onUnmounted, watch, nextTick } from 'vue'

const props = defineProps({ content: { type: String, default: '' } })

const headings = ref([])
const activeId = ref('')
let observer = null

function parse() {
  const doc = new DOMParser().parseFromString(props.content, 'text/html')
  headings.value = [...doc.querySelectorAll('h1,h2,h3')].map((el, i) => ({
    id: el.id || `heading-${i}`,
    text: el.textContent.trim(),
    level: +el.tagName[1]
  }))
}

function observeHeadings() {
  observer?.disconnect()
  if (!('IntersectionObserver' in window)) return
  observer = new IntersectionObserver(
    (entries) => {
      entries.forEach((e) => {
        if (e.isIntersecting) activeId.value = e.target.id
      })
    },
    { rootMargin: '-96px 0px -68% 0px', threshold: 0 }
  )
  headings.value.forEach((h) => {
    const el = document.getElementById(h.id)
    if (el) observer.observe(el)
  })
}

function scrollTo(id) {
  const el = document.getElementById(id)
  if (!el) return
  const top = el.getBoundingClientRect().top + window.scrollY - 96
  window.scrollTo({ top, behavior: 'smooth' })
  activeId.value = id
}

onMounted(async () => {
  parse()
  await nextTick()
  // 正文由 ArticleContent 在挂载后补齐 heading id，稍等一拍再观察
  setTimeout(observeHeadings, 200)
})

onUnmounted(() => {
  observer?.disconnect()
})

watch(
  () => props.content,
  async () => {
    parse()
    await nextTick()
    setTimeout(observeHeadings, 200)
  }
)
</script>

<style lang="scss" scoped>
.toc {
  padding-left: 2px;
  max-height: calc(100vh - var(--header-height) - 56px);
  overflow-y: auto;
  padding-right: 6px;
}

.toc-label {
  margin: 0 0 12px;
  font-family: var(--font-ui);
  font-size: 12px;
  letter-spacing: 0.06em;
  color: var(--text-muted);
}

.toc-list {
  list-style: none;
  margin: 0;
  padding: 0;
  border-left: 1px solid var(--border);
}

.toc-item a {
  display: block;
  padding: 6px 12px;
  font-family: var(--font-ui);
  font-size: 14px;
  line-height: 1.5;
  color: var(--text-muted);
  border-left: 2px solid transparent;
  margin-left: -1px;
  transition: color 0.18s, border-color 0.18s;
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}

.toc-item a:hover {
  color: var(--text-secondary);
}

.level-2 a {
  padding-left: 14px;
}

.level-3 a {
  padding-left: 28px;
  font-size: 12px;
}

.active a {
  color: var(--accent-strong);
  border-left-color: var(--accent);
  font-weight: 600;
}
</style>
