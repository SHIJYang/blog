<template>
  <footer class="site-footer">
    <div class="container footer-grid">
      <div class="footer-brand">
        <p class="footer-name">{{ siteName }}</p>
        <p class="footer-bio">{{ bio }}</p>
      </div>

      <div class="footer-col">
        <p class="footer-col__title">栏目</p>
        <router-link to="/" class="footer-link">首页</router-link>
        <router-link to="/blog" class="footer-link">文章</router-link>
        <router-link to="/life" class="footer-link">拾光碎念</router-link>
        <router-link to="/resume" class="footer-link">简历</router-link>
      </div>

      <div class="footer-col">
        <p class="footer-col__title">管理</p>
        <router-link v-if="authStore.canUseAdmin" to="/admin/write" class="footer-link">撰写文章</router-link>
        <router-link v-if="authStore.canUseAdmin" to="/admin" class="footer-link">后台管理</router-link>
        <router-link v-if="!authStore.isLoggedIn" to="/login" class="footer-link">登录</router-link>
        <button v-else type="button" class="footer-link footer-button" @click="logout">退出登录</button>
      </div>
    </div>

    <div class="container footer-base">
      <span>© {{ year }} {{ siteName }}</span>
      <button type="button" class="footer-top" @click="toTop">
        回到顶部 <ArrowUp :size="13" />
      </button>
    </div>
  </footer>
</template>

<script setup>
import { computed } from 'vue'
import { useRouter } from 'vue-router'
import { ArrowUp } from 'lucide-vue-next'
import { useConfigStore } from '@/stores/config'
import { useAuthStore } from '@/stores/auth'

const router = useRouter()
const configStore = useConfigStore()
const authStore = useAuthStore()

const siteName = computed(() => configStore.configData?.blogname || '蒜泡水')
const bio = computed(() => {
  const v = configStore.configData?.blogbio
  return v && v !== 'null' && v !== 'undefined' ? v : '写作、记忆与简历，都收在这里。'
})
const year = new Date().getFullYear()

function toTop() {
  window.scrollTo({ top: 0, behavior: 'smooth' })
}

function logout() {
  authStore.logout()
  router.push('/')
}
</script>

<style scoped lang="scss">
.site-footer {
  margin-top: 96px;
  border-top: 1px solid var(--border);
  background: var(--surface);
  color: var(--text-secondary);
}

.footer-grid {
  display: grid;
  grid-template-columns: minmax(0, 1.6fr) minmax(0, 1fr) minmax(0, 1fr);
  gap: 48px;
  padding-top: 48px;
  padding-bottom: 40px;
}

.footer-name {
  margin: 0 0 10px;
  font-family: var(--font-display);
  font-size: 1.5rem;
  font-weight: 600;
  letter-spacing: -0.02em;
  color: var(--text-primary);
}

.footer-bio {
  max-width: 26em;
  margin: 0;
  font-family: var(--font-body);
  font-size: 0.92rem;
  line-height: 1.75;
}

.footer-col {
  display: flex;
  flex-direction: column;
  align-items: flex-start;
  gap: 9px;
}

.footer-col__title {
  margin: 0 0 4px;
  font-family: var(--font-ui);
  font-size: 12px;
  letter-spacing: 0.12em;
  color: var(--text-muted);
}

.footer-link {
  font-family: var(--font-ui);
  font-size: 14px;
  color: var(--text-secondary);
  transition: color 0.2s;
}

.footer-link:hover {
  color: var(--accent-strong);
}

.footer-button {
  padding: 0;
  background: none;
  border: none;
  cursor: pointer;
}

.footer-base {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 16px;
  padding-top: 18px;
  padding-bottom: 24px;
  border-top: 1px solid var(--border);
  font-family: var(--font-ui);
  font-size: 12px;
  letter-spacing: 0.04em;
  color: var(--text-muted);
}

.footer-top {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  padding: 4px 0;
  background: none;
  border: none;
  font-family: var(--font-ui);
  font-size: 12px;
  letter-spacing: 0.04em;
  color: var(--text-secondary);
  cursor: pointer;
  transition: color 0.2s;
}

.footer-top:hover {
  color: var(--accent-strong);
}

@media (max-width: 768px) {
  .site-footer {
    margin-top: 64px;
  }

  .footer-grid {
    grid-template-columns: 1fr 1fr;
    gap: 28px 20px;
    padding-top: 36px;
    padding-bottom: 28px;
  }

  .footer-brand {
    grid-column: 1 / -1;
  }
}
</style>
