<template>
  <header class="site-header" :class="{ 'is-scrolled': scrolled, 'is-open': menuOpen }">
    <div class="container header-inner">
      <router-link to="/" class="brand" @click="menuOpen = false">
        <UiverseTextHover :text="siteName" />
      </router-link>

      <nav class="nav" aria-label="主导航">
        <router-link
          v-for="item in navItems"
          :key="item.to"
          :to="item.to"
          class="nav-link"
          :class="{ active: isActive(item) }"
        >
          {{ item.label }}
        </router-link>
      </nav>

      <div class="header-actions">
        <router-link v-if="authStore.canUseAdmin" to="/admin" class="header-link">后台</router-link>
        <template v-if="authStore.isLoggedIn">
          <span class="header-user" :title="authStore.displayName">{{ authStore.displayName || authStore.username }}</span>
          <UiverseLogoutButton label="退出" @click="handleLogout" />
        </template>
        <router-link v-else to="/login" class="header-link">登录</router-link>

        <UiButton
          text
          circle
          class="menu-btn"
          :aria-expanded="menuOpen"
          aria-controls="mobile-menu"
          :aria-label="menuOpen ? '关闭菜单' : '打开菜单'"
          @click="menuOpen = !menuOpen"
        >
          <X v-if="menuOpen" :size="20" />
          <Menu v-else :size="20" />
        </UiButton>
      </div>
    </div>

    <Transition name="menu">
      <nav v-if="menuOpen" id="mobile-menu" class="mobile-menu" aria-label="移动导航">
        <router-link
          v-for="item in navItems"
          :key="item.to"
          :to="item.to"
          class="mobile-link"
          :class="{ active: isActive(item) }"
          @click="menuOpen = false"
        >
          {{ item.label }}
        </router-link>
        <div class="mobile-actions">
          <router-link v-if="authStore.canUseAdmin" to="/admin" class="ui-btn ui-btn--small" @click="menuOpen = false">
            进入后台
          </router-link>
          <router-link v-if="!authStore.isLoggedIn" to="/login" class="ui-btn ui-btn--primary ui-btn--small" @click="menuOpen = false">
            登录
          </router-link>
          <UiButton v-else size="small" @click="handleLogout">退出登录</UiButton>
        </div>
      </nav>
    </Transition>
  </header>
</template>

<script setup>
import { computed, onMounted, onUnmounted, ref, watch } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { Menu, X } from 'lucide-vue-next'
import { useConfigStore } from '@/stores/config'
import { useAuthStore } from '@/stores/auth'
import UiverseTextHover from '@/components/uiverse/UiverseTextHover.vue'
import UiverseLogoutButton from '@/components/uiverse/UiverseLogoutButton.vue'

const route = useRoute()
const router = useRouter()
const configStore = useConfigStore()
const authStore = useAuthStore()

const siteName = computed(() => configStore.configData?.blogname || '蒜泡水')

const navItems = [
  { to: '/', label: '首页', match: ['/'] },
  { to: '/blog', label: '文章', match: ['/blog', '/article'] },
  { to: '/life', label: '拾光', match: ['/life'] },
  { to: '/resume', label: '简历', match: ['/resume'] }
]

function isActive(item) {
  return item.match.some((prefix) => (prefix === '/' ? route.path === '/' : route.path.startsWith(prefix)))
}

const menuOpen = ref(false)
const scrolled = ref(false)

function onScroll() {
  scrolled.value = window.scrollY > 8
}

onMounted(() => {
  onScroll()
  window.addEventListener('scroll', onScroll, { passive: true })
})

onUnmounted(() => {
  window.removeEventListener('scroll', onScroll)
})

watch(() => route.fullPath, () => {
  menuOpen.value = false
})

function handleLogout() {
  authStore.logout()
  menuOpen.value = false
  router.push('/')
}
</script>

<style scoped lang="scss">
.site-header {
  position: sticky;
  top: 0;
  z-index: 60;
  background: rgba(246, 242, 233, 0.72);
  backdrop-filter: blur(14px) saturate(1.1);
  -webkit-backdrop-filter: blur(14px) saturate(1.1);
  border-bottom: 1px solid transparent;
  transition: border-color 0.3s, background 0.3s;
}

.site-header.is-scrolled,
.site-header.is-open {
  background: rgba(246, 242, 233, 0.94);
  border-bottom-color: var(--border);
}

.header-inner {
  display: flex;
  align-items: center;
  gap: 32px;
  height: var(--header-height);
}

.brand {
  font-family: var(--font-display);
  font-size: 1.5rem;
  font-weight: 600;
  letter-spacing: -0.02em;
  color: var(--text-primary);
  white-space: nowrap;
  transition: color 0.2s;
}

.brand:hover {
  color: var(--text-primary);
}

.nav {
  display: flex;
  align-items: center;
  gap: 28px;
  margin-left: 12px;
}

.nav-link {
  position: relative;
  padding: 6px 0;
  font-family: var(--font-ui);
  font-size: 14px;
  font-weight: 500;
  letter-spacing: 0.04em;
  color: var(--text-secondary);
  transition: color 0.2s;
}

.nav-link:hover {
  color: var(--text-primary);
}

.nav-link.active {
  color: var(--text-primary);
  font-weight: 600;
}

.nav-link.active::after {
  content: '';
  position: absolute;
  left: 50%;
  bottom: -2px;
  width: 16px;
  height: 2px;
  margin-left: -8px;
  background: var(--accent);
  border-radius: 1px;
}

.header-actions {
  display: flex;
  align-items: center;
  gap: 14px;
  margin-left: auto;
}

.header-link {
  font-family: var(--font-ui);
  font-size: 13px;
  font-weight: 500;
  letter-spacing: 0.04em;
  color: var(--text-secondary);
  background: none;
  border: none;
  padding: 4px 0;
  cursor: pointer;
  transition: color 0.2s;
}

.header-link:hover {
  color: var(--accent-strong);
}

.header-logout {
  color: var(--text-muted);
}

.header-user {
  max-width: 120px;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
  font-family: var(--font-ui);
  font-size: 13px;
  color: var(--text-primary);
}

.menu-btn {
  display: none;
  align-items: center;
  justify-content: center;
  width: 40px;
  height: 40px;
  margin-right: -8px;
  background: transparent;
  border: none;
  color: var(--text-primary);
  cursor: pointer;
}

.mobile-menu {
  display: none;
}

@media (max-width: 768px) {
  .header-inner {
    gap: 16px;
    height: 60px;
  }

  .nav,
  .header-actions .header-link,
  .header-actions .header-user {
    display: none;
  }

  .menu-btn {
    display: inline-flex;
  }

  .mobile-menu {
    display: flex;
    flex-direction: column;
    padding: 4px 20px 22px;
    border-top: 1px solid var(--border-subtle);
  }

  .mobile-link {
    padding: 14px 0;
    font-family: var(--font-display);
    font-size: 1.6rem;
    font-weight: 500;
    letter-spacing: -0.02em;
    color: var(--text-primary);
    border-bottom: 1px solid var(--border-subtle);
  }

  .mobile-link.active {
    color: var(--accent-strong);
  }

  .mobile-actions {
    display: flex;
    gap: 10px;
    margin-top: 18px;
  }

  .menu-enter-active,
  .menu-leave-active {
    transition: opacity 0.22s ease, transform 0.22s var(--ease-out);
  }

  .menu-enter-from,
  .menu-leave-to {
    opacity: 0;
    transform: translateY(-6px);
  }
}
</style>
