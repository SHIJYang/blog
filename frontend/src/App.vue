<template>
  <div class="app-container" :style="bgStyle">
    <router-view />
  </div>
</template>

<script setup>
import { onMounted, computed } from 'vue'
import { useConfigStore } from '@/stores/config'
import { useArticleStore } from '@/stores/article'

const configStore = useConfigStore()
const articleStore = useArticleStore()

const bgStyle = computed(() => {
  const url = configStore.configData?.bgurl
  // 后端可能把 null 序列化成字符串 "null"，这里一并过滤
  if (!url || url === 'null' || url === 'undefined') return {}
  return {
    backgroundImage: `url(${url})`,
    backgroundSize: 'cover',
    backgroundPosition: 'center',
    backgroundRepeat: 'no-repeat',
    backgroundAttachment: 'fixed'   // ← 关键：背景固定
  }
})

onMounted(async () => {
  configStore.fetchConfig()
  articleStore.initPublicMeta()
})
</script>

<style>
/* 基础 reset 已移入 src/styles/global.scss（2026-11-01 起在 main.js 引入） */
</style>

<style scoped>
.app-container {
  min-height: 100vh;
  /* 内容少时也撑满视口 */
  width: 100%;
  /* 不再使用 fixed 和 overflow */
}
</style>