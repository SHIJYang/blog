<template>
  <UiContainer class="admin-layout">
    <UiAside :width="narrow ? '68px' : '236px'" class="layout-aside" :class="{ 'is-narrow': narrow }">
      <router-link to="/" class="sidebar-logo" title="回到前台">
        <span class="sidebar-logo__mark" aria-hidden="true">拾</span>
        <span v-if="!narrow" class="sidebar-logo__copy">
          <span class="sidebar-logo__name">{{ siteName }}</span>
        </span>
      </router-link>

      <UiScrollbar class="sidebar-scroll">
        <UiMenu :default-active="activeMenu" class="sidebar-menu" router :collapse="narrow">
          <template v-for="group in visibleGroups" :key="group.key">
            <div v-if="!narrow" class="sidebar-section">
              {{ group.label }}
            </div>
            <UiMenuItem
              v-for="item in group.items"
              :key="item.index"
              :index="item.index"
            >
              <UiIcon><component :is="item.icon" /></UiIcon>
              <template #title>{{ item.label }}</template>
            </UiMenuItem>
          </template>
        </UiMenu>
      </UiScrollbar>
    </UiAside>

    <UiContainer class="main-container">
      <UiHeader class="layout-header" height="64px">
        <div class="header-left">
          <span class="header-title">{{ currentTitle }}</span>
        </div>

        <div class="header-right">
          <router-link to="/" class="header-front-link">查看前台</router-link>

          <UiDropdown trigger="click" @command="handleCommand">
            <span class="user-dropdown-link">
              <UiAvatar :size="28" :src="authStore.userInfo?.avatar || undefined" class="header-avatar">
                {{ avatarText }}
              </UiAvatar>
              <span v-if="!narrow" class="header-nickname">{{ authStore.displayName || '未登录' }}</span>
              <span v-if="!narrow && authStore.role" class="header-role">{{ roleLabel }}</span>
              <UiIcon class="header-arrow"><ArrowDown /></UiIcon>
            </span>
            <template #dropdown>
              <UiDropdownMenu>
                <UiDropdownItem command="profile">个人中心</UiDropdownItem>
                <UiDropdownItem command="logout" divided>退出登录</UiDropdownItem>
              </UiDropdownMenu>
            </template>
          </UiDropdown>
        </div>
      </UiHeader>

      <UiMain class="layout-main">
        <router-view />
      </UiMain>
    </UiContainer>
  </UiContainer>
</template>

<script setup>
import { computed, onMounted, onUnmounted, ref } from 'vue'
import { useRouter, useRoute } from 'vue-router'
import { UiMessageBox, UiMessage } from '@/components/ui/feedback'

import { useAuthStore } from '@/stores/auth'
import { useConfigStore } from '@/stores/config'
import {
  User,
  Document,
  Collection,
  PriceTag,
  ChatDotRound,
  Link,
  Picture,
  VideoCamera,
  Tools,
  Setting,
  Memo,
  MagicStick,
  Platform,
  ArrowDown,
  Cpu
} from '@/components/ui/icons'

const router = useRouter()
const route = useRoute()
const authStore = useAuthStore()
const configStore = useConfigStore()

const siteName = computed(() => configStore.configData?.blogname || '蒜泡水')

const narrow = ref(false)
function onResize() {
  narrow.value = window.innerWidth < 960
}
onMounted(() => {
  onResize()
  window.addEventListener('resize', onResize)
  if (authStore.token && !authStore.userInfo) {
    authStore.fetchMe().catch(() => {})
  }
})
onUnmounted(() => {
  window.removeEventListener('resize', onResize)
})

/**
 * 菜单与角色矩阵：与后端 requireRoles / @PreAuthorize 保持一致。
 * 分组只服务于信息架构，不改变权限判断。
 */
const MENU_GROUPS = [
  {
    key: 'content',
    label: '内容',
    items: [
      { index: '/admin/articles', label: '文章管理', icon: Document, roles: ['ADMIN', 'AUTHOR'] },
      { index: '/admin/categories', label: '分类管理', icon: Collection, roles: ['ADMIN', 'AUTHOR'] },
      { index: '/admin/tags', label: '标签管理', icon: PriceTag, roles: ['ADMIN', 'AUTHOR'] },
      { index: '/admin/comments', label: '评论管理', icon: ChatDotRound, roles: ['ADMIN'] }
    ]
  },
  {
    key: 'community',
    label: '用户与链接',
    items: [
      { index: '/admin/users', label: '用户管理', icon: User, roles: ['ADMIN'] },
      { index: '/admin/links', label: '友链管理', icon: Link, roles: ['ADMIN'] }
    ]
  },
  {
    key: 'tools',
    label: '图片工具',
    items: [
      { index: '/admin/picture', label: '在线图片链接', icon: Picture, roles: ['ADMIN'] },
      { index: '/admin/agnes-image', label: 'Agnes 图片生成', icon: Tools, roles: ['ADMIN'] },
      { index: '/admin/agnes-video', label: 'Agnes 视频生成', icon: VideoCamera, roles: ['ADMIN'] }
    ]
  },
  {
    key: 'config',
    label: '配置中心',
    items: [
      { index: '/admin/configs', label: '站点配置', icon: Setting, roles: ['ADMIN'] },
      { index: '/admin/ai', label: 'AI 中心', icon: Cpu, roles: ['ADMIN'] }
    ]
  },
  {
    key: 'story',
    label: '拾光与念生',
    items: [
      { index: '/admin/memory', label: '记忆管理', icon: Memo, roles: ['ADMIN'] },
      { index: '/admin/ideas', label: '念生 · 想法', icon: MagicStick, roles: ['ADMIN'] }
    ]
  }
]

const visibleGroups = computed(() => {
  const role = authStore.role || 'READER'
  return MENU_GROUPS.map((group) => ({
    ...group,
    items: group.items.filter((item) => item.roles.includes(role))
  })).filter((group) => group.items.length > 0)
})

const activeMenu = computed(() => {
  if (route.path.startsWith('/admin/ai')) return '/admin/ai'
  return route.path
})

const ALL_ITEMS = MENU_GROUPS.flatMap((group) => group.items.map((item) => ({ ...item, group: group.label })))

const currentTitle = computed(() => {
  if (route.meta?.title) return route.meta.title
  return ALL_ITEMS.find((item) => item.index === activeMenu.value)?.label || ''
})

const roleLabel = computed(() => {
  const map = { ADMIN: '管理员', AUTHOR: '作者', READER: '读者' }
  return map[authStore.role] || authStore.role
})

const avatarText = computed(() => {
  const name = authStore.displayName || authStore.username || ''
  return name ? name.slice(0, 1).toUpperCase() : '?'
})

const handleCommand = (command) => {
  if (command === 'logout') {
    handleLogout()
  } else if (command === 'profile') {
    router.push({ name: 'AdminProfile' })
  }
}

const handleLogout = () => {
  UiMessageBox.confirm('确定要退出当前账号并返回登录页吗？', '安全登出', {
    confirmButtonText: '退出登录',
    cancelButtonText: '取消',
    type: 'warning'
  })
    .then(() => {
      authStore.logout()
      UiMessage.success('已退出登录')
      router.push('/login')
    })
    .catch(() => {})
}
</script>

<style lang="scss" scoped>
.admin-layout {
  display: flex;
  flex-direction: row;
  height: 100vh;
  width: 100%;
  overflow: hidden;
  background: var(--bg);
}

.layout-aside {
  display: flex;
  flex-direction: column;
  background: var(--bg-elevated);
  border-right: 1px solid var(--border);
  transition: width 0.24s var(--ease-out);
  overflow: hidden;
}

.sidebar-logo {
  display: flex;
  align-items: center;
  gap: 11px;
  height: 64px;
  padding: 0 18px;
  border-bottom: 1px solid var(--border-subtle);
  flex-shrink: 0;
}

.is-narrow .sidebar-logo {
  justify-content: center;
  padding: 0;
}

.sidebar-logo__mark {
  display: grid;
  place-items: center;
  width: 32px;
  height: 32px;
  flex-shrink: 0;
  color: var(--bg-elevated);
  font-family: var(--font-display);
  font-size: 15px;
  font-weight: 600;
  background: var(--accent-strong);
  border-radius: 8px;
}

.sidebar-logo__copy {
  display: flex;
  flex-direction: column;
  min-width: 0;
}

.sidebar-logo__name {
  overflow: hidden;
  color: var(--text-primary);
  font-family: var(--font-display);
  font-size: 1.05rem;
  font-weight: 600;
  line-height: 1.25;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.sidebar-scroll {
  flex: 1;
  min-height: 0;
}

.sidebar-menu {
  border-right: none;
  padding: 8px 0 16px;
}

.sidebar-section {
  padding: 16px 20px 6px;
  color: var(--text-muted);
  font-family: var(--font-ui);
  font-size: 10.5px;
  font-weight: 600;
  letter-spacing: 0.08em;
}

.sidebar-section:first-child {
  padding-top: 8px;
}

.sidebar-menu :deep(.ui-menu-item) {
  height: 40px;
  margin: 1px 10px;
  padding-left: 12px;
  padding-right: 12px;
  border-radius: 6px;
  font-family: var(--font-ui);
  font-size: 13.5px;
}

.sidebar-menu :deep(.ui-menu-item__icon) {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  width: 18px;
  margin-right: 9px;
  color: var(--text-muted);
}

.sidebar-menu :deep(.ui-menu-item:hover) {
  color: var(--text-primary);
}

.sidebar-menu :deep(.ui-menu-item.is-active) {
  color: var(--accent-strong);
  font-weight: 600;
  background: var(--accent-soft);
}

.sidebar-menu :deep(.ui-menu-item.is-active .ui-menu-item__icon) {
  color: var(--accent-strong);
}

.is-narrow .sidebar-menu :deep(.ui-menu-item) {
  justify-content: center;
  margin: 2px 8px;
  padding: 0;
}

.is-narrow .sidebar-menu :deep(.ui-menu-item__icon) {
  margin-right: 0;
}

.main-container {
  display: flex;
  flex: 1;
  flex-direction: column;
  height: 100%;
  min-width: 0;
}

.layout-header {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 16px;
  height: 64px;
  padding: 0 28px;
  background: color-mix(in srgb, var(--bg-elevated) 88%, transparent);
  border-bottom: 1px solid var(--border-subtle);
  backdrop-filter: blur(10px);
}

.header-left {
  display: flex;
  align-items: center;
  min-width: 0;
}

.header-title {
  color: var(--text-primary);
  font-family: var(--font-display);
  font-size: 1.1rem;
  font-weight: 600;
  letter-spacing: -0.01em;
  white-space: nowrap;
}

.header-right {
  display: flex;
  align-items: center;
  gap: 18px;
  min-width: 0;
}

.header-front-link {
  color: var(--text-secondary);
  font-size: 12.5px;
  font-weight: 500;
  white-space: nowrap;
  transition: color 0.2s;
}

.header-front-link:hover {
  color: var(--accent-strong);
}

.user-dropdown-link {
  display: flex;
  align-items: center;
  gap: 8px;
  color: var(--text-primary);
  font-family: var(--font-ui);
  font-size: 13.5px;
  cursor: pointer;
  outline: none;
}

.header-avatar {
  background-color: var(--accent-strong);
  color: #fbf8f1;
  font-size: 12px;
}

.header-nickname {
  max-width: 140px;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.header-role {
  padding: 2px 7px;
  color: var(--accent-strong);
  font-size: 11px;
  font-weight: 600;
  background: var(--accent-soft);
  border-radius: 3px;
}

.header-arrow {
  color: var(--text-muted);
}

.layout-main {
  flex: 1;
  padding: 20px 24px 28px;
  overflow-y: auto;
  background:
    radial-gradient(900px 360px at 85% -10%, rgba(184, 134, 11, 0.06), transparent 70%),
    var(--bg);
}

@media (max-width: 760px) {
  .layout-header {
    padding: 0 14px;
  }

  .layout-main {
    padding: 12px 12px 20px;
  }

  .header-front-link {
    display: none;
  }
}

@media (max-width: 520px) {
  .layout-aside {
    width: 54px !important;
  }

  .sidebar-logo {
    padding: 0;
    justify-content: center;
  }

  .sidebar-menu :deep(.ui-menu-item) {
    margin: 2px 6px;
    padding: 0;
    justify-content: center;
  }

  .sidebar-menu :deep(.ui-menu-item__icon) {
    margin-right: 0;
  }

  .layout-header {
    padding: 0 10px;
  }

  .layout-main {
    padding: 10px 10px 18px;
  }
}
</style>
