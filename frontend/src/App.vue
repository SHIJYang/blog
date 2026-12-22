<template>
  <router-view />
</template>

<script setup>
import { onMounted } from 'vue'
import { useConfigStore } from '@/stores/config'
import { useArticleStore } from '@/stores/article'
import { useAuthStore } from '@/stores/auth'

const configStore = useConfigStore()
const articleStore = useArticleStore()
const authStore = useAuthStore()

onMounted(async () => {
  configStore.fetchConfig().catch(() => {})
  articleStore.initPublicMeta().catch(() => {})
  // 距上次取票超过 3 天就静默续期一张新 token，活跃用户不会在第 8 天突然被踢
  authStore.refreshIfNeeded()
})
</script>
