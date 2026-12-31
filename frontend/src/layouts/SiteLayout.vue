<template>
  <div class="site" :style="siteStyle">
    <a class="skip-link" href="#main">跳到正文</a>
    <SiteHeader />
    <main id="main" class="site-main">
      <router-view />
    </main>
    <SiteFooter />
  </div>
</template>

<script setup>
import { computed, watchEffect } from 'vue'
import { useRoute } from 'vue-router'
import { useConfigStore } from '@/stores/config'
import SiteHeader from '@/components/site/SiteHeader.vue'
import SiteFooter from '@/components/site/SiteFooter.vue'

const route = useRoute()
const configStore = useConfigStore()

const siteName = computed(() => configStore.configData?.blogname || '蒜泡水')

// 站点配置里的背景图（bgurl）作为整站氛围底图，上面覆一层纸色，保证正文可读
const siteStyle = computed(() => {
  const v = configStore.configData?.bgurl
  if (!v || v === 'null' || v === 'undefined') return {}
  return {
    backgroundImage: `linear-gradient(rgba(246, 242, 233, 0.965), rgba(246, 242, 233, 0.98)), url("${v}")`
  }
})

watchEffect(() => {
  if (route.name === 'ArticleBrowse') return // 文章页自行设置标题
  document.title = route.meta?.title ? `${route.meta.title} · ${siteName.value}` : siteName.value
})
</script>

<style scoped>
.site {
  display: flex;
  flex-direction: column;
  min-height: 100vh;
  background-size: cover;
  background-position: center;
  background-attachment: fixed;
  background-repeat: no-repeat;
}

.site-main {
  flex: 1;
  min-width: 0;
}

.skip-link {
  position: fixed;
  top: -60px;
  left: 16px;
  z-index: 200;
  padding: 12px 16px;
  background: var(--accent-strong);
  color: #fffaf0;
  font-size: 14px;
  border-radius: 6px;
  transition: top 0.2s;
}

.skip-link:focus {
  top: 12px;
}

@media (max-width: 768px) {
  .site {
    background-attachment: scroll;
  }
}
</style>
